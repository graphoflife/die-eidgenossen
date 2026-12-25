class_name BoatSound
extends Node3D
## A deep engine that howls when the screw comes out of the water, and the wash.

var _boat: MotorBoat
var _engine: AudioStreamPlayer3D
var _wash: AudioStreamPlayer3D
var _turns: float = 0.2
var _on: float = 0.0


func _init(boat: MotorBoat) -> void:
	_boat = boat


func _ready() -> void:
	_engine = CarSound.voice(self, &"boat_engine", 9.0)
	_wash = CarSound.voice(self, &"ship_wash", 7.0)


func _process(delta: float) -> void:
	_on = move_toward(_on, 1.0 if _boat.driver != null else 0.0, delta * 2.0)
	var pace: float = absf(_boat.speed) / _boat.fastest
	var goal: float = 0.18 + 0.30 * _boat.gas + 0.52 * pace
	if _boat.flying:
		goal += 0.35 * _boat.gas
	_turns = lerpf(_turns, goal, 1.0 - exp(-(9.0 if _boat.flying else 4.5) * delta))
	CarSound._play(_engine, _on * lerpf(0.5, 1.0, _boat.gas), 2.0, lerpf(0.42, 1.55, _turns))
	CarSound._play(_wash, 0.0 if _boat.flying else smoothstep(0.02, 0.8, pace) + 0.4 * smoothstep(2.0, 8.0, absf(_boat.drifts)), 3.0, lerpf(0.9, 1.5, pace))
