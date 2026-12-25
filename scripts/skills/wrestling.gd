class_name Wrestling
extends Skill
## Schwingen: both hold the other's breeches. One button, in two versions, see
## PlayWays: "moment" = a wide ring closes in on him, press when it is there;
## "strength" = press quickly until he falls. The stick only says which way he
## falls. Three throws at most, the first with two wins. Works with any Wrestler
## on any ground.

signal round_over(won: bool)
signal bout_over(won: bool)

enum State {GRIP, HOLD, THROW, DOWN, DUST}

const TO_WIN: int = 2
const LEVEL: StringName = &"swinging"
const WAYS: Array[StringName] = [&"moment", &"strength"]
## A press shortly before he totters counts too, seconds.
@export var forgive: float = 0.28
## Strength: what one press gives, and what he takes back in a second.
@export var press_gives: float = 0.16
@export var takes_back: float = 0.20
## One's own stumble passes, share per second.
@export var recover: float = 0.10
## Distance between the feet of both.
@export var apart: float = 0.86
## Heads beside each other, not into each other.
@export var beside: float = 0.09
## The camera goes half round, so that both are seen.
@export var view_turn: float = 0.95
@export var most_lean: float = 0.42

var state: State = State.GRIP
var other: Wrestler
## Middle of the ring: wrestling happens there.
var ring := Vector3.ZERO
var pull := Vector3.ZERO
var wins: int = 0
var losses: int = 0
## How near one is to falling oneself, 1 = falls.
var shaky: float = 0.0
var way: StringName = WAYS[0]
## Strength: how far he is pushed, 1 = falls.
var force: float = 0.0

var _time: float = 0.0
var _won: bool = false
var _axis := Vector3.FORWARD
var _middle := Vector3.ZERO
var _mark := BalanceMark.new()
var _fall := ThrownBody.new()
var _throw_way := Vector3.ZERO
var _since_press: float = 9.0
var _stumble: float = 9.0
var _stumble_way := Vector3.ZERO


func hints() -> Array:
	return [[&"use", "throw when the ring closes" if PlayWays.of(LEVEL, WAYS[0]) == WAYS[0] else "press quickly to push him over"]]


func _begin() -> void:
	way = PlayWays.of(LEVEL, WAYS[0])
	add_child(_mark)
	SkillSounds.prepare([&"applause", &"breath_out", &"land_stone", &"land_leaves", &"crowd_oh"])
	_axis = (other.global_position - player.global_position) * Vector3(1, 0, 1)
	_axis = _axis.normalized() if _axis.length() > 0.1 else Vector3.FORWARD
	_middle = ring
	_go(State.GRIP)
	other.busy = true


func _end() -> void:
	figure.transform = Transform3D(Basis(Vector3.UP, figure.rotation.y), Vector3.ZERO)
	other.let_go()


func _wait(_delta: float) -> void:
	player.put_away.call_deferred()


func _go(to: State) -> void:
	state = to
	_time = 0.0


func _work(delta: float) -> void:
	_time += delta
	player.rooted = true
	match state:
		State.GRIP:
			_come_close(delta)
		State.HOLD:
			_struggle(delta)
		State.THROW:
			_throw()
		State.DOWN:
			_lie()
		State.DUST:
			_dust_off()
	_mark.visible = state == State.HOLD
	if state == State.HOLD:
		_mark.show_balance(other.global_position, other.balance, other.totters() if way == WAYS[0] else force > 0.85, other.firmness() if way == WAYS[0] else 1.0 - force)


# --- Rounds --------------------------------------------------------------------------

func _come_close(delta: float) -> void:
	shaky = 0.0
	force = 0.0
	_since_press = 9.0
	other.balance = Vector3.ZERO
	var share: float = 1.0 - exp(-7.0 * delta)
	_stand(share)
	if wins + losses == 0:
		rig.set("yaw", lerp_angle(float(rig.get("yaw")), atan2(-_axis.x, -_axis.z) + view_turn, 1.0 - exp(-2.5 * delta)))
	var reach: float = smoothstep(0.2, 0.6, _time)
	_hold_breeches(reach)
	other.hold_breeches(figure, reach)
	if _time > 0.8:
		other.start_round()
		Prompt.hints(hints(), other.patience)
		if wins + losses == 0:
			Lines.say("swing_go", 1.8)
		_go(State.HOLD)


func _stand(share: float) -> void:
	var off: Vector3 = _axis * apart * 0.5 + _axis.cross(Vector3.UP) * beside
	var here: Vector3 = _middle - off
	var there: Vector3 = _middle + off
	var at: Vector3 = player.global_position
	player.global_position = Vector3(lerpf(at.x, here.x, share), at.y, lerpf(at.z, here.z, share))
	other.stand_at(there, -_axis, share)
	player.facing = atan2(-_axis.x, -_axis.z)


func _struggle(delta: float) -> void:
	var stick: Vector2 = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	pull = Vector3(stick.x, 0, stick.y).rotated(Vector3.UP, float(rig.get("yaw")))
	_since_press = 0.0 if pressed() else _since_press + delta
	_stumble += delta
	shaky = maxf(shaky - recover * delta, 0.0)
	if way == WAYS[1]:
		_push_with_strength(delta)
	else:
		var stood: bool = not other.totters()
		other.advance(delta, pull)
		if stood and other.totters():
			Rumble.hit(0.4)
	# The pair moves a little with the push and turns slowly, as wrestlers do.
	_axis = _axis.rotated(Vector3.UP, -(pull.dot(_axis.cross(Vector3.UP)) * 0.5 + 0.10 * sin(_time * 0.7)) * delta).normalized()
	_middle += (pull * 0.5 + (ring - _middle) * 0.5) * delta
	_stand(1.0 - exp(-10.0 * delta))
	if way == WAYS[0]:
		_lean(figure, pull * 0.45 + _stumble_way * sin(minf(_stumble / 0.5, 1.0) * PI) * (0.5 + shaky * 0.5))
	motion.crouch = maxf(motion.crouch, 0.30)
	motion.strain = 0.3 + 0.4 * pull.length()
	_hold_breeches(1.0)
	other.hold_breeches(figure, 1.0)
	if way == WAYS[1]:
		if force >= 1.0:
			_start_throw(true, _wanted())
		elif other.has_had_enough():
			_start_throw(false, _axis.cross(Vector3.UP))
	elif other.totters() and _since_press <= forgive:
		_start_throw(true, pull if pull.length() > 0.3 else other.balance)
	elif pressed():
		_too_early()
	elif shaky >= 1.0:
		_start_throw(false, _stumble_way)
	elif other.has_had_enough():
		_start_throw(false, _axis.cross(Vector3.UP))


func _wanted() -> Vector3:
	return pull.normalized() if pull.length() > 0.3 else _axis


func _push_with_strength(delta: float) -> void:
	force = maxf(force - takes_back * float(Levels.pick(LEVEL, 1.0, 1.4, 1.8)) * delta, 0.0)
	if pressed():
		force += press_gives
		Rumble.hit(0.15 + 0.3 * force)
		sound(&"breath_out", player.global_position + Vector3.UP * 1.3, -8.0 + 8.0 * force, 1.1 - 0.3 * force)
	other.give_way(delta, _wanted(), minf(force, 1.0))
	_lean(figure, _wanted() * minf(0.35 + force * 0.5, 0.9))


## He stands like a tree, and one stumbles oneself. Just before he totters it
## costs nothing: that press still counts.
func _too_early() -> void:
	if other.seconds_until() <= forgive or _stumble < 0.35:
		return
	_stumble = 0.0
	_stumble_way = pull.normalized() if pull.length() > 0.3 else _axis
	shaky += 1.0 / float(Levels.pick(&"swinging", 5, 3, 2)) + recover * 0.5
	sound(&"breath_out", player.global_position + Vector3.UP * 1.3, 2.0, 0.85)
	other.laugh_off()
	if randf() < 0.4:
		Lines.say("swing_early", 2.2)


func _start_throw(won: bool, where: Vector3) -> void:
	_won = won
	_throw_way = where.normalized()
	other.end_round()
	var body: Node3D = figure
	if won:
		body = other
	_fall.begin(body, _throw_way)
	sound(&"breath_out", player.global_position + Vector3.UP * 1.3, 5.0, 0.7)
	sound(&"land_leaves", body.global_position, 0.0, 0.8)
	_go(State.THROW)


func _throw() -> void:
	var share: float = clampf(_time / ThrownBody.SECONDS, 0.0, 1.0)
	_hold_breeches(1.0 - smoothstep(0.75, 1.0, share))
	other.hold_breeches(figure, 1.0 - smoothstep(0.5, 0.9, share))
	_fly(share)
	if share < 1.0:
		return
	var at: Vector3 = _fall.goal.origin
	sound(&"land_stone", at, 6.0, 0.45)
	sound(&"land_leaves", at, 8.0, 0.7)
	WoodChips.burst(self, at + Vector3.UP * 0.1, Vector3.UP, WoodChips.Shape.CHIP, Color(0.78, 0.62, 0.38), 110, 4.4, 1.4, 75.0, 0.6)
	WoodChips.burst(self, at + Vector3.UP * 0.1, Vector3.UP, WoodChips.Shape.DUST, Color(0.72, 0.60, 0.42, 0.5), 18, 2.2, 1.6, 85.0, 1.6)
	if _won:
		wins += 1
	else:
		losses += 1
	_applaud(at)
	if is_decided():
		Lines.say("swing_won" if _won else "swing_lost", 4.5)
	_go(State.DOWN)
	round_over.emit(_won)


func is_decided() -> bool:
	return maxi(wins, losses) >= TO_WIN


## Whoever looks on claps, for the last throw the loudest.
func _applaud(at: Vector3) -> void:
	sound(&"crowd_oh", at + Vector3(0, 1.5, 2.5), -2.0, 1.0)
	sound(&"applause", at + Vector3(0, 1.5, 3.0), 4.0 if is_decided() else -5.0, 1.0)


func _fly(share: float) -> void:
	if _won:
		other.motion().airborne = true
		other.motion().crouch = 0.0
		_lean(figure, _throw_way * 0.5 * sin(share * PI))
		motion.crouch = 0.5 * sin(share * PI)
		motion.twist = -0.5 * sin(share * PI)
		_fall.place(other, share)
	else:
		motion.airborne = true
		motion.crouch = 0.0
		motion.act = &""
		other.lean_to(_throw_way * 0.5 * sin(share * PI))
		_fall.place(figure, share)


## On the back in the shavings, then up again.
func _lie() -> void:
	var up: float = smoothstep(0.8, 1.5, _time)
	motion.twist = 0.0
	if _won:
		other.motion().airborne = up < 0.55
		other.motion().crouch = 1.0 - up
		_fall.place(other, 1.0 - up, false)
	else:
		motion.airborne = up < 0.55
		motion.crouch = 1.0 - up
		_fall.place(figure, 1.0 - up, false)
	motion.grip_weight = Vector2.ZERO
	other.motion().grip_weight = Vector2.ZERO
	if _time > 1.55:
		if is_decided():
			_go(State.DUST)
		else:
			_face_again()
			_go(State.GRIP)


## The winner wipes the shavings from the loser's back. That is how it is done.
func _dust_off() -> void:
	_stand(0.12)
	_lean(figure, Vector3.ZERO)
	other.lean_to(Vector3.ZERO)
	var wipe: float = smoothstep(0.2, 0.6, _time) * smoothstep(1.8, 1.4, _time)
	var stroke: float = 0.07 * sin(_time * 11.0)
	var giver: Node3D = other
	var taker: Node3D = figure
	if _won:
		giver = figure
		taker = other
	var shoulder: Vector3 = giver.global_transform.affine_inverse() * (taker.global_transform * Vector3(-0.19, 1.38 + stroke, -0.02))
	var hand: Transform3D = Skill.pointing(shoulder, Vector3(-0.2, 0.3, -1.0), Vector3(1, 0, 0))
	var who: FigureMotion = motion if _won else other.motion()
	who.grips = [hand, hand]
	who.grip_weight = Vector2(0, wipe)
	if _time > 2.0:
		bout_over.emit(wins > losses)
		player.put_away()


func _face_again() -> void:
	_lean(figure, Vector3.ZERO)
	other.lean_to(Vector3.ZERO)
	_axis = (other.global_position - player.global_position) * Vector3(1, 0, 1)
	_axis = _axis.normalized() if _axis.length() > 0.1 else Vector3.FORWARD


# --- Bodies ---------------------------------------------------------------------------

## The body tips over its feet as far as it has lost its balance.
func _lean(body: Node3D, balance: Vector3) -> void:
	Wrestler.tip(body, balance * most_lean)


## Right hand at the belt, left hand at the rolled leg of the breeches.
func _hold_breeches(share: float) -> void:
	motion.grips = Wrestler.grips_on(figure, other)
	motion.grip_weight = Vector2.ONE * share
