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
@export_group("Wings of birds that take off")
## So many wings are heard at the same time at most; further birds are silent, and none is ever cut short.
@export var most_wings: int = 4
## From so many birds together on, one recording of a whole flock is played instead of single birds.
@export var flock_from: int = 3
## So long the stragglers of a flock belong to what is heard already, seconds.
@export var flock_rest: float = 4.0
## Seconds between two single birds.
@export var wings_apart := Vector2(0.15, 0.35)
@export var wings_db: Dictionary[StringName, float] = {&"small": -9.0, &"pigeon": -6.0, &"big": -6.0, &"water": -4.0, &"small_flock": -7.0, &"pigeon_flock": -5.0}

const WINGS: String = "life/wings_"
## What a flock sounds like. Water birds are heard one by one.
const FLOCKS: Dictionary[StringName, StringName] = {&"small": &"small_flock", &"pigeon": &"pigeon_flock", &"big": &"pigeon_flock"}

var _pool: SoundPool
## Players of their own, so that a call never cuts a wing beat and the other way round.
var _wing_pool: SoundPool
## Birds that will be heard: [seconds until then, animal, kind, dB]; and those that are: [player, animal].
var _wings_soon: Array[Array] = []
var _wings_now: Array[Array] = []
var _wings_next: float = 0.0
## The flock heard last, and for how long.
var _flock: LifeGroup
var _flock_since: float = INF
var _pause: float = 0.0
var _hum: AudioStreamPlayer3D
var _hum_wish: float = 0.0


func _ready() -> void:
	Sounds.make_buses()
	_pool = SoundPool.make(self, players, reach)
	_wing_pool = SoundPool.make(self, most_wings, reach)
	_hum = Sounds.player_3d(self, &"life_bee", hum_db, 1.2, Sounds.OUTSIDE, true)
	_hum.max_distance = hum_reach * 1.5
	_hum.volume_linear = 0.0


## Plays one of life_<id>_1, life_<id>_2 and so on from this place. All existing
## versions are used, so the count is not needed any more.
func say(id: StringName, _count: int, at: Vector3, volume_db: float) -> void:
	if _pause > 0.0 or _is_stormy():
		return
	_pause = least_pause
	_pool.say("life_" + id, at, volume_db + loudness_db, unit_size)


func _is_stormy() -> bool:
	return Weather.current.precipitation > 0.75 or Weather.current.wind_speed > 9.0


static func wings_of(kind: StringName) -> StringName:
	return StringName(WINGS + kind)


## This bird flies up: its wings go with it, one whole take-off. A flock is one recording of a
## flock, and it goes with the first bird. kind: small, pigeon, big or water; empty = silent, like an owl.
func wings(kind: StringName, animal: Animal) -> void:
	if kind == &"" or _is_stormy():
		return
	var sound: StringName = kind
	if FLOCKS.has(kind) and animal.group != null and animal.group.members.size() >= flock_from:
		if animal.group == _flock and _flock_since < flock_rest:
			return
		sound = FLOCKS[kind]
	if _wings_soon.size() + _wings_now.size() >= most_wings or Sounds.variants(wings_of(sound)) == 0:
		return
	if sound != kind:
		_flock = animal.group
		_flock_since = 0.0
	_wings_soon.append([_wings_next, animal, sound, wings_db.get(sound, 0.0)])
	_wings_next += randf_range(wings_apart.x, wings_apart.y)


func _beat_wings(delta: float) -> void:
	_flock_since += delta
	_wings_next = maxf(_wings_next - delta, 0.0)
	for i: int in range(_wings_soon.size() - 1, -1, -1):
		var one: Array = _wings_soon[i]
		one[0] -= delta
		if one[0] <= 0.0:
			_wings_soon.remove_at(i)
			_wings_now.append([_wing_pool.say(wings_of(one[2]), (one[1] as Animal).at, float(one[3]) + loudness_db, unit_size), one[1]])
	for i: int in range(_wings_now.size() - 1, -1, -1):
		var player := _wings_now[i][0] as AudioStreamPlayer3D
		if player.playing:
			player.global_position = (_wings_now[i][1] as Animal).at
		else:
			_wings_now.remove_at(i)


## A bell or another thing an animal wears; it may sound together with a call.
func ring(id: StringName, at: Vector3, volume_db: float) -> void:
	_pool.say(id, at, volume_db + loudness_db, unit_size)


## The nearest bee; call it every frame while one is close.
func hum(at: Vector3, strength: float) -> void:
	_hum.global_position = at
	_hum_wish = strength


func live(delta: float) -> void:
	_pause -= delta
	_beat_wings(delta)
	_hum.volume_linear = lerpf(_hum.volume_linear, _hum_wish * db_to_linear(hum_db + loudness_db), 1.0 - exp(-6.0 * delta))
	_hum.pitch_scale = 1.0 + 0.05 * sin(Time.get_ticks_msec() * 0.0041) + 0.03 * sin(Time.get_ticks_msec() * 0.0097)
	if _hum_wish > 0.0 and not _hum.playing:
		_hum.play(randf() * _hum.stream.get_length())
	elif _hum_wish <= 0.0 and _hum.playing and _hum.volume_linear < 0.001:
		_hum.stop()
	_hum_wish = 0.0
