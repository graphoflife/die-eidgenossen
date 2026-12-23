extends CanvasLayer
## Leads from one place to another: fades out, changes the scene, fades in.

@export var fade_seconds: float = 0.8
## The walk takes most of a day.
@export var arrival_hour: float = 16.2

## Places with a scene of their own that are not on the big map yet.
const SCENES: Dictionary = {&"entlebuch": "res://scenes/main.tscn", &"lucerne": "res://scenes/lucerne.tscn", &"dev": "res://scenes/dev_world.tscn"}
const WORDS: Dictionary = {&"entlebuch": "Back up the valley, into the Entlebuch", &"lucerne": "Down to Lucerne", &"dev": "To the practice ground"}
## The small old Lucerne: replaced by the region lucerne_1478. No road leads
## there any more, only tools still open it.
const RETIRED: Array[StringName] = [&"lucerne"]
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

var _dark := ColorRect.new()
var _label := Label.new()
var _busy: bool = false


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	_dark.color = Color(0.03, 0.03, 0.035)
	_dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override(&"font_size", 30)
	_label.add_theme_color_override(&"font_color", Color(0.86, 0.80, 0.68))
	_dark.add_child(_label)
	_dark.modulate.a = 0.0
	_dark.visible = false
	add_child(_dark)


func is_busy() -> bool:
	return _busy


func scene_of(id: StringName) -> String:
	return OPEN_SCENE if id == &"open" else SCENES.get(id, Regions.find(id).get("scene", ""))


## To a place with a name: one of SCENES or a region of the big map.
func travel(to: StringName) -> void:
	if _busy:
		return
	var region: Dictionary = Regions.find(to)
	arrive_at = Vector2.INF
	arrive_turn = INF
	await _fade_out(region.get("words", region.name) if not region.is_empty() else WORDS[to], fade_seconds)
	await _leave()
	# A place of another time takes one there.
	if not region.is_empty() and not WorldTime.holds(region):
		WorldTime.use(clampi(WorldTime.year, int(region.get("from", WorldTime.year)), int(region.get("to", WorldTime.year))))
	DayClock.set_hours(minf(arrival_hour, DayClock.sunset() - 1.5))
	_open(scene_of(to), fade_seconds)


## To any point of the big map, Swiss coordinates. Opens the region that is
## modelled there in that year, else the open land.
func visit(point: Vector2, words: String = "", year: int = WorldTime.year) -> void:
	if _busy:
		return
	arrive_turn = INF
	await _fade_out(words, fade_seconds)
	await _leave()
	WorldTime.use(year)
	_open_at(point, fade_seconds, 0.0)


## Starts a mission or a landscape: place, year, season, hour and weather as its
## file says. Its scene is added to the place before the picture comes back.
func play(what: Dictionary) -> void:
	if _busy:
		return
	arrive_turn = INF
	await _fade_out(what.name, fade_seconds)
	await _leave()
	card = what
	WorldTime.use(int(what.year))
	Season.use(StringName(what.season))
	DayClock.set_hours(what.hour)
	Weather.jump_to(StringName(what.get("weather", "clear")))
	if what.has("region"):
		arrive_at = Vector2.INF
		_open(scene_of(StringName(what.region)), fade_seconds)
	else:
		_open_at(what.middle, fade_seconds, 0.0)


## The land goes on: the next square opens around the traveller.
func walk_on(point: Vector2) -> void:
	if _busy:
		return
	await _fade_out("", walk_fade_seconds)
	var player: Node3D = get_tree().get_first_node_in_group(&"player")
	arrive_turn = (player.get_node("CameraRig") as Node3D).get(&"yaw")
	await _leave()
	_open_at(point, walk_fade_seconds, REGION_INSIDE)


func _fade_out(words: String, fade: float) -> void:
	_busy = true
	_label.text = words
	_dark.visible = true
	await create_tween().tween_property(_dark, ^"modulate:a", 1.0, fade).finished


## The old place must be gone before the land may change: until then its
## background tasks still ask for it.
func _leave() -> void:
	card = {}
	came_from = TerrainShape.place
	if get_tree().current_scene != null:
		get_tree().unload_current_scene()
	await get_tree().process_frame
	await get_tree().process_frame


func _open_at(point: Vector2, fade: float, inside: float) -> void:
	arrive_at = point
	var region: Dictionary = Regions.at(point, inside)
	if region.is_empty():
		# The new square lies mostly ahead, so one walks longer before the next fade.
		var ahead: Vector2 = Vector2(-sin(arrive_turn), cos(arrive_turn)) * look_ahead if arrive_turn != INF else Vector2.ZERO
		OpenShape.choose(point + ahead)
	_open(region.get("scene", OPEN_SCENE), fade)


func _open(scene: String, fade: float) -> void:
	get_tree().change_scene_to_file(scene)
	# Building the land blocks for some seconds; then a moment to settle.
	await get_tree().process_frame
	if not card.is_empty() and card.get("scene", "") != "":
		while get_tree().current_scene == null:
			await get_tree().process_frame
		get_tree().current_scene.add_child((load(card.scene) as PackedScene).instantiate())
	await get_tree().create_timer(0.6).timeout
	await create_tween().tween_property(_dark, ^"modulate:a", 0.0, fade * 1.5).finished
	_dark.visible = false
	_busy = false
	if not card.is_empty():
		started.emit(card)
