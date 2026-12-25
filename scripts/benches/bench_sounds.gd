class_name BenchSounds
extends Node3D
## What one hears from this bench and does not see: far bells, a steamer, a
## waterfall. Wind, birds, near cattle and rain come from Soundscape and the
## animals. The card gives one line per sound:
##
##   {id, bearing, db, pause: [least, most seconds], hours: [from, to],
##    seasons: [spring, summer, autumn, winter], row: how often in a row, beat}
##   loop = true: it never stops, like falling water; pitch

## A far sound comes from here, in its true direction, metres.
const AWAY: float = 60.0
const REACH: float = 400.0
const UNIT: float = 30.0

@export var volume: float = 1.0

var _card: BenchCard
var _pool: SoundPool
var _lines: Array[Dictionary] = []
var _waits := PackedFloat32Array()
var _left := PackedInt32Array()
var _loops: Array[AudioStreamPlayer3D] = []


func _init(card: BenchCard) -> void:
	_card = card


func _ready() -> void:
	_pool = SoundPool.make(self, 4, REACH)
	for line: Dictionary in _card.each("sounds"):
		if line.get("loop", false):
			var player: AudioStreamPlayer3D = Sounds.player_3d(self, StringName(line.id), line.db, UNIT, Sounds.FAR, true)
			player.max_distance = REACH
			player.pitch_scale = line.get("pitch", 1.0)
			player.position = _place(line)
			player.play(randf_range(0.0, 8.0))
			_loops.append(player)
		else:
			_lines.append(line)
			_waits.append(randf_range(0.2, 0.8) * float(line.pause[1]))
			_left.append(int(line.get("row", 1)))


func _place(line: Dictionary) -> Vector3:
	var spot: Vector2 = _card.bench + BenchCard.towards(line.bearing) * AWAY
	return Vector3(spot.x, TerrainShape.shared().height_at(_card.bench.x, _card.bench.y) + 1.0, spot.y)


func _process(delta: float) -> void:
	for i: int in _lines.size():
		_waits[i] -= delta
		if _waits[i] > 0.0:
			continue
		var line: Dictionary = _lines[i]
		_left[i] -= 1
		if _left[i] > 0:
			_waits[i] = line.get("beat", 2.0)
		else:
			_left[i] = int(line.get("row", 1))
			_waits[i] = randf_range(line.pause[0], line.pause[1])
		if _is_heard(line):
			_pool.say(StringName(line.id), _place(line), float(line.db) + linear_to_db(volume), UNIT, 0.01).bus = Sounds.FAR


## Heavy rain and storm swallow what is far away.
func _is_heard(line: Dictionary) -> bool:
	var hours: Array = line.get("hours", [0, 24])
	var often: float = (line.get("seasons", [1, 1, 1, 1]) as Array)[int(Season.pick(0, 1, 2, 3))]
	return DayClock.hours > hours[0] and DayClock.hours < hours[1] and randf() < often and Weather.current.precipitation < 0.6
