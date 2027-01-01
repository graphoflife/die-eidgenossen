extends Node3D
## Open tools/plant_look.tscn and press F6. Puts flowers side by side on plain
## ground, for judging their looks from close by, and saves the picture.

## Rows of flowers from the front to the back: species or shape as in flowers.gd.
@export var rows: Array[String] = ["edelweiss gentian_spring gentian_clusius soldanella moss_campion mountain_avens crocus",
	"alpine_aster auricula alpine_poppy alpine_toadflax fairy_bellflower vanilla_orchid silver_thistle",
	"pasque_flower arnica marsh_orchid cotton_grass globeflower marsh_marigold gentian_yellow"]
@export var apart: float = 0.19
@export var output: String = "user://plant_look.png"

const FLOWERS: GDScript = preload("res://scripts/world/flowers.gd")


func _ready() -> void:
	get_window().size = Vector2i(1920, 1080)
	var material: ShaderMaterial = TreeKinds.lasting_material().duplicate()
	material.set_shader_parameter(&"tree_height", 3.0)
	material.set_shader_parameter(&"draws_back", 0.0)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(12, 12)
	ground.mesh = plane
	var turf := StandardMaterial3D.new()
	turf.albedo_color = Color(0.36, 0.40, 0.25)
	ground.material_override = turf
	add_child(ground)
	for row: int in rows.size():
		var names: PackedStringArray = rows[row].split(" ")
		for i: int in names.size():
			_put(StringName(names[i]), Vector3((i - (names.size() - 1) * 0.5) * apart * (1.0 + row * 0.38), 0, -row * 0.36), material)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, 32, 0)
	sun.light_energy = 2.2
	add_child(sun)
	var sky := WorldEnvironment.new()
	sky.environment = Environment.new()
	sky.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.environment.ambient_light_color = Color(0.62, 0.72, 0.90)
	sky.environment.ambient_light_energy = 0.8
	sky.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	add_child(sky)
	var camera := Camera3D.new()
	camera.fov = 58.0
	add_child(camera)
	camera.look_at_from_position(Vector3(0, 0.52, 0.72), Vector3(0, 0.05, -0.30))
	await get_tree().create_timer(1.5).timeout
	await RenderingServer.frame_post_draw
	print(output, " ", error_string(get_viewport().get_texture().get_image().save_png(output)))
	TreeKinds.forget()
	get_tree().quit()


func _put(id: StringName, at: Vector3, material: Material) -> void:
	for kind: Dictionary in FLOWERS.KINDS:
		if kind.species == id:
			var mesh: ArrayMesh = HighFlowers.make(kind.shape) if kind.has("shape") else FlowerMeshes.build(kind, 7)
			var places: Array[Transform3D] = [Transform3D(Basis.IDENTITY, at)]
			var customs: Array[Color] = [Color(1, 1, 0.5, 0)]
			add_child(Planting.make(mesh, places, customs, at, material))
			return
