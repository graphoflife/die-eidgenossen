class_name PlaneSound
extends Node3D
## The engine with its propeller, and the wind around the wings.

var _of: Vehicle
var _engine: AudioStreamPlayer3D
var _wind: AudioStreamPlayer3D
var _turns: float = 0.2
var _on: float = 0.0


func _init(of: Vehicle) -> void:
	_of = of


func _ready() -> void:
	SkillSounds.prepare([&"car_bump", &"car_pop", &"car_door", &"car_start"] as Array[StringName])
	_engine = _voice(&"plane_engine", 12.0)
	_wind = _voice(&"piste_wind", 7.0)


func _voice(id: StringName, size: float) -> AudioStreamPlayer3D:
	Sounds.make_buses()
	var voice := AudioStreamPlayer3D.new()
	voice.stream = Sounds.load_sound(id, true)
	voice.volume_db = -60.0
	voice.unit_size = size
	voice.bus = Sounds.NEAR
	add_child(voice)
	return voice


func _process(delta: float) -> void:
	_on = move_toward(_on, 1.0 if _of.driver != null else 0.0, delta * 1.5)
	var pace: float = _of.velocity.length() / _of.fastest
	# It howls in a dive and labours uphill.
	var goal: float = 0.25 + 0.55 * float(_of.get("throttle")) + 0.35 * pace
	_turns = lerpf(_turns, goal, 1.0 - exp(-4.0 * delta))
	CarSound._play(_engine, _on * lerpf(0.55, 1.0, float(_of.get("throttle"))), 1.0, lerpf(0.55, 1.35, _turns))
	CarSound._play(_wind, _on * smoothstep(0.25, 1.1, pace) if _of.flying else 0.0, 0.0, lerpf(0.7, 1.3, pace))
