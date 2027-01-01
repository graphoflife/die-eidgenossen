class_name JetSound
extends Node3D
## The roar of the jet: a deep burning, the whistle of the turbine, the wind.

var _of: Jet
var _roar: AudioStreamPlayer3D
var _whistle: AudioStreamPlayer3D
var _wind: AudioStreamPlayer3D
var _on: float = 0.0
var _turns: float = 0.0


func _init(of: Jet) -> void:
	_of = of


func _ready() -> void:
	SkillSounds.prepare([&"car_bump", &"car_pop", &"car_door", &"car_start", &"thunder_near_1"] as Array[StringName])
	_roar = CarSound.voice(self, &"wind_low", 16.0)
	_whistle = CarSound.voice(self, &"wind_gap", 9.0)
	_wind = CarSound.voice(self, &"piste_wind", 9.0)


func _process(delta: float) -> void:
	_on = move_toward(_on, 1.0 if _of.driver != null else 0.0, delta * 1.2)
	_turns = lerpf(_turns, _of.throttle, 1.0 - exp(-2.5 * delta))
	var pace: float = _of.velocity.length() / _of.fastest
	CarSound._play(_roar, _on * lerpf(0.45, 1.0, _turns), 3.0, lerpf(0.9, 1.7, _turns))
	CarSound._play(_whistle, _on * lerpf(0.35, 0.7, _turns), -4.0, lerpf(1.6, 2.6, _turns))
	CarSound._play(_wind, _on * smoothstep(0.1, 1.0, pace) if _of.flying else 0.0, 0.0, lerpf(0.8, 1.7, pace))
