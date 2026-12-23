class_name Wrestler
extends CraftTeacher
## The other one in the ring: shifts the weight, waits, and pulls when one is
## not careful. Every round a little quicker.

## Seconds between two shifts of the weight in the first round, and how much
## each round takes away.
@export var step_seconds: float = 1.55
@export var quicker: float = 0.10
## Warning before a pull, its length and its strength.
@export var warning: float = 0.55
@export var tug_seconds: float = 0.85
@export var tug_strength: float = 1.55
## Seconds he stands like a post after a throw that failed.
@export var firm_seconds: float = 1.3
@export var throws_from: float = 0.86

var busy: bool = false
var balance := Vector3.ZERO
## Where the weight is going now, ZERO while it rests; and the pull at the player.
var moving_to := Vector3.ZERO
var tug := Vector3.ZERO

var _firm: float = 0.0
var _round: int = 1
var _time: float = 0.0
var _goal := Vector3.ZERO
var _until_step: float = 0.8
var _until_tug: float = 3.0
var _tug_way := Vector3.ZERO
var _tugging: float = -9.0
var _start: Transform3D


func _ready() -> void:
	super()
	_start = global_transform


func _process(delta: float) -> void:
	if not busy:
		super(delta)
	else:
		_teach(delta)


func motion() -> FigureMotion:
	return figure.motion


func stand_at(at: Vector3, ahead: Vector3, share: float) -> void:
	var flat := Vector3(lerpf(global_position.x, at.x, share), 0, lerpf(global_position.z, at.z, share))
	var ground: Vector3 = TerrainShape.shared().on_ground(Vector2(flat.x, flat.z))
	var turn: float = lerp_angle(global_rotation.y, atan2(-ahead.x, -ahead.z), share)
	motion().airborne = false
	motion().velocity = (ground - global_position) / maxf(get_process_delta_time(), 0.001) * Vector3(1, 0, 1)
	global_transform = Transform3D(Basis(Vector3.UP, turn), ground)


func start_round(number: int) -> void:
	_round = number
	balance = Vector3.ZERO
	_goal = Vector3.ZERO
	moving_to = Vector3.ZERO
	_until_step = 0.7
	_until_tug = 2.6
	_tugging = -9.0
	_firm = 0.0


func stands_firm() -> bool:
	return _firm > 0.0


func end_round() -> void:
	tug = Vector3.ZERO
	moving_to = Vector3.ZERO


func advance_round(delta: float, theirs: Vector3) -> void:
	_time += delta
	_until_step -= delta
	_firm -= delta
	if _until_step <= 0.0:
		_until_step = maxf(step_seconds - quicker * (_round - 1), 0.75) * randf_range(0.8, 1.25)
		_goal = Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(0.30, 0.46)
	moving_to = (_goal - balance * 0.6).normalized() if _until_step > 0.35 else Vector3.ZERO
	balance += (_goal - balance) * 1.5 * delta
	balance = balance.limit_length(1.05)
	_pull(delta, theirs)
	tip(self, balance * 0.30)
	motion().crouch = 0.35 + (0.35 if _tugging > -warning and _tugging < 0.0 else 0.0)
	motion().strain = 0.35 + 0.5 * tug.length()


func _pull(delta: float, theirs: Vector3) -> void:
	_until_tug -= delta
	_tugging += delta
	if _until_tug <= 0.0:
		_until_tug = maxf(3.4 - 0.3 * _round, 1.9) * randf_range(0.85, 1.3)
		_tugging = -warning
		# There, where the player already leans.
		_tug_way = (theirs.normalized() * 0.6 + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)).normalized()
		SkillSounds.play(self, &"breath_out", global_position + Vector3.UP * 1.4, 0.0, 0.7)
	tug = _tug_way * tug_strength * (1.0 + 0.08 * (_round - 1)) if _tugging > 0.0 and _tugging < tug_seconds else Vector3.ZERO


func wants_to_throw(theirs: Vector3) -> bool:
	return tug != Vector3.ZERO and theirs.length() > throws_from


func laugh_off() -> void:
	_firm = firm_seconds
	motion().smile = 0.8


func lean_to(way: Vector3) -> void:
	tip(self, way * 0.30)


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
