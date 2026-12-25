class_name LabLight
extends Node3D
## The light of the lab, one of two. First the lab light: even, soft and always the
## same. As soon as somebody chooses another weather, hour or season, by menu or F1,
## the real sky of the game with rain and snow takes its place, until to_lab().
## What the weather is only Weather, Season and DayClock know.

signal changed(open: bool)

const GROUP: StringName = &"lab_light"
const LAB_SEASON: StringName = &"summer"
const LAB_WEATHER: StringName = &"clear"

@export var backdrop := Color(0.88, 0.90, 0.92)
@export var overhead := Color(0.70, 0.77, 0.84)
@export var ambient := Color(0.90, 0.94, 1.0)
@export var ambient_energy: float = 0.62
@export var lamp := Color(1.0, 0.975, 0.94)
## Our surfaces fill their shade only under a strong sun, see surface_light.gdshaderinc: with
## less than this the crowns of trees are black. The white shapes are painted darker for it.
@export var lamp_energy: float = 0.98
## Where the lamp shines from: degrees above the floor and to the right.
@export var lamp_from := Vector2(58.0, 34.0)
@export var exposure: float = 1.0
## The floor fades into the backdrop between these distances, metres.
@export var fades := Vector2(18.0, 130.0)
## Shadows further away than this are left out, metres.
@export var shadows_reach: float = 45.0
## Smooth edges: the plain shapes show every step, and the hall can afford it.
@export var smoothing: Viewport.MSAA = Viewport.MSAA_4X
@export var hour: float = 11.0
## Seconds in which the haze goes away in a lane where one sees further.
@export var clears_in: float = 1.2
@export_group("Under the real sky")
## Lamps that go with whoever is there when it gets dark: strength, reach, and
## where they hang from the figure.
@export var lamps_energy: float = 2.6
@export var lamps_reach: float = 24.0
@export var lamps_at: Array[Vector3] = [Vector3(-5.0, 7.0, 1.0), Vector3(5.0, 7.0, -12.0)]
## The sun stands so high when the lamps begin to glow, and so when they are full, degrees.
@export var lamps_from: float = 7.0
@export var lamps_full: float = -4.0

## True under the real sky.
var is_open: bool = false

var _season_before: StringName = Season.current
var _inside: Array[Node] = []
var _outside: Node3D
var _task: int = -1
var _lamps: Array[OmniLight3D] = []
## Season outside of a lane that brings its own, "" = in no such lane.
var _season_kept: StringName = &""
var _my_season: bool = false
var _calming: bool = false
var _hall: LabHall
## Haze of the lab light now, and what it goes to.
var _haze := Vector2.ZERO
var _haze_goal := Vector2.ZERO
var _air: Environment


func _ready() -> void:
	add_to_group(GROUP)
	# The menu stops the game, but one wants to see what one chooses.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_calm()
	Season.changed.connect(_on_season_changed)
	# Also the clear sky is a wish, though the lab light counts as clear, too.
	Weather.state_changed.connect(func(_id: StringName) -> void:
		if not _calming:
			to_sky())
	for at: Vector3 in lamps_at:
		var one := OmniLight3D.new()
		one.omni_range = lamps_reach
		one.light_color = lamp
		one.light_volumetric_fog_energy = 0.0
		# No white spot on the wet floor.
		one.light_specular = 0.0
		one.hide()
		add_child(one)
		_lamps.append(one)
	_draw_finely(true)
	_go_inside()


## Weather, hour and season as the lab light wants them.
func _calm() -> void:
	Weather.auto_change = false
	Weather.wind_override = -1.0
	Weather.burning.override = -1.0
	DayClock.set_hours(hour)
	if _season_kept != &"":
		_season_kept = LAB_SEASON
	else:
		_use_season(LAB_SEASON)
	_calming = true
	Weather.jump_to(LAB_WEATHER)
	_calming = false


func _go_inside() -> void:
	var environment := Environment.new()
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/lab_sky.gdshader")
	paint.set_shader_parameter(&"far", backdrop)
	paint.set_shader_parameter(&"above", overhead)
	environment.sky = Sky.new()
	environment.sky.sky_material = paint
	environment.sky.radiance_size = Sky.RADIANCE_SIZE_32
	environment.background_mode = Environment.BG_SKY
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = ambient
	environment.ambient_light_energy = ambient_energy
	environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	environment.tonemap_exposure = exposure
	environment.ssao_enabled = Quality.values.ssao
	environment.ssao_radius = 1.2
	environment.ssao_intensity = 1.6
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	environment.fog_light_color = backdrop
	environment.fog_sun_scatter = 0.0
	if _haze == Vector2.ZERO:
		_haze = fades
		_haze_goal = fades
	_air = environment
	environment.fog_depth_begin = _haze.x
	environment.fog_depth_end = _haze.y
	environment.fog_density = 1.0
	environment.fog_sky_affect = 0.0
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	_inside.append(world)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-lamp_from.x, lamp_from.y, 0.0)
	light.light_color = lamp
	light.light_energy = lamp_energy
	# No light_angular_distance: its soft edges dissolved the shadows of the figures.
	light.shadow_blur = 1.0
	light.shadow_enabled = true
	light.shadow_opacity = 0.95
	light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	light.directional_shadow_max_distance = shadows_reach
	light.shadow_bias = 0.03
	light.shadow_normal_bias = 1.0
	add_child(light)
	_inside.append(light)
	_tell_shaders(light.basis.z)
	LabParts.air(false, 0.0)


func _process(delta: float) -> void:
	_listen_to_hall()
	if not is_open:
		if _task < 0 and _is_chosen():
			to_sky()
		elif _task < 0:
			# The clock runs, but it is always the same hour.
			DayClock.hours = hour
		_clear_the_air(delta)
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		_open()
	if is_open:
		_light_lamps()


## Has somebody asked for anything but the lab light?
func _is_chosen() -> bool:
	return Weather.target_state != LAB_WEATHER or Weather.burning.override > 0.0 or absf(DayClock.hours - hour) > 0.05 \
			or (_season_kept if _season_kept != &"" else Season.current) != LAB_SEASON


## The real sky is there or on its way.
func is_wanted() -> bool:
	return is_open or _task >= 0


## The real sky is built on another core and comes a moment later.
func to_sky() -> void:
	if is_open or _task >= 0:
		return
	_outside = Node3D.new()
	_outside.add_child((load("res://scenes/sky.tscn") as PackedScene).instantiate())
	for part: String in ["res://scripts/weather/rain.gd", "res://scripts/weather/snowfall.gd", "res://scripts/audio/soundscape.gd"]:
		var one := Node3D.new()
		one.set_script(load(part))
		_outside.add_child(one)
	# No church stands here.
	_outside.get_child(-1).set("prayer_hours", [] as Array[int])
	_task = Ahead.add(Ahead.build.bind(_outside), false, "sky of the lab")


func _open() -> void:
	Ahead.wait_for(_task)
	_task = -1
	for one: Node in _inside:
		remove_child(one)
		one.queue_free()
	_inside.clear()
	add_child(_outside)
	is_open = true
	changed.emit(true)


func to_lab() -> void:
	if _task >= 0:
		_open()
	_calm()
	if not is_open:
		return
	is_open = false
	remove_child(_outside)
	_outside.queue_free()
	_outside = null
	for one: OmniLight3D in _lamps:
		one.hide()
	_go_inside()
	var who := get_tree().get_first_node_in_group(&"player") as Player
	if who != null:
		who.get_node(^"Survival").set(&"dampness", 0.0)
	for one: Node in get_parent().find_children("*", "Figure", true, false):
		(one as Figure).brush_off_snow()
	changed.emit(false)


## For the menu, which stops the game: at once, and to be seen behind it.
func use_weather(id: StringName) -> void:
	Weather.jump_to(id)
	to_sky()
	_refresh()


func use_season(id: StringName) -> void:
	Season.use(id)
	to_sky()
	_refresh()


func use_hour(now: float) -> void:
	DayClock.set_hours(now)
	to_sky()
	_refresh()


## Weather tells the shaders in its own step, which stands still behind a menu.
func _refresh() -> void:
	if get_tree().paused:
		Weather._process(0.0)


func _light_lamps() -> void:
	var gloom: float = 0.45 * smoothstep(0.3, 1.0, Weather.current.precipitation)
	var dark: float = maxf(smoothstep(lamps_from, lamps_full, DayClock.sun_height()), gloom)
	LabParts.air(true, dark)
	var who := get_tree().get_first_node_in_group(&"player") as Player
	for i: int in _lamps.size():
		_lamps[i].visible = dark > 0.01 and who != null
		_lamps[i].light_energy = lamps_energy * dark
		if who != null:
			_lamps[i].global_position = who.global_position + lamps_at[i]
	if who != null and Weather.temperature_at(0.0) < 8.0:
		# Nobody freezes while trying something: only a lane about the cold may do that.
		who.get_node(^"Survival").set(&"warmth", 1.0)


# --- Lanes in which one sees further, or with a season of their own ----------------------------------------

func _listen_to_hall() -> void:
	if _hall != null:
		return
	_hall = get_tree().get_first_node_in_group(&"lab") as LabHall
	if _hall != null:
		_hall.lane_changed.connect(_on_lane_changed)
		_on_lane_changed(_hall.current)


func _clear_the_air(delta: float) -> void:
	if _haze == _haze_goal:
		return
	_haze = _haze.move_toward(_haze_goal, maxf(_haze.distance_to(_haze_goal), 40.0) * 3.0 / clears_in * delta)
	_air.fog_depth_begin = _haze.x
	_air.fog_depth_end = _haze.y


func _on_lane_changed(id: StringName) -> void:
	var far: Vector2 = _hall.lane(id).haze if id != &"" else Vector2.ZERO
	_haze_goal = far if far != Vector2.ZERO else fades
	var own: StringName = _hall.lane(id).season if id != &"" else &""
	if own != &"":
		if _season_kept == &"":
			_season_kept = Season.current
		_use_season(own)
	elif _season_kept != &"":
		var before: StringName = _season_kept
		_season_kept = &""
		_use_season(before)


func _use_season(id: StringName) -> void:
	_my_season = true
	Season.use(id)
	_my_season = false


## Somebody else has chosen one while a lane brings its own: that is for later, too.
func _on_season_changed(id: StringName) -> void:
	if _season_kept != &"" and not _my_season:
		_season_kept = id


func _exit_tree() -> void:
	if _task >= 0:
		Ahead.wait_for(_task)
		_task = -1
		_outside.free()
	LabParts.air(false, 0.0)
	_draw_finely(false)
	Season.use(_season_before)


## The usual soft shadows are a pattern of dots, which shows on a white floor.
func _draw_finely(now: bool) -> void:
	get_tree().root.msaa_3d = smoothing if now else Viewport.MSAA_DISABLED
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH if now
			else ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/soft_shadow_filter_quality"))


func _tell_shaders(towards: Vector3) -> void:
	var open := Image.create_empty(4, 4, false, Image.FORMAT_RGBAF)
	# No mountain, no cloud: the edge of the shadow lies deep below.
	open.fill(Color(-1.0, 1.0, 0.0, 1.0))
	var air: Color = backdrop.srgb_to_linear()
	var soft: Color = ambient.srgb_to_linear() * ambient_energy
	LastingPicture.give(&"mountain_shadow", ImageTexture.create_from_image(open))
	for one: Array in [[&"mountain_shadow_reach", 1000.0], [&"mountain_shadow_wide_reach", 0.0],
			[&"sun_dir", towards], [&"sky_zenith", Vector3(air.r, air.g, air.b)], [&"sky_horizon", Vector3(air.r, air.g, air.b)],
			[&"sky_ambient", Vector3(soft.r, soft.g, soft.b)], [&"sky_pastel", 0.0], [&"sky_fire", Vector2.ZERO]]:
		RenderingServer.global_shader_parameter_set(one[0], one[1])
