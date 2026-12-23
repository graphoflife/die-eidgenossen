class_name TreeSingers
extends Node
## Animals one hears but rarely sees. A few soloists sit on fixed perches, each
## sings its own row of songs with pauses to listen, then another one starts
## elsewhere. Who sings depends on hour and season: a chorus at dawn in spring,
## crickets in summer, the stag in autumn, almost nothing in winter.

enum Seat { TREE, MEADOW, FAR, SKY }

## Most soloists at the same time, at the best hour of spring.
@export var most_singers: int = 5
@export var nearest: float = 14.0
@export var furthest: float = 55.0
@export var volume_db: float = -7.0
## A soloist further away than this is forgotten, metres.
@export var give_up: float = 120.0

## hours: from, until (over midnight when from > until). seasons: weight in
## spring, summer, autumn, winter. pause: seconds between songs. songs: how many
## before it moves on. top: highest ground, metres above the sea. db: compared with volume_db;
## the recorded blackbird and robin are quieter than the calculated voices.
const SINGERS: Array[Dictionary] = [
	{id = &"blackbird", hours = Vector2(4.2, 8.0), seasons = [5.0, 2.0, 0.0, 0.0], pause = Vector2(3.0, 7.0), songs = 14, top = 1400.0, seat = Seat.TREE, db = 7.0},
	{id = &"blackbird", hours = Vector2(17.0, 20.6), seasons = [5.0, 2.5, 0.0, 0.0], pause = Vector2(3.0, 7.5), songs = 14, top = 1400.0, seat = Seat.TREE, db = 7.0},
	{id = &"robin", hours = Vector2(4.0, 20.8), seasons = [3.0, 1.0, 2.0, 0.6], pause = Vector2(3.5, 8.0), songs = 10, top = 1700.0, seat = Seat.TREE, db = 5.0},
	{id = &"finch", hours = Vector2(5.2, 19.0), seasons = [3.5, 1.2, 0.0, 0.0], pause = Vector2(6.0, 11.0), songs = 10, top = 1700.0, seat = Seat.TREE, db = 0.0},
	{id = &"tit", hours = Vector2(5.2, 18.0), seasons = [2.5, 0.5, 0.2, 0.5], pause = Vector2(3.5, 8.0), songs = 8, top = 1700.0, seat = Seat.TREE, db = -1.0},
	{id = &"titcall", hours = Vector2(7.0, 17.5), seasons = [0.5, 0.8, 2.0, 2.0], pause = Vector2(3.0, 12.0), songs = 6, top = 1700.0, seat = Seat.TREE, db = -5.0},
	{id = &"thrush", hours = Vector2(4.4, 8.5), seasons = [3.0, 0.8, 0.0, 0.0], pause = Vector2(2.0, 5.0), songs = 16, top = 1700.0, seat = Seat.TREE, db = 0.0},
	{id = &"thrush", hours = Vector2(17.5, 20.8), seasons = [3.0, 0.8, 0.0, 0.0], pause = Vector2(2.0, 5.0), songs = 16, top = 1700.0, seat = Seat.TREE, db = 0.0},
	{id = &"woodpecker", hours = Vector2(6.0, 12.0), seasons = [1.4, 0.1, 0.0, 0.3], pause = Vector2(9.0, 24.0), songs = 6, top = 1800.0, seat = Seat.TREE, db = 0.0},
	{id = &"swift", hours = Vector2(6.5, 20.5), seasons = [0.0, 2.0, 0.0, 0.0], pause = Vector2(4.0, 14.0), songs = 6, top = 1000.0, seat = Seat.SKY, db = -4.0},
	{id = &"fox", hours = Vector2(20.0, 5.0), seasons = [0.1, 0.0, 0.1, 0.7], pause = Vector2(6.0, 18.0), songs = 5, top = 2300.0, seat = Seat.FAR, db = -4.0},
	{id = &"cuckoo", hours = Vector2(4.8, 12.0), seasons = [0.8, 0.2, 0.0, 0.0], pause = Vector2(16.0, 30.0), songs = 3, top = 1600.0, seat = Seat.FAR, db = 1.0},
	{id = &"owl", hours = Vector2(20.8, 4.2), seasons = [1.0, 0.5, 1.4, 1.0], pause = Vector2(14.0, 34.0), songs = 5, top = 1400.0, seat = Seat.FAR, db = 0.0},
	{id = &"stag", hours = Vector2(18.0, 8.0), seasons = [0.0, 0.0, 2.2, 0.0], pause = Vector2(18.0, 50.0), songs = 5, top = 2000.0, seat = Seat.FAR, db = 3.0},
	{id = &"raven", hours = Vector2(7.0, 17.0), seasons = [0.2, 0.1, 0.5, 0.9], pause = Vector2(14.0, 40.0), songs = 3, top = 2300.0, seat = Seat.SKY, db = 0.0},
	{id = &"jackdaw", hours = Vector2(7.0, 18.0), seasons = [0.3, 0.2, 1.4, 0.5], pause = Vector2(4.0, 14.0), songs = 6, top = 1000.0, seat = Seat.SKY, db = -3.0},
	{id = &"cricket", hours = Vector2(17.5, 1.5), seasons = [0.0, 6.0, 0.4, 0.0], pause = Vector2(5.0, 9.0), songs = 16, top = 1400.0, seat = Seat.MEADOW, db = -4.0},
	{id = &"grasshopper", hours = Vector2(9.0, 18.5), seasons = [0.0, 6.0, 1.2, 0.0], pause = Vector2(3.0, 9.0), songs = 12, top = 2200.0, seat = Seat.MEADOW, db = -4.0},
]

var sense: Surroundings
var sounds: LifeSounds

## {singer, at, wait, left}
var _soloists: Array[Dictionary] = []
var _next: float = 1.5


func live(delta: float) -> void:
	_next -= delta
	if _next <= 0.0:
		_next = randf_range(1.5, 5.0)
		if _soloists.size() < _wanted():
			_invite()
	for i: int in range(_soloists.size() - 1, -1, -1):
		var solo: Dictionary = _soloists[i]
		solo.wait -= delta
		if solo.wait > 0.0:
			continue
		var singer: Dictionary = solo.singer
		if solo.left <= 0 or not _awake(singer) or (solo.at as Vector3).distance_to(sense.eye) > give_up:
			_soloists.remove_at(i)
			continue
		solo.left -= 1
		solo.wait = randf_range(singer.pause.x, singer.pause.y)
		sounds.say(singer.id, 0, solo.at, volume_db + singer.db)


## How many voices this hour bears.
func _wanted() -> int:
	var hour: float = DayClock.april_hour()
	var dawn: float = smoothstep(4.0, 5.2, hour) * smoothstep(9.0, 6.5, hour)
	var dusk: float = smoothstep(16.5, 18.5, hour) * smoothstep(21.0, 19.8, hour)
	var share: float = maxf(maxf(dawn, 0.7 * dusk), 0.4)
	share *= Season.pick(1.0, 0.8, 0.45, 0.25)
	share *= 1.0 - 0.8 * smoothstep(0.1, 0.6, Weather.current.precipitation)
	if Weather.current.precipitation > 0.7 or Weather.temperature_at(sense.eye.y) < -9.0:
		return 0
	return maxi(roundi(most_singers * share), 1)


func _invite() -> void:
	var singer: Dictionary = _choose()
	if singer.is_empty():
		return
	var seat: Vector3 = _find_seat(singer.seat)
	if seat != Vector3.INF:
		_soloists.append({singer = singer, at = seat, wait = randf_range(0.0, 2.0), left = randi_range(ceili(singer.songs * 0.5), singer.songs)})


func _choose() -> Dictionary:
	var total: float = 0.0
	var awake: Array[Dictionary] = []
	for singer: Dictionary in SINGERS:
		if _awake(singer):
			awake.append(singer)
			total += _weight(singer)
	var pick: float = randf() * total
	for singer: Dictionary in awake:
		pick -= _weight(singer)
		if pick <= 0.0:
			return singer
	return {}


func _awake(singer: Dictionary) -> bool:
	var hour: float = DayClock.april_hour()
	var from: float = singer.hours.x
	var until: float = singer.hours.y
	var now: bool = hour > from and hour < until if from < until else hour > from or hour < until
	return now and sense.shape.sea_height(sense.eye.y) < singer.top and _weight(singer) > 0.0


func _weight(singer: Dictionary) -> float:
	return (singer.seasons as Array)[int(Season.pick(0, 1, 2, 3))]


func _find_seat(seat: Seat) -> Vector3:
	for i: int in 10:
		var place: Vector3 = sense.around(sense.eye, nearest, furthest)
		var woods: float = sense.shape.forest_at(place.x, place.z, place.y)
		match seat:
			Seat.TREE:
				if woods > 0.3:
					return place + Vector3.UP * randf_range(5.0, 11.0)
			Seat.MEADOW:
				if woods < 0.2 and not sense.shape.is_wet(place.x, place.z) and not sense.shape.is_paved(place.x, place.z):
					return sense.eye.lerp(place, 0.4) * Vector3(1, 0, 1) + Vector3.UP * (place.y + 0.2)
			Seat.FAR:
				return place + (place - sense.eye).normalized() * 45.0 + Vector3.UP * 6.0
			Seat.SKY:
				return place + Vector3.UP * randf_range(25.0, 50.0)
	return Vector3.INF
