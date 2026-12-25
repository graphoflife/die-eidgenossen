extends Node
## Quiet music behind the walking, made by tools/make_mood_music.py. Out of doors
## only short thoughts with long silence between them, for hour, rain, snow and some
## places; in a town or an inn a whole piece now and then, on the title its own. Silent on summits and benches, in a storm, in
## stories and whenever the hands are busy: there wind, birds and tools are enough.

## Loudness of all music, dB; the volume from the settings comes on top.
@export_range(-40.0, 6.0) var volume_db: float = -5.0
## Real seconds of silence between two pieces: shortest, longest.
@export var pause_outside := Vector2(50.0, 130.0)
@export var pause_town := Vector2(40.0, 90.0)
@export var pause_title := Vector2(6.0, 9.0)
## After arriving somewhere, one first hears the place itself.
@export var first_pause := Vector2(14.0, 24.0)
@export var fade_out_seconds: float = 5.0
@export_group("Where")
## So many houses within so many metres are a town.
@export var town_houses: int = 14
@export var town_radius: float = 90.0
## A summit stands this much above the land around it, metres, measured at this distance.
@export var summit_rise: float = 70.0
@export var summit_reach: float = 300.0
## Of eight directions, so many may still go uphill.
@export var summit_higher_sides: int = 1
@export var storm_wind: float = 14.0
@export var storm_rain: float = 0.92
## In thicker fog one listens.
@export var fog_limit: float = 0.1
## So much rain, so much snow on the ground makes a mood of its own, 0-1.
@export var some_rain: float = 0.12
@export var some_snow: float = 0.5
## Hours before and after sunrise and sunset that count as first and last light.
@export var dawn_hours := Vector2(0.7, 1.0)
@export var dusk_hours := Vector2(1.0, 0.6)
## In a room of an inn there is music from this hour on.
@export var inn_from: float = 16.5

const BUS: StringName = &"Music"
const FOLDER: String = "res://assets/audio/mood/"
const TITLE_SCENE: String = "res://scenes/title.tscn"
## Mood > its pieces. No entry = silence.
const PIECES: Dictionary[StringName, Array] = {
	&"title": ["title"],
	&"town_day": ["lucerne_day"],
	&"town_night": ["lucerne_night"],
	&"promenade": ["promenade"],
	&"inn": ["inn"],
	&"village": ["village", "nature_day_2", "nature_day_3"],
	&"ranft": ["ranft", "nature_day_4", "nature_night_2"],
	&"ruetli": ["ruetli", "nature_day_1", "nature_day_5"],
	&"goldau_after": ["goldau_after", "nature_night_3"],
	&"day": ["nature_day_1", "nature_day_2", "nature_day_3", "nature_day_4", "nature_day_5", "nature_day_6"],
	&"night": ["nature_night_1", "nature_night_2", "nature_night_3", "nature_night_4"],
	&"dawn": ["dawn_1", "dawn_2"],
	&"dusk": ["dusk_1", "dusk_2"],
	&"rain": ["rain_1", "rain_2"],
	&"winter": ["winter_1", "winter_2", "winter_3"],
}
## Places with a feeling of their own: how the name of the scene begins > mood.
const PLACES: Dictionary[String, StringName] = {
	"ranft": &"ranft", "ruetli": &"ruetli", "goldau_1807": &"goldau_after", "lucerne_19": &"promenade", "lucerne_20": &"promenade",
}
## One does not walk softly from these into others: the piece fades out.
const OF_THEIR_OWN: Array[StringName] = [&"title", &"town_day", &"town_night", &"promenade", &"inn"]
const LOOK_SECONDS: float = 1.0
const VILLAGE_NEAR: float = 10.0

var mood: StringName = &"silence"
## The piece that plays now, "" = silence.
var piece: String = ""

var _player := AudioStreamPlayer.new()
var _wait: float = 4.0
var _look: float = 0.0
var _scene: Node
var _last: Dictionary = {}
var _fade: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Here and now: a place is built on another core, and new buses speak to every player.
	Sounds.make_buses()
	AudioServer.add_bus()
	var index: int = AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, BUS)
	AudioServer.set_bus_send(index, &"Master")
	_player.bus = BUS
	_player.finished.connect(_piece_over)
	add_child(_player)


func _process(delta: float) -> void:
	_look -= delta
	if _look <= 0.0:
		_look = LOOK_SECONDS
		_set_mood(_feel())
		_set_volume()
	if piece != "" or not PIECES.has(mood):
		return
	_wait -= delta
	if _wait <= 0.0:
		_begin()


## What fits here and now.
func _feel() -> StringName:
	var scene: Node = get_tree().current_scene
	if scene == null or Journey.is_busy():
		return &"silence"
	if scene != _scene:
		_scene = scene
		_wait = 1.5 if scene.scene_file_path == TITLE_SCENE else _between(first_pause)
	if scene.scene_file_path == TITLE_SCENE:
		return &"title"
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player == null or Landscape.running() != null or not Journey.card.is_empty():
		return &"silence"
	var hour: float = DayClock.hours
	if player.skill == null or player.skill is Resting:
		if is_in_inn(player.global_position) and (hour > inn_from or hour < 1.0):
			return &"inn"
	# A tray wants the ears: every table murmurs in its own tone.
	if player.skill != null or player.hands.spins():
		return &"silence"
	var sky: WeatherParams = Weather.current
	if sky.wind_speed > storm_wind or sky.precipitation > storm_rain or sky.fog_density > fog_limit:
		return &"silence"
	return _feel_place(scene, TerrainShape.shared(), player.global_position, hour)


func _feel_place(scene: Node, shape: TerrainShape, here: Vector3, hour: float) -> StringName:
	var at := Vector2(here.x, here.z)
	var place: String = scene.scene_file_path.get_file()
	for start: String in PLACES:
		if place.begins_with(start):
			return PLACES[start]
	var dark: bool = hour < DayClock.sunrise() - dawn_hours.x or hour > DayClock.sunset() + dusk_hours.y
	if is_in_town(shape, at):
		return &"town_night" if dark else &"town_day"
	if is_on_summit(shape, at):
		return &"silence"
	if dark:
		return &"night"
	if Weather.rainfall_at(here.y) > some_rain:
		return &"rain"
	if hour < DayClock.sunrise() + dawn_hours.y:
		return &"dawn"
	if hour > DayClock.sunset() - dusk_hours.x:
		return &"dusk"
	if is_in_village(shape, at):
		return &"village"
	return &"winter" if Weather.snow_cover_at(here.y) > some_snow else &"day"


func is_in_inn(here: Vector3) -> bool:
	for room: RoomZone in get_tree().get_nodes_in_group(RoomZone.GROUP):
		var off: Vector3 = room.to_local(here).abs() - room.size * 0.5
		if room.get_parent() is Inn and maxf(off.x, maxf(off.y - 0.5, off.z)) < 0.0:
			return true
	return false


## Several houses around, felt at two rings of points; a single hut is not enough.
func is_in_village(shape: TerrainShape, at: Vector2) -> bool:
	var near: int = 1 if shape.building_distance(at.x, at.y) < VILLAGE_NEAR else 0
	for i: int in 16:
		var there: Vector2 = at + Vector2.from_angle(TAU * i / 8.0) * (30.0 if i < 8 else 55.0)
		if shape.building_distance(there.x, there.y) < VILLAGE_NEAR:
			near += 1
	return near >= 3


func is_in_town(shape: TerrainShape, at: Vector2) -> bool:
	if not shape.is_town():
		return false
	var near: int = 0
	for house: Dictionary in shape.houses():
		if at.distance_squared_to(house.at) < town_radius * town_radius:
			near += 1
			if near >= town_houses:
				return true
	return false


func is_on_summit(shape: TerrainShape, at: Vector2) -> bool:
	var here: float = shape.height_at(at.x, at.y)
	var around: float = 0.0
	var higher: int = 0
	for i: int in 8:
		var there: Vector2 = at + Vector2.from_angle(TAU * i / 8.0) * summit_reach
		var height: float = shape.height_at(there.x, there.y)
		around += height / 8.0
		if height > here:
			higher += 1
	return here - around > summit_rise and higher <= summit_higher_sides


func _set_mood(new: StringName) -> void:
	if new == mood:
		return
	var before: StringName = mood
	mood = new
	# Dusk or a shower does not cut a piece off; it may end in peace.
	var town: bool = before in [&"town_day", &"town_night"] and new in [&"town_day", &"town_night"]
	var other_world: bool = not PIECES.has(new) or ((before in OF_THEIR_OWN or new in OF_THEIR_OWN) and not town)
	if piece != "" and other_world:
		_fade_out()
	elif piece == "" and new in OF_THEIR_OWN:
		_wait = minf(_wait, _between(first_pause))


func _begin() -> void:
	var choice: Array = PIECES[mood].duplicate()
	if choice.size() > 1:
		choice.erase(_last.get(mood, ""))
	piece = choice.pick_random()
	_last[mood] = piece
	if _fade != null:
		_fade.kill()
	_player.stream = load(FOLDER + piece + ".ogg")
	_player.volume_db = 0.0
	_player.play()


func _fade_out() -> void:
	if _fade != null:
		_fade.kill()
	_fade = create_tween()
	_fade.tween_property(_player, ^"volume_db", -60.0, fade_out_seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_fade.tween_callback(func() -> void:
		_player.stop()
		_piece_over())


func _piece_over() -> void:
	piece = ""
	match mood:
		&"title": _wait = _between(pause_title)
		&"town_day", &"town_night", &"promenade", &"inn": _wait = _between(pause_town)
		_: _wait = _between(pause_outside)


## The settings have a slider for music; without them it is simply full.
func _set_volume() -> void:
	var options: Node = get_node_or_null(^"/root/Options")
	var chosen: float = options.call(&"music_db") if options != null else 0.0
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(BUS), volume_db + chosen)


func _between(range_seconds: Vector2) -> float:
	return randf_range(range_seconds.x, range_seconds.y)
