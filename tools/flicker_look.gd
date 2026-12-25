extends Node
## Open tools/flicker_look.tscn with --fixed-fps 60. Does anything flicker while
## the view turns slowly or walks on? Saves neighbouring frames of one place in
## the picture; compare them with tools/flicker_count.py.

@export var card: StringName = &"maeris_bench"
@export var mood: int = 2
## The eye, metres from the place's middle and over the ground, and where it looks.
@export var eye := Vector3(139, 2.2, -92)
@export var turn_degrees: float = 268.0
@export var pitch_degrees: float = -9.0
@export var turn_per_second: float = 6.0
@export var walk_speed: float = 1.4
@export var frames: int = 14
## The part of the picture that is kept, pixels at 1920 x 1080.
@export var part := Rect2i(300, 420, 960, 260)
@export var folder: String = "res://.godot/land_pics/flicker"


func _ready() -> void:
	get_window().size = Vector2i(1920, 1080)
	get_parent().remove_child.call_deferred(self)
	await get_tree().process_frame
	_play.call_deferred(Engine.get_main_loop() as SceneTree)


func _play(tree: SceneTree) -> void:
	tree.root.add_child(self)
	Quality.use(&"high")
	Journey.play(Cards.find(card))
	await Journey.started
	await GpuTurn.take(self)
	var scene: Landscape = Landscape.running()
	await scene.use_mood(mood)
	Weather.auto_change = false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var camera := Camera3D.new()
	camera.fov = 60.0
	camera.far = 90000.0
	tree.current_scene.add_child(camera)
	camera.make_current()
	var ground: float = TerrainShape.shared().height_at(eye.x, eye.z)
	for kind: String in ["still", "turn", "walk"]:
		var pictures: Array[Image] = []
		for i: int in frames + 20:
			var step: float = maxf(i - 20, -20) / 60.0
			camera.rotation_degrees = Vector3(pitch_degrees, -turn_degrees - (step * turn_per_second if kind == "turn" else 0.0), 0)
			camera.position = Vector3(eye.x, ground + eye.y, eye.z) + (camera.basis.x * step * walk_speed if kind == "walk" else Vector3.ZERO)
			await RenderingServer.frame_post_draw
			if i >= 20:
				pictures.append(get_viewport().get_texture().get_image().get_region(part))
		for i: int in pictures.size():
			pictures[i].save_png("%s/%s_%02d.png" % [folder, kind, i])
	print("flicker pictures: ready")
	GpuTurn.give_back()
	tree.quit()
