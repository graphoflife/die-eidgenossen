class_name MurmeliSound
extends Node3D
## An electric motor that hums a little higher the faster it goes; the tyres are louder than it is.

var _car: Murmeli
var _hum: AudioStreamPlayer3D
var _skid: AudioStreamPlayer3D
var _roll: AudioStreamPlayer3D
var _on: float = 0.0
var _works: float = 0.0


func _init(car: Murmeli) -> void:
	_car = car


func _ready() -> void:
	SkillSounds.prepare([&"car_bump", &"car_door", &"murmeli_start", &"murmeli_surge"] as Array[StringName])
	_hum = CarSound.voice(self, &"murmeli_hum")
	_skid = CarSound.voice(self, &"car_skid")
	_roll = CarSound.voice(self, &"car_roll")


func _process(delta: float) -> void:
	_on = move_toward(_on, 1.0 if _car.driver != null else 0.0, delta * 2.5)
	_works = lerpf(_works, maxf(_car.gas, _car.brake * 0.7 if _car.speed > 1.0 else 0.0), 1.0 - exp(-6.0 * delta))
	var pace: float = absf(_car.speed)
	var fast: float = clampf(pace / _car.fastest, 0.0, 1.15)
	var skids: float = 0.0 if _car.flying else smoothstep(2.5, 9.0, absf(_car.drifts))
	CarSound._play(_hum, _on * smoothstep(0.0, 2.0, pace) * lerpf(0.30, 1.0, _works), -7.0, lerpf(0.55, 2.3, fast))
	CarSound._play(_skid, skids, -7.0, lerpf(0.9, 1.15, fast))
	CarSound._play(_roll, 0.0 if _car.flying else smoothstep(0.5, 28.0, pace), 3.0, lerpf(0.8, 1.4, fast))
