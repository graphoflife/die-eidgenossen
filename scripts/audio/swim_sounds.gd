class_name SwimSounds
extends Node
## What one hears of somebody who swims: each arm, the wash along the body, lying still,
## going under and coming up. All real recordings, see tools/cut_moves.py.
## Walking through water belongs to Footsteps.

## For tests.
signal played(what: String)

@export_group("Loudness, dB")
@export var stroke_db: float = -9.5
## A fast stroke is so much louder than a calm one.
@export var fast_db: float = 2.5
@export var plunge_db: float = -4.0
## Going under from the surface, without a jump.
@export var dive_db: float = -11.0
@export var come_up_db: float = -9.0
@export var dash_db: float = -5.0
## The first breath above the water.
@export var gasp_db: float = -9.0
## The water along the body at full speed, and round somebody who lies still.
@export var wash_db: float = -8.0
@export var still_db: float = -9.0
@export_group("Moments")
## Level speed of a calm and of a fast stroke, m/s.
@export var speeds := Vector2(2.0, 6.0)
## The two loops follow the body so quickly, per second.
@export var follows: float = 3.0
## Speed of falling that makes the loudest splash, m/s.
@export var hardest: float = 9.0

const SILENT: float = 0.002

var _voices := MoveVoices.new()
var _wash := AudioStreamPlayer.new()
var _still := AudioStreamPlayer.new()
var _way: OtherWay
var _dived: bool = false
var _fall: float = 0.0

@onready var _player: Player = get_parent()


func _ready() -> void:
	add_child(_voices)
	for loop: AudioStreamPlayer in [_wash, _still] as Array[AudioStreamPlayer]:
		loop.bus = Sounds.STEPS
		loop.volume_linear = 0.0
		add_child(loop)


func _physics_process(delta: float) -> void:
	# Whoever comes out of the water leaves a way behind that no longer exists: only ask the present one.
	var way: OtherWay = _player.other_way
	if way == null:
		_way = null
	elif way != _way:
		_change(way)
	if _dived and not way is Diving:
		_say("gasp", gasp_db)
	_dived = way is Diving
	_fall = maxf(-_player.velocity.y, lerpf(_fall, 0.0, 1.0 - exp(-8.0 * delta)))
	var surface: bool = way is Swimmer and (way as Swimmer).at == Swimmer.At.SURFACE
	var fast: float = smoothstep(0.3, speeds.y, _speed())
	_flow(_wash, fast * db_to_linear(wash_db) if surface else 0.0, delta)
	_flow(_still, (1.0 - fast) * db_to_linear(still_db) if surface else 0.0, delta)


func _change(way: OtherWay) -> void:
	_way = way
	if not way.in_water():
		return
	MoveVoices.prepare(["stroke", "plunge", "come_up", "gasp"])
	if _wash.stream == null:
		_wash.stream = Sounds.load_sound(MoveVoices.FOLDER + "swim_bed_1", true)
		_still.stream = Sounds.load_sound(MoveVoices.FOLDER + "float_1", true)
	way.did.connect(_on_did)
	if way is Diving:
		_say("plunge", dive_db, 1.0)


func _on_did(what: StringName) -> void:
	match what:
		&"stroke":
			_say("stroke", stroke_db + fast_db * smoothstep(speeds.x, speeds.y, _speed()))
		&"dived":
			_say("plunge", dive_db, 1.08)
		&"plunged":
			_say("plunge", plunge_db + lerpf(-8.0, 3.0, clampf(_fall / hardest, 0.0, 1.0)), lerpf(1.08, 0.92, clampf(_fall / hardest, 0.0, 1.0)))
		&"surfaced":
			_say("come_up", come_up_db)
			_say("gasp", gasp_db)
		&"leapt":
			_say("come_up", come_up_db)
		&"dashed", &"flipped":
			_say("water_land", dash_db)


func _flow(loop: AudioStreamPlayer, goal: float, delta: float) -> void:
	if goal > SILENT and not loop.playing:
		loop.play(randf() * loop.stream.get_length())
		played.emit("wash" if loop == _wash else "still")
	loop.volume_linear = lerpf(loop.volume_linear, goal, 1.0 - exp(-follows * delta))
	if loop.playing and goal <= SILENT and loop.volume_linear < SILENT:
		loop.stop()


func _speed() -> float:
	return Vector2(_player.velocity.x, _player.velocity.z).length()


func _say(id: String, loud: float, pitch: float = 1.0) -> void:
	_voices.say(id, loud, pitch)
	played.emit(id)
