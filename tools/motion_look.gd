extends Node
## Open tools/motion_look.tscn with --fixed-fps 60. Runs along a line of a place, once
## for each quality level, and saves neighbouring frames of one part of the picture in
## .godot/land_pics/motion/. Count what flickers with tools/flicker_count.py.

@export var scene: String = "res://scenes/valley.tscn"
@export var levels: Array[String] = ["high", "very_high"]
## Tried instead of the usual sharpening on "high" too: 0 = very sharp, 2 = soft.
@export var sharpenings: Array[float] = []
## The run: from and to in metres (x, height above the ground, z), speed, and where it looks.
@export var from := Vector3(30, 1.7, 78)
@export var to := Vector3(8, 1.7, 44)
@export var look_at_spot := Vector3(-20, 3.0, 5)
@export var speed: float = 6.0
@export var hour: float = 9.5
@export var frames: int = 24
## The part of the picture that is kept, pixels at 1920 x 1080.
@export var part := Rect2i(480, 200, 960, 800)
@export var folder: String = "res://.godot/land_pics/motion"


func _ready() -> void:
	get_window().size = Vector2i(1920, 1080)
	get_parent().remove_child.call_deferred(self)
	await get_tree().process_frame
	_go.call_deferred(Engine.get_main_loop() as SceneTree)


func _go(tree: SceneTree) -> void:
	tree.root.add_child(self)
	tree.change_scene_to_file(scene)
	await tree.scene_changed
	await tree.process_frame
	for layer: Node in tree.root.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false
	DayClock.set_hours(hour)
	DayClock.running = false
	Weather.auto_change = false
	Weather.jump_to(&"clear")
	(tree.get_first_node_in_group(&"player") as Node3D).visible = false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var eye := Camera3D.new()
	eye.far = 3000.0
	eye.fov = 62.0
	add_child(eye)
	eye.make_current()
	await GpuTurn.take(self)
	var runs: Array[Array] = []
	for level: String in levels:
		runs.append([level, -1.0])
	for sharpening: float in sharpenings:
		runs.append(["high", sharpening])
	for one: Array in runs:
		var level: String = one[0]
		Quality.use(StringName(level))
		if one[1] >= 0.0:
			tree.root.fsr_sharpness = one[1]
			level += "_%.1f" % one[1]
		eye.position = _spot(from)
		eye.look_at(_spot(look_at_spot))
		await tree.create_timer(4.0).timeout
		var pictures: Array[Image] = []
		for i: int in frames:
			eye.position = _spot(from.move_toward(to, i / 60.0 * speed))
			eye.look_at(_spot(look_at_spot))
			await RenderingServer.frame_post_draw
			pictures.append(get_viewport().get_texture().get_image().get_region(part))
		for i: int in pictures.size():
			pictures[i].save_png("%s/%s_%02d.png" % [folder, level, i])
	print("motion pictures: ready")
	GpuTurn.give_back()
	tree.quit()


func _spot(at: Vector3) -> Vector3:
	return Vector3(at.x, TerrainShape.shared().height_at(at.x, at.z) + at.y, at.z)
