extends Node3D
## Open tools/iron_look.tscn and press F6: axe, pickaxe, smith's hammer and halberd beside each other,
## from the side and at a slant. Pictures: output_folder/iron_<view>.png

@export var output_folder: String = "res://.godot/iron"
## Middle of each head along its shaft; they stand so that the heads are level.
const HEADS: Array[float] = [0.64, 0.60, 0.27, 1.22]
const APART: float = 0.62


func _ready() -> void:
	get_window().size = Vector2i(1500, 560)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_folder))
	var sky := WorldEnvironment.new()
	sky.environment = Environment.new()
	sky.environment.background_mode = Environment.BG_COLOR
	sky.environment.background_color = Color(0.80, 0.84, 0.88)
	sky.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.environment.ambient_light_color = Color(0.8, 0.85, 0.95)
	sky.environment.ambient_light_energy = 0.7
	add_child(sky)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.9, 0.0)
	add_child(sun)
	var tools: Array[Node3D] = [CraftTools.axe(), CraftTools.pick(), Tools.hammer(), GearModels.halberd()]
	for i: int in tools.size():
		add_child(tools[i])
		tools[i].position = Vector3(0, -HEADS[i], (1.5 - i) * APART)
	var eye := Camera3D.new()
	eye.fov = 24.0
	add_child(eye)
	for view: Array in [["side", Vector3(2.4, 0.0, 0.0)], ["slant", Vector3(1.9, 0.9, -1.5)]]:
		eye.look_at_from_position(view[1], Vector3.ZERO)
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/iron_%s.png" % [output_folder, view[0]])
	get_tree().quit()
