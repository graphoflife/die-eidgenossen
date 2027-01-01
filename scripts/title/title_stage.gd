class_name TitleStage
extends Node3D
## The picture behind the title: a clear spring morning at Gruebi above Sisikon,
## high over the Lake of Uri, with the white mountains behind it, where and how
## large they really stand. All of it is built on another processor core and comes
## in piece by piece (PlaceLoader), so that the menu stays alive; what nobody sees
## here is left out.

signal ready_to_show

const PLACE: StringName = &"gruebi_2025"
const YEAR: int = 2025
const SCENE: String = "res://scenes/gruebi_2025.tscn"
## Nothing made by people is in the picture, wish of the user.
const LEFT_OUT: Array[String] = ["DebugPanel", "Footprints", "Snowfall", "Rain", "Player", "World/Things", "World/FarTowns"]

## True solar time; while one waits the morning goes on from the first to the second.
@export var day: int = 128
@export var hours := Vector2(7.6, 8.3)
@export var hours_seconds: float = 300.0
@export var season: StringName = &"spring"
## Dew, 0-1.
@export var dew: float = 0.25
## Parts of each weather; together they make this morning.
@export var weather: Dictionary = {&"clear": 1.0}
@export_group("Picture")
## Where the camera stands, x and z on the land, and how high over the ground.
@export var stands_at := Vector2(30.0, 30.0)
@export var eye_height: float = 3.0
## Where it looks, degrees from north to the east; and how far up.
@export var view_turn: float = 200.0
@export var view_up: float = -4.0
@export var field_of_view: float = 50.0
## It goes forward so far, very slowly.
@export var goes_on: float = 1.2
@export var way_seconds: float = 60.0
## Times the colours and the brightness of the game: a cheerful picture.
@export var saturation: float = 1.05
@export var brighter: float = 1.0
## Behind the still picture a frame may spend this on bringing parts in, milliseconds.
@export var budget_ms: float = 6.0

var place: Node3D
var loader := PlaceLoader.new()
## What happens just now, for tools.
var doing: String = ""
var camera := Camera3D.new()
var birds := TitleBirds.new()
var _environment: Environment
var _shape: TerrainShape
var _seconds: float = 0.0
var _ready_now: bool = false


func _ready() -> void:
	# After the sky controller.
	process_priority = 100
	# Only on this core: the mixer with its voices.
	Sounds.make_buses()
	loader.home = self
	loader.keeps_land = true
	loader.prepare = _prepare
	loader.budget_ms = budget_ms
	add_child(loader)
	loader.fetch(SCENE)
	LandLoader.begin(PLACE, YEAR)
	_set_the_morning()
	var began: int = Time.get_ticks_msec()
	while not LandLoader.is_done():
		await get_tree().process_frame
	loader.took[&"first_land"] = Time.get_ticks_msec() - began
	await loader.build(PLACE)
	place = loader.place
	if place == null:
		return
	_shape = TerrainShape.shared()
	_set_camera()
	await loader.put_up(func(_part: Node) -> void: pass)
	await _come_in()


## On the other core, before the parts of the place are built.
func _prepare(made: Node3D) -> void:
	for path: String in LEFT_OUT:
		made.get_node(path).free()


## Behind the still picture one part after the other is drawn for the first time:
## then their shaders do not all come at once.
func _come_in() -> void:
	var parts: Array[Node3D] = []
	for parent: Node in [place, place.get_node("World")]:
		for part: Node in parent.get_children():
			if part is Node3D and part.name != &"World" and (part as Node3D).visible:
				parts.append(part)
				(part as Node3D).visible = false
	doing = "sky"
	loader.show_up()
	await get_tree().process_frame
	await loader.wake()
	_environment = (place.get_node("Sky/WorldEnvironment") as WorldEnvironment).environment
	birds.setup(camera, ahead())
	add_child(birds)
	for part: Node3D in parts:
		doing = "first look at " + part.name
		part.visible = true
		await get_tree().process_frame
	# Shaders and shadows of the first pictures.
	doing = "first pictures"
	for i: int in 12:
		await get_tree().process_frame
	_ready_now = true
	ready_to_show.emit()


func _set_the_morning() -> void:
	DayClock.running = false
	DayClock.set_hours(hours.x)
	Season.use(season)
	Season.day = day
	Weather.jump_to(&"clear")
	Weather.auto_change = false
	Weather.target_state = &""
	for id: StringName in Weather.weights:
		Weather.weights[id] = weather.get(id, 0.0)


## The next place starts with a usual day.
func _exit_tree() -> void:
	LandLoader.finish()
	for part: Node in [birds, camera]:
		if part.get_parent() == null:
			part.queue_free()
	DayClock.running = true
	Weather.auto_change = true
	Weather.jump_to(&"clear")


func _set_camera() -> void:
	camera.far = _shape.view_distance()
	add_child(camera)
	camera.make_current()
	_turn_camera()
	# Grass bends away from whoever stood there last.
	RenderingServer.global_shader_parameter_set(&"player_position", camera.global_position)


func is_ready_now() -> bool:
	return _ready_now


func _process(delta: float) -> void:
	_seconds += delta
	if _shape == null or not camera.is_inside_tree():
		return
	_turn_camera()
	DayClock.set_hours(lerpf(hours.x, hours.y, smoothstep(0.0, hours_seconds, _seconds)))
	RenderingServer.global_shader_parameter_set(&"wetness", dew)
	if _environment != null:
		_environment.adjustment_saturation *= saturation
		_environment.tonemap_exposure *= brighter


## The level way the camera looks.
func ahead() -> Vector3:
	return Vector3(sin(deg_to_rad(view_turn)), 0, -cos(deg_to_rad(view_turn)))


## Goes on very slowly; one feels it more than one sees it.
func _turn_camera() -> void:
	var drift := Vector3(sin(_seconds * 0.11) * 0.05, sin(_seconds * 0.17) * 0.02, cos(_seconds * 0.09) * 0.05)
	camera.fov = field_of_view
	var way: Vector3 = ahead() * goes_on * (1.0 - exp(-_seconds / way_seconds))
	var at: Vector3 = _shape.on_ground(stands_at, eye_height) + way + drift
	at.y = maxf(at.y, _shape.height_at(at.x, at.z) + 1.2)
	camera.look_at_from_position(at, at + ahead() + Vector3.UP * tan(deg_to_rad(view_up)))
