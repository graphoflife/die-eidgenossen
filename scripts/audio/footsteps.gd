class_name Footsteps
extends Node3D
## The traveller's feet: a sound for every foot in the moment it comes down
## (FigureFeet.touched), of the ground under it, and the cloth that swings along.
## Files: assets/audio/feet/, made by tools/make_steps.py, all equally loud.

## Every step: where, walking direction, left or right foot, kind of ground.
signal stepped(at: Vector3, forward: Vector3, left: bool, ground: String)

@export_group("Loudness, dB")
@export var walk_db: float = -9.0
@export var run_db: float = -6.0
@export var sneak_db: float = -20.0
## Both feet after a small jump and after a deep fall.
@export var land_db: float = -6.0
@export var fall_db: float = 0.0
## Feet put side by side after stopping or turning.
@export var settle_db: float = -17.0
## The slowest steps are so much softer than a full walk.
@export var slow_db: float = -7.0
## Cloth and strap, next to the step itself.
@export var cloth_db: float = -13.0
## Hard ground answers louder than soft.
@export var ground_db: Dictionary[String, float] = {
	"grass": -1.5, "tall_grass": -0.5, "dirt": -0.5, "mud": 0.0, "snow": 0.0, "leaves": 0.0, "gravel": 0.5,
	"stone": 1.0, "cobbles": 1.0, "wood": 1.0, "bridge": 1.5, "lab": 0.0, "sand": -1.0, "water": -0.5, "wade": 0.0}
## The foot that pushes off for a jump, next to a landing.
@export var push_db: float = -8.0
## The weight of the body next to the landing feet, after a small jump and after a deep fall.
@export var weight_db := Vector2(-6.0, 1.0)
@export_group("Moments")
## From here on it is a run, m/s. The user has approved walk and run as they are: do not change.
@export var run_from: float = 4.2
## Slower than this a foot is only put down beside the other, m/s.
@export var settles_below: float = 0.6
## Speed of falling that counts as a small jump and as a deep fall, m/s.
@export var falls := Vector2(5.0, 12.0)
## A touch with less force than this is a step, 0-1.
@export var least_landing: float = 0.25
## The same foot cannot come down again sooner, share of a whole stride and seconds.
@export var same_foot_rest: float = 0.75
@export var most_rest: float = 0.9
@export var settle_rest: float = 0.5
## Two feet closer together than this are one sound, seconds.
@export var together: float = 0.07
## The other foot lands so much later, seconds.
@export var second_foot: float = 0.035
## The ground is mud when it is wetter than this, 0-1.
@export var mud_from: float = 0.55
## Deeper water is waded through, metres.
@export var wades_from: float = 0.35

const FORGETS_FALL: float = 0.2
## So often one looks what ground this is, seconds.
const FEELS_GROUND: float = 0.25
## The player sneaks when the steps are quieter than this.
const SNEAKS: float = 0.7
const GAITS: Array[String] = ["walk", "run", "sneak"]

## Share of the usual loudness, for sneaking.
var quiet: float = 1.0

@onready var _player: Player = get_parent()

var _voices := MoveVoices.new()
var _since: float = 10.0
var _since_real: float = 10.0
var _left: bool = false
var _fall: float = 0.0
var _stands: float = 0.0
var _ready_for: String = ""
var _feels_ground: float = 0.0


func _ready() -> void:
	add_child(_voices)
	MoveVoices.prepare(["cloth", "weight"])
	(_player.get_node("Body") as Figure).motion.feet.touched.connect(_on_touched)


func _process(delta: float) -> void:
	_feels_ground -= delta
	if _feels_ground < 0.0 and is_physics_processing() and _player.is_on_floor():
		_feels_ground = FEELS_GROUND
		_make_ready(surface())
	_since += delta
	_since_real += delta


## Off while something else carries the player, see OtherWay.
func _physics_process(delta: float) -> void:
	# The feet report a landing a moment after the body stands.
	_stands = _stands + delta if _player.is_on_floor() else 0.0
	_fall = 0.0 if _stands > FORGETS_FALL else maxf(_fall, -_player.velocity.y)


func _on_touched(left: bool, speed: float, landing: float) -> void:
	if not is_physics_processing():
		return
	if _since < together:
		_left = left  # one sound for both, but the next step belongs to the other foot
		return
	if landing > least_landing:
		_come_down(left)
		return
	var settles: bool = speed < settles_below
	if left == _left and _since_real < _rest(speed, settles):
		return
	_since = 0.0
	if settles:
		_play_step("sneak", settle_db)
		return
	_heard(left)
	var running: bool = speed > run_from
	var sneaking: bool = quiet < SNEAKS
	var loud: float = sneak_db if sneaking else (run_db if running else walk_db + slow_db * smoothstep(2.4, 0.8, speed))
	_play_step("sneak" if sneaking else ("run" if running else "walk"), loud)
	_voices.say("cloth", loud + cloth_db)


## Both feet, one a moment after the other, and the weight of the body over them: the harder
## the deeper the fall.
func _come_down(left: bool) -> void:
	_since = 0.0
	_heard(left)
	var hard: float = smoothstep(falls.x, falls.y, _fall)
	var loud: float = lerpf(land_db, fall_db, hard)
	if surface() in ["water", "wade"]:
		_play_step("land", loud, lerpf(1.0, 0.90, hard))
	else:
		_play_step("run", loud - 2.0, lerpf(1.0, 0.92, hard))
		get_tree().create_timer(second_foot).timeout.connect(_play_step.bind("run", loud - 4.0, lerpf(0.97, 0.90, hard)))
	_voices.say("weight", loud + lerpf(weight_db.x, weight_db.y, hard))


func _heard(left: bool) -> void:
	_left = left
	_since_real = 0.0
	stepped.emit(_player.global_position, Vector3(_player.velocity.x, 0, _player.velocity.z).normalized(), left, ground_kind())


## How long the foot that came down last stays silent: at a walk the legs report some touches twice.
func _rest(speed: float, settles: bool) -> float:
	return settle_rest if settles else minf(same_foot_rest * 2.0 * GaitCurves.step_length(speed) / speed, most_rest)


func _play_step(gait: String, loud: float, pitch: float = 1.0) -> void:
	var on: String = surface()
	loud += ground_db.get(on, 0.0)
	if on == "wade":
		# No foot is heard down there, only the leg; a landing splashes.
		_voices.say("water_land" if gait == "land" else "wade", loud, pitch)
		return
	_make_ready(on)
	_voices.say("%s_%s" % [on, gait], loud, pitch)


## Reads the sounds of this ground, before the first step on it.
func _make_ready(on: String) -> void:
	if on == _ready_for or on == "wade":
		return
	_ready_for = on
	var next: Array[String] = []
	for one: String in GAITS:
		next.append("%s_%s" % [on, one])
	MoveVoices.prepare(next)


## A foot pushes off for a jump.
func push_off() -> void:
	_play_step("walk", land_db + push_db)


## A foot is put down that is not walking, for example on top of an edge.
func put_down() -> void:
	_since = 0.0
	_play_step("walk", walk_db)


func ground_kind() -> String:
	var at: Vector3 = _player.global_position
	var own: StringName = TerrainShape.shared().floor_kind_at(at.x, at.z)
	if own != &"lab" and (_in_a_room(at) or at.y > TerrainShape.shared().height_at(at.x, at.z) + 0.3):
		return "wood"  # a floor or a bridge
	if TerrainShape.shared().water_depth_at(at.x, at.z) > 0.06:
		return "water"
	if Weather.snow_cover_at(at.y) > 0.35:
		return "snow"
	if own != &"":
		return own
	if TerrainShape.shared().is_paved(at.x, at.z):
		return "stone"
	return "dirt" if TerrainShape.shared().trodden_distance(at.x, at.z) < 1.1 else "grass"


## The same in the finer kinds that only the ear can tell apart.
func surface() -> String:
	return _surface(ground_kind())


func _surface(ground: String) -> String:
	var shape: TerrainShape = TerrainShape.shared()
	var at: Vector3 = _player.global_position
	match ground:
		"water":
			return "wade" if shape.water_depth_at(at.x, at.z) > wades_from else "water"
		"wood":
			return "wood" if _in_a_room(at) else "bridge"
		"stone":
			return "cobbles" if shape.is_town() else "stone"
		"dirt":
			if Weather.wetness > mud_from:
				return "mud"
			return "gravel" if shape.growing_height(at.y) > (165.0 if shape.is_true_size() else 90.0) or shape.is_town() else "dirt"
		"grass":
			if shape.forest_at(at.x, at.z, at.y) > 0.45:
				return "leaves"
			var high: bool = Season.current == &"summer" and shape.trodden_distance(at.x, at.z) > 3.0
			return "tall_grass" if high else "grass"
	return ground


func _in_a_room(at: Vector3) -> bool:
	for room: RoomZone in get_tree().get_nodes_in_group(RoomZone.GROUP):
		var p: Vector3 = room.to_local(at).abs() - room.size * 0.5
		if maxf(p.x, p.z) < 0.0 and p.y < 0.4:
			return true
	return false
