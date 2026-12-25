class_name TitleStage
extends Node3D
## The picture behind the title: the real Ruetli before sunrise on a clear summer
## morning, the sky on fire, and far over the lake the two Mythen above Schwyz,
## where and how large they really stand. All of it is built on another processor
## core and comes in piece by piece (PlaceLoader), so that the menu stays alive;
## what nobody sees here is left out. The oath is a legend; the land is measured.

signal ready_to_show

const PLACE: StringName = &"ruetli_1291"
const YEAR: int = 1291
const SCENE: String = "res://scenes/ruetli_1291.tscn"
## Nobody needs these in the picture; the fire is an own one, without the log.
const LEFT_OUT: Array[String] = ["DebugPanel", "Footprints", "Snowfall", "Rain", "World/FireTalk", "World/SmallLife", "World/RowingBoat", "World/Things", "Player",
	"World/Forest", "World/Rocks"]

## Late in August the sun comes up on the right, outside the picture, and shines
## along the lake on the flanks of the Mythen. True solar time; while one waits
## the morning goes on from the first to the second.
@export var day: int = 236
@export var hours := Vector2(5.35, 5.60)
@export var hours_seconds: float = 240.0
@export var season: StringName = &"summer"
## The meadow has been mown some weeks ago, times the usual height.
@export var grass_height: float = 0.40
## Dew, 0-1.
@export var dew: float = 0.35
## Parts of each weather; together they make this morning. High fleecy clouds take the light best.
@export var weather: Dictionary = {&"fleecy_rows": 0.72, &"clear": 0.28}
## How far the sky burns, 0-1, see BurningSky.
@export var burning: float = 1.0
@export_group("Picture")
## x and z on the land.
@export var men_at := Vector2(60.2, 93.6)
## Where the camera looks, degrees from south to east; and how far up. The Grosser
## Mythen stands at 134, the Kleiner at 140, both about 7 to 8 degrees high.
@export var view_turn: float = 133.0
@export var view_up: float = 3.1
@export var field_of_view: float = 24.0
## The men stand here, as a share of the width, in every shape of window.
@export var men_across: float = 0.745
@export var eye_height: float = 1.35
## Distance to the men: at first, and what is left after the slow way in.
@export var away_from: float = 5.9
@export var away_to: float = 5.5
@export var way_seconds: float = 45.0
## From the men towards the camera and to the right, metres.
@export var fire_at := Vector2(0.35, -1.12)
## Behind the still picture a frame may spend this on bringing parts in, milliseconds.
@export var budget_ms: float = 6.0
@export_group("Sound")
## Someone rings on the other shore, now and then, seconds.
@export var bell_pause := Vector2(38.0, 80.0)
@export var bell_db: float = -20.0

var place: Node3D
var loader := PlaceLoader.new()
## What happens just now, for tools.
var doing: String = ""
var camera := Camera3D.new()
var oath := Oath.new()
var light := TitleLight.new()
var air := TitleAir.new()
var fire := HearthFire.new()
var birds := TitleBirds.new()
var _next_bell: float = 12.0
var _shape: TerrainShape
var _seconds: float = 0.0
var _ready_now: bool = false


func _ready() -> void:
	# Both only on this core: the window, and the mixer with its voices.
	var toward: Vector3 = -to_men()
	oath.rotation.y = atan2(toward.x, toward.z) + PI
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
	made.get_node("World/Grass").blade_height *= grass_height
	oath.position = TerrainShape.shared().on_ground(men_at)
	Ahead.build(oath)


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
	doing = "people"
	await _add_people()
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
	Weather.burning.override = burning
	for id: StringName in Weather.weights:
		Weather.weights[id] = weather.get(id, 0.0)


## The next place starts with a usual day.
func _exit_tree() -> void:
	LandLoader.finish()
	for part: Node in [oath, light, air, fire, birds, camera]:
		if part.get_parent() == null:
			part.queue_free()
	DayClock.running = true
	Weather.auto_change = true
	Weather.burning.override = -1.0
	Weather.jump_to(&"clear")


func _set_camera() -> void:
	camera.fov = field_of_view
	# Stalks right before the lens would cross the men.
	camera.near = 3.4
	camera.far = _shape.view_distance()
	var lens := CameraAttributesPractical.new()
	lens.dof_blur_far_enabled = true
	lens.dof_blur_far_distance = 9.0
	lens.dof_blur_far_transition = 400.0
	lens.dof_blur_near_enabled = false
	lens.dof_blur_near_distance = 2.4
	lens.dof_blur_near_transition = 1.4
	lens.dof_blur_amount = 0.03
	camera.attributes = lens
	add_child(camera)
	camera.make_current()
	_turn_camera()
	# Grass bends away from whoever stood there last.
	RenderingServer.global_shader_parameter_set(&"player_position", camera.global_position)


func _add_people() -> void:
	light.stage = self
	add_child(light)
	await get_tree().process_frame
	add_child(oath)
	await get_tree().process_frame
	var toward: Vector3 = -to_men()
	# Burnt low after a night.
	fire.light_range = 5.0
	fire.light_energy = 1.1
	fire.flame_size = Vector2(0.50, 0.70)
	var at: Vector3 = toward * fire_at.x + to_men().cross(Vector3.UP) * fire_at.y
	fire.position = _shape.on_ground(men_at + Vector2(at.x, at.z), 0.04)
	add_child(fire)
	for lamp: Node in fire.find_children("*", "OmniLight3D", true, false):
		(lamp as OmniLight3D).light_color = Color(1.0, 0.56, 0.22)
	for flame: Node in fire.get_children():
		if flame is MeshInstance3D and (flame as MeshInstance3D).material_override is ShaderMaterial:
			var paint := (flame as MeshInstance3D).material_override as ShaderMaterial
			paint.set_shader_parameter(&"pixels", 170.0)
			paint.set_shader_parameter(&"brightness", 0.62)
	air.position = fire.position + Vector3.UP * 0.25
	air.away_from = oath.global_position
	add_child(air)
	birds.setup(camera, ahead())
	add_child(birds)


func is_ready_now() -> bool:
	return _ready_now


func _process(delta: float) -> void:
	_seconds += delta
	if _shape == null or not camera.is_inside_tree():
		return
	_turn_camera()
	DayClock.set_hours(lerpf(hours.x, hours.y, smoothstep(0.0, hours_seconds, _seconds)))
	_next_bell -= delta
	if _next_bell <= 0.0:
		_next_bell = randf_range(bell_pause.x, bell_pause.y)
		_ring()


## The level way the camera looks.
func ahead() -> Vector3:
	return Vector3(sin(deg_to_rad(view_turn)), 0, cos(deg_to_rad(view_turn)))


## From the camera to the men, level: they stand right of the middle.
func to_men() -> Vector3:
	return ahead().rotated(Vector3.UP, -_aside(men_across))


## Angle between the middle of the picture and a share of its width.
func _aside(share: float) -> float:
	var view: Vector2 = get_viewport().get_visible_rect().size
	return atan((share - 0.5) * 2.0 * view.x / view.y * tan(deg_to_rad(field_of_view * 0.5)))


## Goes in very slowly; one feels it more than one sees it.
func _turn_camera() -> void:
	var away: float = lerpf(away_to, away_from, exp(-_seconds / way_seconds))
	var drift := Vector3(sin(_seconds * 0.11) * 0.03, sin(_seconds * 0.17) * 0.015, cos(_seconds * 0.09) * 0.03)
	camera.fov = field_of_view
	var at: Vector3 = _shape.on_ground(men_at, eye_height) - to_men() * away
	at.y = maxf(at.y, _shape.height_at(at.x, at.z) + 0.35)
	camera.look_at_from_position(at + drift, at + drift + ahead() + Vector3.UP * tan(deg_to_rad(view_up)))


## Three strokes from Brunnen, or wherever one likes to hear them.
func _ring() -> void:
	for i: int in 3:
		var bell: AudioStreamPlayer = Sounds.player(self, &"chapel_bell_1", Sounds.OUTSIDE)
		bell.volume_db = bell_db
		bell.finished.connect(bell.queue_free)
		bell.play()
		await get_tree().create_timer(2.4).timeout
		if not is_inside_tree():
			return
