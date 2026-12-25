class_name PlaceSounds
extends Node3D
## Life one hears but does not see. The hamlet: an axe, cowbells, a goat, a dog.
## Lucerne: voices, hammers, a cart. Rare, and each from its own place.

## id, places, loudness, unit = metres at which it is as loud as recorded,
## pause in seconds, hours, seasons = how often in spring, summer, autumn, winter.
const HAMLET: Array[Dictionary] = [
	{id = &"cowbell", at = &"barns", db = -9.0, unit = 9.0, pause = Vector2(7, 26), hours = Vector2(5, 20.5), seasons = [1.0, 0.0, 0.3, 0.7]},
	{id = &"cowbell", at = &"meadows", db = -6.0, unit = 11.0, pause = Vector2(3, 14), hours = Vector2(4.5, 21), seasons = [0.0, 1.0, 0.7, 0.0]},
	{id = &"life_cow", at = &"barns", db = -9.0, unit = 11.0, pause = Vector2(50, 160), hours = Vector2(5, 20), seasons = [1.0, 0.5, 1.0, 0.8]},
	{id = &"life_cow_low", at = &"barns", db = -10.0, unit = 7.0, pause = Vector2(25, 90), hours = Vector2(4.5, 21), seasons = [1.0, 0.3, 0.8, 1.0]},
	{id = &"sheepbell", at = &"meadows", db = -14.0, unit = 9.0, pause = Vector2(9, 40), hours = Vector2(5, 20.5), seasons = [0.6, 1.0, 0.7, 0.0]},
	{id = &"goatbell", at = &"barns", db = -14.0, unit = 8.0, pause = Vector2(12, 50), hours = Vector2(5.5, 20), seasons = [0.8, 0.8, 0.8, 0.4]},
	{id = &"life_sheep", at = &"meadows", db = -12.0, unit = 9.0, pause = Vector2(40, 140), hours = Vector2(5.5, 20), seasons = [0.8, 1.0, 0.8, 0.0]},
	{id = &"life_pig", at = &"yards", db = -15.0, unit = 6.0, pause = Vector2(50, 170), hours = Vector2(6, 19), seasons = [0.8, 0.8, 1.0, 0.6]},
	{id = &"life_goat", at = &"barns", db = -11.0, unit = 9.0, pause = Vector2(45, 130), hours = Vector2(6, 19), seasons = [1.0, 0.8, 0.8, 0.5]},
	{id = &"life_cock", at = &"yards", db = -8.0, unit = 13.0, pause = Vector2(16, 60), hours = Vector2(4.3, 8), seasons = [1.0, 1.0, 0.8, 0.5]},
	{id = &"life_dog", at = &"yards", db = -11.0, unit = 12.0, pause = Vector2(80, 260), hours = Vector2(5, 23), seasons = [1.0, 1.0, 1.0, 1.0]},
]
const TOWN: Array[Dictionary] = [
	{id = &"mallet", at = &"squares", db = -13.0, unit = 9.0, pause = Vector2(12, 45), hours = Vector2(7, 18), seasons = [1.0, 1.0, 1.0, 0.7]},
	{id = &"anvil", at = &"smithy", db = -16.0, unit = 11.0, pause = Vector2(6, 40), hours = Vector2(7, 17.5), seasons = [1.0, 1.0, 1.0, 1.0]},
	{id = &"life_dog", at = &"squares", db = -16.0, unit = 10.0, pause = Vector2(60, 200), hours = Vector2(5, 23.5), seasons = [1.0, 1.0, 1.0, 1.0]},
	{id = &"life_cock", at = &"squares", db = -15.0, unit = 12.0, pause = Vector2(16, 60), hours = Vector2(4.3, 8), seasons = [1.0, 1.0, 0.8, 0.5]},
	{id = &"life_cat", at = &"squares", db = -19.0, unit = 7.0, pause = Vector2(90, 300), hours = Vector2(18.5, 24), seasons = [1.0, 0.5, 0.4, 0.6]},
	{id = &"life_hen", at = &"squares", db = -17.0, unit = 6.0, pause = Vector2(20, 70), hours = Vector2(6, 18), seasons = [1.0, 1.0, 1.0, 0.6]},
	{id = &"life_gull", at = &"lake", db = -13.0, unit = 12.0, pause = Vector2(12, 60), hours = Vector2(6, 19), seasons = [0.5, 0.3, 0.8, 1.0]},
]
const REACH: float = 220.0
const CHOPS_IN_A_ROW: int = 9

var volume: float = 1.0

var _pool: SoundPool
var _shape: TerrainShape = TerrainShape.shared()
var _events: Array[Dictionary] = []
var _waits := PackedFloat32Array()
var _spots: Dictionary = {}
var _murmur: AudioStreamPlayer3D
var _next_chop: float = 6.0
var _chops: int = 0
var _next_cart: float = 9.0
var _cart: AudioStreamPlayer3D
var _cart_way := Vector3.ZERO


func _ready() -> void:
	_pool = SoundPool.make(self, 6, REACH)
	var plan: HamletPlan = _shape.hamlet
	if plan != null:
		_events = HAMLET
		_spots[&"barns"] = _shape.barns()
		_spots[&"yards"] = _on_ground(plan.yards)
		_spots[&"meadows"] = _on_ground(plan.meadows)
	elif not _shape.sound_places().is_empty():
		var places: Dictionary[StringName, Array] = _shape.sound_places()
		# A town of another time leaves out what it has not.
		_events = TOWN.filter(func(event: Dictionary) -> bool: return places.has(event.at))
		for kind: StringName in places:
			_spots[kind] = _on_ground(places[kind])
		if places.has(&"squares"):
			_murmur = Sounds.player_3d(self, &"murmur", -80.0, 14.0, Sounds.NEAR, true)
			_murmur.max_distance = 120.0
			_murmur.play(randf_range(0.0, 25.0))
	var ids: Array[StringName] = [&"cart", &"chop"]
	for event: Dictionary in _events:
		ids.append(event.id)
		_waits.append(randf_range(0.2, 1.0) * (event.pause as Vector2).y)
	if not _events.is_empty():
		Sounds.prepare(ids)


func live(delta: float, ear: Ear) -> void:
	if _events.is_empty():
		return
	var calm: float = 1.0 - smoothstep(0.4, 0.9, Weather.current.precipitation)
	var hour: float = DayClock.hours
	for i: int in _events.size():
		_waits[i] -= delta
		if _waits[i] > 0.0:
			continue
		var event: Dictionary = _events[i]
		var often: float = (event.seasons as Array)[int(Season.pick(0, 1, 2, 3))] * calm
		var hours: Vector2 = event.hours
		_waits[i] = randf_range(event.pause.x, event.pause.y) / maxf(often, 0.25)
		if (_spots[event.at] as Array).is_empty() or (_shape.hamlet != null and not _shape.hamlet.is_lived_in()):
			continue
		if often > 0.05 and hour > hours.x and hour < hours.y:
			_pool.say(event.id, (_spots[event.at] as Array).pick_random(), event.db + linear_to_db(volume), event.unit)
	if _murmur != null:
		_talk(delta, ear, calm)
		_drive(delta, calm)
	elif _shape.hamlet != null:
		_chop(delta, calm)


## The crowd is loudest on the nearest square and goes home in the evening.
func _talk(delta: float, ear: Ear, calm: float) -> void:
	var nearest: Vector3 = (_spots[&"squares"] as Array)[0]
	for square: Vector3 in _spots[&"squares"]:
		if square.distance_squared_to(ear.at) < nearest.distance_squared_to(ear.at):
			nearest = square
	_murmur.position = _murmur.position.lerp(nearest, 1.0 - exp(-0.8 * delta))
	var awake: float = smoothstep(5.5, 8.5, DayClock.hours) * smoothstep(20.5, 17.5, DayClock.hours)
	_murmur.volume_linear = 0.3 * volume * awake * lerpf(0.3, 1.0, calm)


## A cart rolls down a street, now and then.
func _drive(delta: float, calm: float) -> void:
	if _cart != null and _cart.playing:
		_cart.position += _cart_way * delta
		return
	_next_cart -= delta
	if _next_cart > 0.0:
		return
	_next_cart = randf_range(25.0, 80.0)
	if DayClock.hours > 6.5 and DayClock.hours < 18.5 and calm > 0.3:
		var from: Vector3 = (_spots[&"squares"] as Array).pick_random()
		_cart_way = Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * 1.4
		_cart = _pool.say(&"cart", from, -11.0 + linear_to_db(volume), 8.0)


## Somebody splits wood: a row of blows with pauses to set up the next log.
func _chop(delta: float, calm: float) -> void:
	_next_chop -= delta
	if _next_chop > 0.0:
		return
	var busy: float = Season.pick(0.7, 0.35, 1.0, 0.8) * calm
	if DayClock.hours < 7.0 or DayClock.hours > 17.5 or busy < 0.1:
		_next_chop = 10.0
		return
	_chops += 1
	_next_chop = randf_range(2.4, 5.0) if _chops % CHOPS_IN_A_ROW != 0 else randf_range(40.0, 130.0) / busy
	if (_spots[&"yards"] as Array).is_empty():
		return
	_pool.say(&"chop", (_spots[&"yards"] as Array)[0], -8.0 + linear_to_db(volume), 9.0, 0.08)


func _on_ground(places: Array) -> Array[Vector3]:
	var result: Array[Vector3] = []
	for place: Vector2 in places:
		result.append(_shape.on_ground(place, 1.5))
	return result
