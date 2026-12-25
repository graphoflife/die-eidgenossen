class_name Hooking
extends Skill
## The grapnel: a ring shows where it holds, one press throws it. Way A pulls
## one straight there, way B lets one swing below it. A throw that misses costs
## nothing: the hook is back in the hand at once.

signal caught(hold: HookHold)
signal missed

const LEVEL: StringName = &"hook"
const PULL: StringName = &"pull"
const SWING: StringName = &"swing"

enum State {READY, OUT, HOLDS, BACK}

@export var reach: float = 32.0
@export var flies: float = 95.0
@export var comes_back: float = 120.0
## Looks for a hold so many times a second.
@export var looks: float = 25.0
## Held longer than this, letting go of the button lets go of the rope.
@export var tap_seconds: float = 0.25

const ROPE: float = 0.014
const ROPE_COLOR := Color(0.62, 0.50, 0.31)
## The shaft of the hook, from the rope to where the arms bend.
const HOOK_LONG: float = 0.20

var state: State = State.READY
## What the ring shows now, null = nothing holds there.
var seen: HookHold
var throws: int = 0

var _hook: Node3D
var _coil: Node3D
var _rope := Cord.new(ROPE_COLOR)
var _way: OnRope
var _at := Vector3.ZERO
var _to := Vector3.ZERO
var _goal: HookHold
var _since: float = 0.0
var _since_look: float = 1.0
var _held_for: float = 0.0
var _turn: float = 0.0
var _hand := Follower.new(3.4, 0.8)
var _wave: float = 0.0


func hints() -> Array:
	if PlayWays.of(LEVEL, PULL) == SWING:
		return [[&"use", "throw, hold to swing, let go to fly"], [&"put_away", "put away"]]
	return [[&"use", "throw where the ring is"], [&"jump", "let go of the rope"], [&"put_away", "put away"]]


func stays_in_hand() -> bool:
	return true


func _begin() -> void:
	_hook = GearModels.grapnel()
	_hook.top_level = true
	add_child(_hook)
	_coil = GearModels.coil()
	_coil.top_level = true
	add_child(_coil)
	add_child(_rope)
	_hand.set_to(Vector3(0.28, 0.92, -0.16))


func _end() -> void:
	if is_instance_valid(_way) and player.other_way == _way:
		player.on_foot.call_deferred()


func _work(delta: float) -> void:
	_since += delta
	_held_for = _held_for + delta if held() else _held_for
	var rides: bool = _on_way()
	var aims: bool = Input.is_action_pressed(&"aim")
	rig.set("aim", 1.0 if aims and not rides else 0.0)
	if not rides:
		if aims or state == State.OUT:
			face_camera()
		else:
			player.facing = NAN
	_look(delta)
	if Gear.listens():
		_buttons()
	_fly(delta)
	_show(delta, aims)


func _wait(_delta: float) -> void:
	hud.ring = Vector3.INF
	hud.spread = -1.0
	_rope.draw(PackedVector3Array(), PackedFloat32Array())
	_hook.visible = false
	_coil.visible = false


func _on_way() -> bool:
	return is_instance_valid(_way) and player.other_way == _way


func _look(delta: float) -> void:
	_since_look += delta
	if _since_look >= 1.0 / looks:
		_since_look = 0.0
		seen = HookHold.find(player, (rig.get_node(^"Arm/Camera") as Node3D).global_position, look_direction(), reach)
	var on_it: bool = _on_way() and _way.on_the_rope() and _way.state != OnRope.State.HANG
	hud.spread = -1.0 if on_it else 0.0
	hud.ring = seen.at if seen != null and not on_it else Vector3.INF


func _buttons() -> void:
	if pressed():
		_held_for = 0.0
		if _on_way() and _way.state == OnRope.State.SWING:
			_way.let_go()
		elif state != State.OUT:
			_throw()
	elif released() and _held_for > tap_seconds and _on_way() and _way.state == OnRope.State.SWING:
		_way.let_go()


func _throw() -> void:
	_since_look = 1.0
	_look(0.0)
	throws += 1
	state = State.OUT
	_since = 0.0
	_wave = 1.0
	_goal = seen
	_at = _hand_place()
	_to = _goal.at if _goal != null else aimed_point(reach)
	if _goal == null and _at.distance_to(_to) > reach:
		_to = _at + (_to - _at).limit_length(reach)
	sound(&"fight_whoosh", _at, -4.0, 1.25)
	Rumble.string()


func _fly(delta: float) -> void:
	_wave = move_toward(_wave, 0.0, delta * 3.5)
	match state:
		State.OUT:
			_at = _at.move_toward(_to, flies * delta)
			if _at.distance_to(_to) < 0.05:
				_meet()
		State.HOLDS:
			if not _on_way() or not _way.on_the_rope():
				state = State.BACK
		State.BACK:
			_at = _at.move_toward(_hand_place(), comes_back * delta)
			if _at.distance_to(_hand_place()) < 0.3:
				state = State.READY


func _meet() -> void:
	if _goal == null:
		state = State.BACK
		sound(&"fight_clack", _to, -10.0, 1.5)
		missed.emit()
		return
	state = State.HOLDS
	_wave = 0.35
	sound(&"mallet", _to, -2.0, 1.5)
	sound(&"creak", player.global_position + Vector3.UP * 1.5, -10.0, 1.5)
	Rumble.hit(0.35)
	if not _on_way():
		_way = OnRope.new()
		player.go_by(_way)
	_way.catch(_goal, PlayWays.of(LEVEL, PULL) == SWING)
	caught.emit(_goal)


# --- Looks ------------------------------------------------------------------------

func _hand_place() -> Vector3:
	if _on_way():
		return out(Transform3D(Basis.IDENTITY, motion.given.hands[1])).origin
	return out(Transform3D(Basis.IDENTITY, _hand.value)).origin


func _show(delta: float, aims: bool) -> void:
	_hook.visible = true
	var on_way: bool = _on_way()
	_coil.visible = not on_way
	if on_way:
		motion.grip_weight = Vector2.ZERO
	else:
		var pitch: float = asin(clampf(look_direction().y, -1.0, 1.0))
		var ahead := Vector3(0.0, sin(pitch), -cos(pitch))
		var goal := Vector3(0.28, 0.92, -0.16)
		if state == State.OUT or state == State.HOLDS:
			goal = Vector3(0.14, 1.44, -0.05) + ahead * 0.56
		elif aims:
			goal = Vector3(0.36, 1.46, 0.02)
		var hand: Vector3 = _hand.follow(goal, delta)
		var left := Skill.pointing(Vector3(-0.27, 0.90, -0.12), Vector3(0.1, 0.35, -1.0), Vector3.DOWN)
		motion.grips = [left, Skill.pointing(hand, Vector3(0.0, 1.0, -0.25), ahead)]
		motion.grip_weight = Vector2.ONE
		_coil.global_transform = out(left)
	var from: Vector3 = _hand_place()
	if state == State.READY:
		_turn += delta * (11.0 if aims else 0.0)
		# At rest it hangs and sways a little; aiming whirls it round beside the head.
		var swing: Vector3 = Vector3(0, sin(_turn), -cos(_turn)) * 0.42 if aims else Vector3(0.05 * sin(_since * 2.1), -0.24, 0.04)
		_at = _at.lerp(from + figure.global_basis * swing, 1.0 - exp(-30.0 * delta))
		if _at.distance_to(from) > 1.5:
			_at = from
	var along: Vector3 = (_at - from).normalized() if _at.distance_to(from) > 0.02 else Vector3.DOWN
	if state == State.HOLDS and _goal != null:
		# The arms bite over the edge, away from whoever pulls.
		along = (along - _goal.normal * 0.6).normalized()
	_hook.global_transform = Skill.pointing(_at - along * HOOK_LONG, along, Vector3.UP if absf(along.y) < 0.9 else Vector3.FORWARD)
	_rope.draw(_rope_points(from, _hook.global_position), PackedFloat32Array([ROPE]))


## Straight when it pulls, in waves while it flies.
func _rope_points(from: Vector3, to: Vector3) -> PackedVector3Array:
	var points := PackedVector3Array()
	var far: float = from.distance_to(to)
	var count: int = clampi(int(far * 2.0), 2, 40)
	var side: Vector3 = (to - from).normalized().cross(Vector3.UP).normalized()
	for i: int in count + 1:
		var t: float = float(i) / count
		var free: float = sin(PI * t) * _wave
		points.append(from.lerp(to, t) + (side * sin(t * far * 1.5 - _since * 40.0) * 0.16 + Vector3.UP * sin(t * far * 1.1 + _since * 33.0) * 0.12) * free)
	return points
