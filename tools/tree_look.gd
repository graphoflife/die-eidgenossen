extends Node3D
## Open tools/tree_look.tscn and press F6. Puts trees of every kind side by side
## on plain ground, near ones in front and the simple ones for afar behind and above them,
## and saves the picture. A person of 1.75 m stands on the left.

@export var kinds: Array[String] = ["forest_spruce", "fir", "alder", "birch", "ash", "beech"]
@export var season: StringName = &"summer"
## The look of the plants there, see plant_style.gd.
@export var place: StringName = &"valley"
@export var apart: float = 12.0
@export var output: String = "user://tree_look.png"


func _ready() -> void:
	get_window().size = Vector2i(1920, 1080)
	Season.use(season)
	TerrainShape.place = place
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(300, 300)
	ground.mesh = plane
	var turf := StandardMaterial3D.new()
	turf.albedo_color = Color(0.30, 0.36, 0.20)
	ground.material_override = turf
	add_child(ground)
	var person := MeshInstance3D.new()
	var body := CapsuleMesh.new()
	body.height = 1.75
	body.radius = 0.22
	person.mesh = body
	person.position = Vector3(-kinds.size() * 0.5 * apart, 0.87, 3)
	add_child(person)
	for i: int in kinds.size():
		var at := Vector3((i - (kinds.size() - 1) * 0.5) * apart, 0, 0)
		var far: String = TreeKinds.KINDS[kinds[i]][0]
		_put(TreeKinds.near(kinds[i]), kinds[i], Transform3D(Basis.IDENTITY, at))
		_put(TreeKinds.far(far), kinds[i], Transform3D(Basis.IDENTITY, Vector3(at.x * 1.45 + apart * 0.72, 7.0, -26)), true)
		print("LOOK %-14s near %5d triangles, far %4d" % [kinds[i], _triangles(TreeKinds.near(kinds[i])), _triangles(TreeKinds.far(far))])
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 38, 0)
	sun.light_energy = 2.2
	add_child(sun)
	var sky := WorldEnvironment.new()
	sky.environment = Environment.new()
	sky.environment.background_mode = Environment.BG_COLOR
	sky.environment.background_color = Color(0.62, 0.74, 0.88)
	sky.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.environment.ambient_light_color = Color(0.62, 0.72, 0.90)
	sky.environment.ambient_light_energy = 0.8
	sky.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	add_child(sky)
	var camera := Camera3D.new()
	camera.fov = 38.0
	add_child(camera)
	var back: float = kinds.size() * apart * 0.88
	camera.look_at_from_position(Vector3(0, 5.0, back), Vector3(0, 9.0, 0))
	await get_tree().create_timer(1.5).timeout
	await RenderingServer.frame_post_draw
	print(output, " ", error_string(get_viewport().get_texture().get_image().save_png(output)))
	TreeKinds.forget()
	get_tree().quit()


func _put(mesh: ArrayMesh, kind: String, place: Transform3D, simple: bool = false) -> void:
	var material: ShaderMaterial = TreeKinds.lasting_material()
	if simple:
		material = material.duplicate()
		TreeKinds.show_always(material, TreeKinds.Shape.SIMPLE)
	var places: Array[Transform3D] = [place]
	var customs: Array[Color] = [Color(1.0, 1.0, 0.5, TreeKinds.KINDS[kind][1])]
	add_child(Planting.make(mesh, places, customs, place.origin, material))


func _triangles(mesh: ArrayMesh) -> int:
	return int(mesh.surface_get_array_index_len(0) / 3.0)
