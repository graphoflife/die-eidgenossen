class_name Wrestler
extends CraftTeacher
## The other one in the ring: stands firm, then totters for a moment. Pushing
## makes that come sooner, and he totters the way he is pushed.

## Seconds until he throws somebody who does nothing.
@export var patience: float = 16.0
## How far he leans while he totters, 1 = just before falling.
@export var totters_at: float = 0.92

## Close enough is enough: both grip by themselves, and again only after one has
## gone away from him, metres.
@export var grips_within: float = 1.3
@export var again_from: float = 3.5

var busy: bool = false
## Level direction in which he leans, length 1 = falls.
var balance := Vector3.ZERO

var _steady: float = 1.0
var _steady_full: float = 1.0
var _tottering: float = 0.0
var _way := Vector3.FORWARD
var _round_time: float = 0.0
var _laugh: float = 0.0
var _start: Transform3D
## Only who comes from further away is gripped.
var _may_grip: bool = false


func _ready() -> void:
	super()
	_start = global_transform


func _process(delta: float) -> void:
	if not busy:
		super(delta)
	else:
		_teach(delta)


## Called in every step by whoever owns the ring. The bout that begins, or null.
func look_for(who: Player, ring: Vector3) -> Wrestling:
	if who == null or busy:
		return null
	var far: float = Vector2(who.global_position.x - global_position.x, who.global_position.z - global_position.z).length()
	if far > again_from:
		_may_grip = true
	elif far < grips_within and _may_grip and who.skill == null:
		return grip(who, ring)
	return null


func grip(who: Player, ring: Vector3) -> Wrestling:
	_may_grip = false
	var bout := Wrestling.new()
	bout.other = self
	bout.ring = ring
	who.take_up(bout)
	return bout


func motion() -> FigureMotion:
	return figure.motion


func stand_at(at: Vector3, ahead: Vector3, share: float) -> void:
	var flat := Vector3(lerpf(global_position.x, at.x, share), 0, lerpf(global_position.z, at.z, share))
	var ground: Vector3 = TerrainShape.shared().on_ground(Vector2(flat.x, flat.z))
	var turn: float = lerp_angle(global_rotation.y, atan2(-ahead.x, -ahead.z), share)
	motion().airborne = false
	motion().velocity = (ground - global_position) / maxf(get_process_delta_time(), 0.001) * Vector3(1, 0, 1)
	global_transform = Transform3D(Basis(Vector3.UP, turn), ground)


func start_round() -> void:
	balance = Vector3.ZERO
	_round_time = 0.0
	_tottering = 0.0
	_stand_firm()


func _stand_firm() -> void:
	_steady = float(Levels.pick(&"swinging", 1.3, 1.6, 2.0)) * randf_range(0.8, 1.3)
	_steady_full = _steady


func totters() -> bool:
	return _tottering > 0.0


func seconds_until() -> float:
	return _steady


## 1 = stands firm, 0 = totters.
func firmness() -> float:
	return 0.0 if totters() else clampf(_steady / _steady_full, 0.0, 1.0)


func has_had_enough() -> bool:
	return _round_time > patience and not totters()


func end_round() -> void:
	_tottering = 0.0


func advance(delta: float, push: Vector3) -> void:
	_round_time += delta
	_laugh -= delta
	if totters():
		_tottering -= delta
		if push.length() > 0.3:
			_way = _way.slerp(push.normalized(), 1.0 - exp(-8.0 * delta)).normalized() if _way.dot(push.normalized()) > -0.95 else push.normalized()
		if not totters():
			_stand_firm()
	else:
		_steady -= delta * (1.0 + 0.7 * push.length())
		if _steady <= 0.0:
			_tottering = Levels.pick(&"swinging", 1.25, 0.85, 0.5)
			_way = push.normalized() if push.length() > 0.3 else Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
			SkillSounds.play(self, &"breath_out", global_position + Vector3.UP * 1.4, 3.0, 0.7)
	var goal: Vector3 = _way * (totters_at + 0.10 * sin(_round_time * 21.0)) if totters() else push * 0.25
	balance += (goal - balance) * (1.0 - exp(-9.0 * delta))
	tip(self, balance * 0.42)
	motion().crouch = 0.0 if totters() else 0.40
	motion().strain = 0.9 if totters() else 0.35
	motion().smile = 0.8 if _laugh > 0.0 else 0.0


## Pushed by strength alone: leans the further the less he can hold against it.
func give_way(delta: float, way: Vector3, much: float) -> void:
	_round_time += delta
	balance += (way * much - balance) * (1.0 - exp(-14.0 * delta))
	tip(self, balance * 0.42)
	motion().crouch = lerpf(0.40, 0.0, much)
	motion().strain = lerpf(0.35, 1.0, much)


func laugh_off() -> void:
	_laugh = 1.2


func lean_to(way: Vector3) -> void:
	tip(self, way * 0.42)


func hold_breeches(who: Node3D, share: float) -> void:
	motion().grips = grips_on(self, who)
	motion().grip_weight = Vector2.ONE * share


## Back to the edge of the ring.
func let_go() -> void:
	busy = false
	end_round()
	global_transform = Transform3D(Basis(Vector3.UP, global_rotation.y), TerrainShape.shared().on_ground(Vector2(global_position.x, global_position.z)))
	motion().grips = []
	motion().grip_weight = Vector2.ZERO
	motion().crouch = 0.0
	motion().strain = 0.0
	motion().airborne = false
	motion().velocity = Vector3.ZERO
	figure.settle()


# --- Shared by both ---------------------------------------------------------------------

## Handles for the hands of one on the breeches of the other.
static func grips_on(who: Node3D, whom: Node3D) -> Array[Transform3D]:
	var into: Transform3D = who.global_transform.affine_inverse() * whom.global_transform
	# He faces the other way: his right leg stands before one's left hand.
	var leg: Vector3 = into * Vector3(0.155, 0.70, -0.09)
	var belt: Vector3 = into * Vector3(-0.150, 0.99, -0.04)
	var side: Vector3 = (into.basis * Vector3.RIGHT).normalized()
	return [Skill.pointing(leg, -side, Vector3.DOWN), Skill.pointing(belt, side, Vector3.DOWN)]


## Leans a body over its feet: way = level direction, length in radians.
static func tip(body: Node3D, way: Vector3) -> void:
	var turn := Basis(Vector3.UP, body.global_rotation.y)
	var angle: float = way.length()
	if angle > 0.001:
		turn = Basis(Vector3.UP.cross(way / angle).normalized(), angle) * turn
	body.global_basis = turn
