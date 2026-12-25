class_name CarSound
extends Node3D
## Engine with five gears, tyres and wind of a car.

var _car: Car
var _engine: AudioStreamPlayer3D
var _skid: AudioStreamPlayer3D
var _roll: AudioStreamPlayer3D
var _turns: float = 0.3
var _on: float = 0.0


func _init(car: Car) -> void:
	_car = car


func _ready() -> void:
	SkillSounds.prepare([&"car_bump", &"car_pop", &"car_door", &"car_start"] as Array[StringName])
	_engine = voice(self, &"car_engine")
	_skid = voice(self, &"car_skid")
	_roll = voice(self, &"car_roll")


## A lasting sound in the space of its vehicle, silent until _play() gives it a share.
static func voice(to: Node3D, id: StringName, size: float = 7.0) -> AudioStreamPlayer3D:
	Sounds.make_buses()
	var made := AudioStreamPlayer3D.new()
	made.stream = Sounds.load_sound(id, true)
	made.volume_db = -60.0
	made.unit_size = size
	made.bus = Sounds.NEAR
	to.add_child(made)
	return made


## Share of the turns an engine can do, by speed: rises in each gear, falls at the change.
static func turns_at(speed: float) -> float:
	for i: int in Car.GEARS.size() - 1:
		if speed < Car.GEARS[i + 1]:
			var part: float = inverse_lerp(Car.GEARS[i], Car.GEARS[i + 1], speed)
			return lerpf(0.22 if i == 0 else 0.52, 1.0, part)
	return 1.0


func _process(delta: float) -> void:
	_on = move_toward(_on, 1.0 if _car.driver != null else 0.0, delta * 2.5)
	var pace: float = absf(_car.speed)
	var goal: float = turns_at(pace)
	if _car.flying or _car.sliding > 0.0:
		goal = minf(goal + 0.22 * _car.gas, 1.15)
	_turns = lerpf(_turns, goal, 1.0 - exp(-9.0 * delta))
	var skids: float = 0.0 if _car.flying else smoothstep(2.0, 9.0, absf(_car.drifts))
	if _car.brake > 0.5 and _car.speed > 6.0 and not _car.flying:
		skids = maxf(skids, 0.45)
	_play(_engine, _on * lerpf(0.42, 1.0, _car.gas), 2.0, lerpf(0.42, 1.85, _turns))
	_play(_skid, skids, -3.0, lerpf(0.85, 1.12, clampf(pace / 30.0, 0.0, 1.0)))
	_play(_roll, 0.0 if _car.flying else smoothstep(1.0, 30.0, pace), 2.0, lerpf(0.8, 1.4, clampf(pace / 36.0, 0.0, 1.0)))


static func _play(player: AudioStreamPlayer3D, share: float, loudest: float, pitch: float) -> void:
	player.pitch_scale = pitch
	if share < 0.01:
		if player.playing:
			player.stop()
		return
	player.volume_db = loudest + linear_to_db(share)
	if not player.playing:
		player.play(randf())
