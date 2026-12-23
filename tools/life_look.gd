extends Node3D
## Open tools/life_look.tscn and press F6. A small meadow in the sun where
## animals stand for their portrait: builds each model afresh from
## scripts/life/models and saves one sheet of pictures. Edit the values below.

## One picture each: "model|distance m|side deg|height deg|pose". side: 0 = from
## the front, 90 = its right side. pose, separated by commas: walk=share, run=share,
## nod, turn, lean, sink, fold, limb, lie, graze, far (the simple mesh), look=metres
## above the ground, ahead=metres in front of its middle, fov.
@export var portraits: PackedStringArray = ["cow_red|4|60|8|", "cow_red|1.6|30|5|look=1.0,ahead=0.8"]
@export var save_to: String = "res://docs/screenshots/life_look.png"
@export var cell := Vector2i(800, 600)
@export var columns: int = 2
@export var sun_height: float = 38.0
@export var sun_from: float = 130.0

const GROUND := Color(0.13, 0.20, 0.055)

var _camera := Camera3D.new()
var _makers: Dictionary = AnimalCatalogue.makers()
var _models: Dictionary = {}


func _ready() -> void:
	get_window().size = cell
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Weather.auto_change = false
	Weather.jump_to(&"clear")
	get_viewport().msaa_3d = Viewport.MSAA_4X
	_build_meadow()
	add_child(_camera)
	_camera.make_current()
	@warning_ignore("integer_division")
	var sheet := Image.create(cell.x * columns, cell.y * ((portraits.size() + columns - 1) / columns), false, Image.FORMAT_RGB8)
	for i: int in portraits.size():
		var stand: Node3D = _pose(portraits[i])
		for k: int in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var picture: Image = get_viewport().get_texture().get_image()
		picture.convert(Image.FORMAT_RGB8)
		if picture.get_size() != cell:
			picture.resize(cell.x, cell.y)
		@warning_ignore("integer_division")
		sheet.blit_rect(picture, Rect2i(Vector2i.ZERO, cell), Vector2i(i % columns, i / columns) * cell)
		stand.free()
	print("%s %s" % [save_to, error_string(sheet.save_png(save_to))])
	get_tree().quit()


func _build_meadow() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-sun_height, sun_from, 0)
	sun.light_color = Color(1.0, 0.94, 0.84)
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 30.0
	add_child(sun)
	var world := WorldEnvironment.new()
	var air := Environment.new()
	var sky := Sky.new()
	var colors := ProceduralSkyMaterial.new()
	colors.sky_top_color = Color(0.22, 0.42, 0.72)
	colors.sky_horizon_color = Color(0.62, 0.74, 0.84)
	colors.ground_horizon_color = Color(0.45, 0.52, 0.40)
	colors.ground_bottom_color = Color(0.22, 0.27, 0.13)
	sky.sky_material = colors
	air.sky = sky
	air.background_mode = Environment.BG_SKY
	air.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	air.tonemap_mode = Environment.TONE_MAPPER_AGX
	air.tonemap_exposure = 2.3
	air.ssao_enabled = true
	world.environment = air
	add_child(world)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(300, 300)
	ground.mesh = plane
	var earth := StandardMaterial3D.new()
	earth.albedo_color = GROUND
	earth.roughness = 1.0
	ground.material_override = earth
	add_child(ground)


func _pose(line: String) -> Node3D:
	var parts: PackedStringArray = line.split("|")
	var id := StringName(parts[0])
	if not _models.has(id):
		_models[id] = _makers[id].call()
	var model: AnimalModel = _models[id]
	var wish: Dictionary = {}
	for word: String in (parts[4] if parts.size() > 4 else "").split(",", false):
		var pair: PackedStringArray = word.split("=")
		wish[pair[0]] = float(pair[1]) if pair.size() > 1 else 1.0
	var animal := Animal.new()
	animal.fold = wish.get("fold", 1.0) + wish.get("chew", 0.0)
	animal.limb = wish.get("limb", 0.0)
	animal.nod = wish.get("nod", 0.0)
	animal.turn = wish.get("turn", 0.0)
	animal.lean = wish.get("lean", 0.0)
	animal.sink = wish.get("sink", 0.0)
	var reach: Vector3 = model.rig.get(&"reach_down", Vector3.ZERO)
	if wish.has("graze"):
		animal.nod = reach.x
		animal.lean = reach.y
		animal.sink = reach.z
	if wish.has("lie"):
		animal.sink = (model.rig[&"belly"] as float) * 0.98 * wish.lie
	if wish.has("walk") or wish.has("run"):
		animal.going = 1.0 if wish.has("walk") else 2.0
		animal.phase = wish.get("walk", wish.get("run", 0.0))
	var material := ShaderMaterial.new()
	material.shader = LifeKind.SHADER
	material.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	for key: StringName in model.rig:
		if not key in AnimalModel.NOT_FOR_THE_SHADER:
			material.set_shader_parameter(key, model.rig[key])
	var crowd := MultiMeshInstance3D.new()
	crowd.multimesh = LifeCrowd._make(model.far if wish.has("far") else model.near, 1)
	crowd.multimesh.visible_instance_count = 1
	var up: float = wish.get("up", 0.0)
	crowd.multimesh.set_instance_transform(0, Transform3D(Basis.from_euler(Vector3(wish.get("pitch", 0.0), 0, wish.get("roll", 0.0))), Vector3.UP * up))
	crowd.multimesh.set_instance_custom_data(0, animal.pose())
	crowd.multimesh.set_instance_color(0, animal.second_pose())
	crowd.material_override = material
	crowd.custom_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 8, 8))
	add_child(crowd)
	var high: float = model.near.get_aabb().size.y
	var middle := Vector3(0, up + wish.get("look", high * 0.5), -wish.get("ahead", 0.0))
	var side: float = deg_to_rad(float(parts[2]))
	var above: float = deg_to_rad(float(parts[3]))
	var out := Vector3(sin(side) * cos(above), sin(above), -cos(side) * cos(above))
	_camera.fov = wish.get("fov", 40.0)
	_camera.near = 0.02
	_camera.look_at_from_position(middle + out * float(parts[1]), middle)
	return crowd
