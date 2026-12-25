class_name RotorSound
extends Node3D
## The blades that beat the air, and the turbine above them.

var _of: Helicopter
var _blades: AudioStreamPlayer3D
var _turbine: AudioStreamPlayer3D


func _init(of: Helicopter) -> void:
	_of = of


func _ready() -> void:
	SkillSounds.prepare([&"car_bump", &"car_pop", &"car_door", &"piste_click"] as Array[StringName])
	_blades = _voice(&"rotor_blades", 14.0)
	_turbine = _voice(&"rotor_turbine", 8.0)


func _voice(id: StringName, size: float) -> AudioStreamPlayer3D:
	Sounds.make_buses()
	var voice := AudioStreamPlayer3D.new()
	voice.stream = Sounds.load_sound(id, true)
	voice.volume_db = -60.0
	voice.unit_size = size
	voice.bus = Sounds.NEAR
	add_child(voice)
	return voice


func _process(_delta: float) -> void:
	var on: float = _of.turning
	var works: float = _of.throttle
	CarSound._play(_blades, on * lerpf(0.45, 1.0, works), 1.0, lerpf(0.35, 1.0, on) * lerpf(0.94, 1.08, works))
	CarSound._play(_turbine, on * 0.7, -5.0, lerpf(0.4, 1.0, on) * lerpf(0.96, 1.10, works))
