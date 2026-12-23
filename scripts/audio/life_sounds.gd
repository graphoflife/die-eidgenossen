class_name LifeSounds
extends Node3D
## The voices of all animals: a few players that are used in turn. Quiet, from
## the place of the animal, never two calls at the same moment.

@export var players: int = 9
## Everything louder or softer at once.
@export var loudness_db: float = 2.0
## Distance in metres at which a call is as loud as recorded.
@export var unit_size: float = 7.0
@export var reach: float = 160.0
## Seconds between two calls.
@export var least_pause: float = 0.12
@export var hum_db: float = -15.0
@export var hum_reach: float = 5.0

var _pool: SoundPool
var _pause: float = 0.0
var _hum: AudioStreamPlayer3D
var _hum_wish: float = 0.0


func _ready() -> void:
	Sounds.make_buses()
	_pool = SoundPool.make(self, players, reach)
	_hum = Sounds.player_3d(self, &"life_bee", hum_db, 1.2, Sounds.OUTSIDE, true)
	_hum.max_distance = hum_reach * 1.5
	_hum.volume_linear = 0.0


## Plays one of life_<id>_1, life_<id>_2 and so on from this place. All existing
## versions are used, so the count is not needed any more.
func say(id: StringName, _count: int, at: Vector3, volume_db: float) -> void:
	var stormy: bool = Weather.current.precipitation > 0.75 or Weather.current.wind_speed > 9.0
	if _pause > 0.0 or stormy:
		return
	_pause = least_pause
	_pool.say("life_" + id, at, volume_db + loudness_db, unit_size)


## A bell or another thing an animal wears; it may sound together with a call.
func ring(id: StringName, at: Vector3, volume_db: float) -> void:
	_pool.say(id, at, volume_db + loudness_db, unit_size)


## The nearest bee; call it every frame while one is close.
func hum(at: Vector3, strength: float) -> void:
	_hum.global_position = at
	_hum_wish = strength


func live(delta: float) -> void:
	_pause -= delta
	_hum.volume_linear = lerpf(_hum.volume_linear, _hum_wish * db_to_linear(hum_db + loudness_db), 1.0 - exp(-6.0 * delta))
	_hum.pitch_scale = 1.0 + 0.05 * sin(Time.get_ticks_msec() * 0.0041) + 0.03 * sin(Time.get_ticks_msec() * 0.0097)
	if _hum_wish > 0.0 and not _hum.playing:
		_hum.play(randf() * _hum.stream.get_length())
	elif _hum_wish <= 0.0 and _hum.playing and _hum.volume_linear < 0.001:
		_hum.stop()
	_hum_wish = 0.0
