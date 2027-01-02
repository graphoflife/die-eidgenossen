extends CanvasLayer
## Leads from one place to another: fades out, changes the scene, fades in.

@export var fade_seconds: float = 0.8
## The walk takes most of a day.
@export var arrival_hour: float = 16.2

## Places with a scene of their own that are not on the big map yet.
const SCENES: Dictionary = {
	&"dev": "res://scenes/dev_world.tscn",
	&"lab": "res://scenes/lab.tscn",
	&"lab_meadow": "res://scenes/lab_meadow.tscn",
	&"lab_high": "res://scenes/lab_high.tscn",
	&"lab_shore": "res://scenes/lab_shore.tscn",
	&"lab_gorge": "res://scenes/lab_gorge.tscn",
	&"lab_village": "res://scenes/lab_village.tscn",
	&"lab_collection": "res://scenes/lab_collection.tscn",
	&"kit": "res://scenes/kit_sheets.tscn",
	&"valley": "res://scenes/valley.tscn",
}
const WORDS: Dictionary = {
	&"dev": "To the practice ground",
	&"lab": "To the lab",
	&"lab_meadow": "To the meadow",
	&"lab_high": "To rock and snow",
	&"lab_shore": "To the lake shore",
	&"lab_gorge": "To the gorge",
	&"lab_village": "To the village street",
	&"lab_collection": "To the collection",
	&"valley": "To the valley\nwith the closed road",
}
## Where one probably goes next from a place: its file is read while one is still there.
const LIKELY_NEXT: Dictionary[StringName, StringName] = {&"title": &"lab", &"lab": &"valley"}
const READS_AHEAD_AFTER: float = 3.0
const TITLE_SCENE: String = "res://scenes/title.tscn"
const OPEN_SCENE: String = "res://scenes/open.tscn"
## Whoever walks on this deep inside a region gets the region, else open land.
const REGION_INSIDE: float = 60.0
@export var walk_fade_seconds: float = 0.35
## The middle of the next open square lies so far ahead of the walker, metres.
@export var look_ahead: float = 200.0

## A mission or landscape has been opened and its scene runs, see Cards.
signal started(card: Dictionary)

## What is being played now, see Cards; empty = walking freely.
var card: Dictionary = {}
## Empty at the start of the game, else the place one comes from.
var came_from: StringName = &""

## Where to put the traveller on the big map, Swiss coordinates; INF = where
## the road of the place arrives.
var arrive_at := Vector2.INF
## Direction of the view when walking on, radians; INF = as the place says.
var arrive_turn: float = INF
## Whoever swims over a border goes on swimming; after a journey one stands on dry land.
var arrives_swimming: bool = false

## False: every journey fades out and in, without the view from above.
@export var flies: bool = true
## The journey under way, null = none.
var flight: Flight
## How the last journey went: &"flight", &"clouds" or &"card".
var last_way: StringName = &""
## Flying on without a stop.
var stream := WorldStream.new()
## Ends the game.
var farewell := Farewell.new()

var _dark := ColorRect.new()
var _label := Label.new()
var _busy: bool = false
var _next_card: Dictionary = {}
var _announced: String = ""


## Nobody may still be reading the map while the game takes itself apart.
func _exit_tree() -> void:
	SwissLand.forget()
	WayFinder.rest()


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(stream)
	add_child(farewell)
	add_child(LandCredit.new())
	_dark.color = Ink.DARK
	_dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.add_theme_font_override(&"font", Ink.font(&"light"))
	_label.add_theme_font_size_override(&"font_size", 34)
	_label.add_theme_color_override(&"font_color", Ink.PAPER)
	_dark.add_child(_label)
	_dark.modulate.a = 0.0
	_dark.visible = false
	add_child(_dark)
	var timer := Timer.new()
	timer.wait_time = READS_AHEAD_AFTER
	timer.autostart = true
	timer.timeout.connect(_read_ahead)
	add_child(timer)


func _read_ahead() -> void:
	var here: Node = get_tree().current_scene
	if _busy or here == null:
		return
	var is_title: bool = here.scene_file_path == TITLE_SCENE
	# The title still builds its own picture.
	if is_title and not (here.get(&"stage") as TitleStage).is_ready_now():
		return
	var id: StringName = &"title" if is_title else TerrainShape.place
	if LIKELY_NEXT.has(id):
		PlaceLoader.fetch_early(scene_of(LIKELY_NEXT[id]))


func is_busy() -> bool:
	return _busy


func scene_of(id: StringName) -> String:
	return OPEN_SCENE if id == &"open" else SCENES.get(id, Regions.find(id).get("scene", ""))


## To a place with a name: one of SCENES or a region of the big map. year 0 and no season = as now.
## Never change the year yourself before: the old place would build its land once more, on
## several cores at once, and the game could stand still for ever.
func travel(to: StringName, year: int = 0, season: StringName = &"") -> void:
	var trip := Trip.new()
	trip.to = to
	trip.season = season
	if year != 0:
		trip.year = year
	var region: Dictionary = Regions.find(to)
	trip.words = Words.of(region, "words" if region.has("words") else "name") if not region.is_empty() else WORDS.get(to, "")
	# A place of another time takes one there.
	if not region.is_empty():
		trip.year = Regions.year_in(region, trip.year)
	await _go(trip)


## To any point of the big map, Swiss coordinates. Opens the region that is
## modelled there in that year, else the open land.
func visit(point: Vector2, words: String = "", year: int = WorldTime.year) -> void:
	await _go(_trip_to(point, year, words))


## Walking freely from a menu: place, year, season, hour and weather as in play(),
## but nothing is played.
func walk(where: Dictionary) -> void:
	await _go(_trip_of(where))


## For the map: to a landmark of a modelled place, Swiss coordinates, at any time.
## year 0 = as now; hour below 0 = as long as the way takes. at_once: the picture
## only fades out and in, without the view from above.
func go_to(point: Vector2, year: int = 0, hour: float = -1.0, at_once: bool = false) -> void:
	if _busy:
		return
	var trip: Trip = _trip_to(point, year if year != 0 else WorldTime.year)
	trip.hour = hour
	if trip.year == WorldTime.year and trip.to != &"open" and trip.to == TerrainShape.place and Flight.can_start(get_tree()):
		arrive_turn = INF
		arrives_swimming = false
		arrive_at = point
		await _step_over(hour)
		return
	await _go(trip, at_once)


func _trip_to(point: Vector2, year: int, words: String = "") -> Trip:
	var trip := Trip.new()
	trip.point = point
	trip.year = year
	var region: Dictionary = Regions.at(point, 0.0, year)
	trip.to = StringName(region.get("id", &"open"))
	trip.year = Regions.year_in(region, year)
	trip.words = words if words != "" or region.is_empty() else Words.of(region, "name")
	return trip


## A line of the menu or a card, see Cards.
func _trip_of(what: Dictionary) -> Trip:
	var trip := Trip.new()
	if what.has("region"):
		trip.to = StringName(what.region)
		trip.year = int(what.year)
	else:
		trip = _trip_to(what.middle, int(what.year))
	trip.words = Words.of(what, "name")
	trip.season = StringName(what.season)
	trip.day = what.get("day", 0)
	trip.hour = what.hour
	trip.weather = StringName(what.get("weather", "clear"))
	trip.turn = what.get("turn", INF)
	return trip


## Which way a journey takes: &"flight" between two places in Switzerland, &"clouds"
## to and from what is nowhere there, &"card" = a dark picture with words.
func way_of(trip: Trip) -> StringName:
	if not flies or scene_of(trip.to) == "":
		return &"card"
	if not trip.walks_on and trip.is_on_the_map() and Flight.can_start(get_tree()):
		return &"flight"
	return &"clouds"


## Every journey begins here. Should flight or clouds fail, the card remains.
func _go(trip: Trip, at_once: bool = false) -> void:
	if _busy:
		return
	_busy = true
	arrive_at = trip.point
	arrive_turn = trip.turn
	arrives_swimming = trip.swims
	await stream.settle(not at_once and way_of(trip) == &"flight")
	card = {}
	_next_card = trip.card
	last_way = &"card" if at_once else way_of(trip)
	var arrived: bool = false
	if last_way == &"flight":
		flight = Flight.new()
		get_tree().root.add_child(flight)
		arrived = await flight.fly(trip, scene_of(trip.to))
		flight.queue_free()
		flight = null
	elif last_way == &"clouds":
		var clouds := CloudWay.new()
		get_tree().root.add_child(clouds)
		var from: StringName = TerrainShape.place
		await clouds.leave(trip.walks_on)
		came_from = from
		arrived = await clouds.arrive(trip, scene_of(trip.to))
		clouds.queue_free()
	if arrived:
		_settle()
		return
	last_way = &"card"
	var fade: float = walk_fade_seconds if trip.walks_on else fade_seconds
	await _fade_out(trip.words, fade)
	await _leave()
	trip.change_time()
	if trip.hour >= 0.0:
		DayClock.set_hours(trip.hour)
	elif trip.point == Vector2.INF and trip.to != &"dev":
		DayClock.set_hours(minf(arrival_hour, DayClock.sunset() - 1.5))
	trip.choose_land()
	_open(scene_of(trip.to), fade)


## The scene of a mission or landscape joins its place, still out of sight.
func begin_card(place: Node) -> void:
	card = _next_card
	_next_card = {}
	if card.get("scene", "") != "":
		place.add_child((load(card.scene) as PackedScene).instantiate())


func _settle() -> void:
	_busy = false
	if not card.is_empty():
		started.emit(card)
	else:
		_announce()


## Another landmark of the same place: nothing has to be loaded.
func _step_over(hour: float) -> void:
	_busy = true
	var place: Node = get_tree().current_scene
	var player: Player = place.get_node(^"Player")
	var before: Vector3 = player.position
	place.call(&"greet", player)
	var there: Vector3 = player.global_position
	player.position = before
	var arrive: Callable = func(now: bool) -> Vector3:
		if now:
			player.put_at(there)
			(place as PlaceRoot).step_free(player)
			if hour >= 0.0:
				DayClock.set_hours(hour)
		return there + Vector3.UP * 2.0
	if flies:
		var hop := Hop.new()
		get_tree().root.add_child(hop)
		await hop.fly(player, arrive)
		hop.queue_free()
		last_way = &"hop"
	else:
		await _fade_out("", walk_fade_seconds)
		arrive.call(true)
		await get_tree().create_timer(0.4).timeout
		await create_tween().tween_property(_dark, ^"modulate:a", 0.0, fade_seconds).finished
		_dark.visible = false
		last_way = &"card"
	_busy = false


## The same spot in another year, with the same view. Hour, season and weather go on.
func change_year(year: int) -> void:
	var shape: TrueShape = TerrainShape.shared() as TrueShape
	var player: Node3D = get_tree().get_first_node_in_group(&"player")
	if _busy or shape == null or player == null:
		return
	var here: Vector2 = shape.to_swiss(player.global_position.x, player.global_position.z)
	# A fire of another visit does not burn on.
	ChapelBridge.in_flames = false
	var trip: Trip = _trip_to(here, year, str(year))
	trip.turn = player.get_node(^"CameraRig").get(&"yaw")
	await _go(trip)


## Starts a mission or a landscape: place, year, season, hour and weather as its
## file says. Its scene is added to the place before the picture comes back.
func play(what: Dictionary) -> void:
	var trip: Trip = _trip_of(what)
	trip.card = what
	await _go(trip)


## Back to the title and its menu.
func to_title() -> void:
	if _busy:
		return
	_busy = true
	# The title begins in the dark and lights up by itself.
	await stream.settle()
	var clouds: CloudWay = null
	if flies:
		clouds = CloudWay.new()
		get_tree().root.add_child(clouds)
		await clouds.leave()
	await _fade_out("", fade_seconds)
	if clouds != null:
		clouds.queue_free()
		Prompt.visible = true
	last_way = &"clouds" if flies else &"card"
	await _leave()
	_open(TITLE_SCENE, fade_seconds)


## The land goes on: the next square opens around the traveller.
func walk_on(point: Vector2) -> void:
	if _busy:
		return
	var player: Player = get_tree().get_first_node_in_group(&"player")
	var trip: Trip = _trip_to(point, WorldTime.year)
	if Regions.at(point, REGION_INSIDE).is_empty():
		trip.to = &"open"
	trip.walks_on = true
	trip.words = ""
	trip.turn = player.get_node(^"CameraRig").get(&"yaw")
	trip.swims = TerrainShape.shared().water_depth_at(player.global_position.x, player.global_position.z) > player.swim_depth
	# The new square lies mostly ahead, so one walks longer before the next change.
	trip.ahead = Vector2(-sin(trip.turn), cos(trip.turn)) * look_ahead
	await _go(trip)


func _fade_out(words: String, fade: float) -> void:
	_busy = true
	_label.text = words
	_dark.visible = true
	await create_tween().tween_property(_dark, ^"modulate:a", 1.0, fade).finished


## The old place must be gone before the land may change: until then its
## background tasks still ask for it.
func _leave() -> void:
	Prompt.clear()
	card = {}
	came_from = TerrainShape.place
	if get_tree().current_scene != null:
		get_tree().unload_current_scene()
	await get_tree().process_frame
	await get_tree().process_frame
	TerrainShape.between = null


func _open(scene: String, fade: float) -> void:
	get_tree().change_scene_to_file(scene)
	# Building the land blocks for some seconds; then a moment to settle.
	await get_tree().process_frame
	if not _next_card.is_empty():
		while get_tree().current_scene == null:
			await get_tree().process_frame
		begin_card(get_tree().current_scene)
	await get_tree().create_timer(0.6).timeout
	await create_tween().tween_property(_dark, ^"modulate:a", 0.0, fade * 1.5).finished
	_dark.visible = false
	_settle()


## "Entlebuch, 1478", once on arriving; walking on inside the same place says nothing.
func _announce() -> void:
	var title: String = Here.title() if get_tree().current_scene.scene_file_path != TITLE_SCENE else ""
	if title == _announced:
		return
	_announced = title
	if title == "" or not (Options.remembers or Options.for_tools):
		return
	var line := LandscapeTitle.new()
	get_tree().current_scene.add_child(line)
	line.show_words(title, Here.moment())
