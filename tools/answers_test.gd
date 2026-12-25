extends Node
## Open tools/answers_test.tscn and press F6, works headless. The answers in a talk
## stand beside the two figures from every side, never over them, and inside the
## picture. Pictures in a window: .godot/ui_pics/answers_*.png.

const WORDS: Array[String] = ["Nod in admiration", "Show your empty hands", "Laugh"]
const SIDES: Array[float] = [0.0, 70.0, 120.0, 200.0, 290.0]

@export var sizes: Array[Vector2i] = [Vector2i(1920, 1080), Vector2i(1280, 720)]

var _failures: int = 0


func _ready() -> void:
	var tree: SceneTree = get_tree()
	get_parent().remove_child.call_deferred(self)
	await tree.process_frame
	_run.call_deferred(tree)


func _run(tree: SceneTree) -> void:
	tree.root.add_child(self)
	tree.change_scene_to_file(Journey.SCENES[&"dev"])
	await tree.create_timer(2.0).timeout
	var player := tree.get_first_node_in_group(&"player") as Player
	var talking: Talking = player.find_children("*", "Talking", true, false)[0]
	talking.set_process(false)
	var yard := tree.current_scene.find_children("*", "FightYard", true, false)[0] as FightYard
	var other: Figure = yard.find_children("*", "Figure", true, false)[0]
	var talker: Talker = null
	for one: Node in tree.get_nodes_in_group(Talker.GROUP):
		if (one as Talker).figure == other:
			talker = one
	if talker == null:
		talker = Talker.give(other, &"master")
	await tree.process_frame
	talker.partner = player
	player.put_at(other.global_position + Vector3(0, 0.05, 1.7), 0.0)
	for size: Vector2i in sizes:
		get_window().size = size
		for side: float in SIDES:
			(player.get_node(^"CameraRig") as Node3D).set(&"yaw", deg_to_rad(side))
			player.get_node(^"CameraRig").call(&"snap")
			await tree.create_timer(0.7).timeout
			talking.who = talker
			var list := AnswerRow.new(WORDS)
			talking.add_child(list)
			for i: int in 3:
				await tree.process_frame
			var panel: PanelContainer = list.get("_panel")
			var written := panel.get_global_rect().grow(-34.0)
			var covers: Array[String] = []
			for figure: Node3D in [player, other]:
				if written.intersects(_seen(figure)):
					covers.append(String(figure.name))
			var view := Rect2(Vector2.ZERO, panel.get_viewport_rect().size)
			_check("%d x %d, seen from %d degrees" % [size.x, size.y, int(side)], covers.is_empty() and view.encloses(written), "%s covers %s" % [written, covers])
			await _picture("%d_%d" % [size.x, int(side)])
			list.queue_free()
			talking.who = null
	print("answers test: %d failure(s)" % _failures)
	tree.quit(_failures)


## Where the figure stands in the picture: narrow, without arms and feather.
func _seen(figure: Node3D) -> Rect2:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var foot: Vector2 = camera.unproject_position(figure.global_position)
	var head: Vector2 = camera.unproject_position(figure.global_position + Vector3.UP * 1.75)
	var aside: float = camera.unproject_position(figure.global_position + camera.global_basis.x * 0.25).distance_to(foot)
	return Rect2(head.x - aside, head.y, aside * 2.0, foot.y - head.y)


func _picture(title: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_tree().root.get_texture().get_image().save_png("res://.godot/ui_pics/answers_%s.png" % title)


func _check(what: String, good: bool, details: String) -> void:
	if not good:
		_failures += 1
	print("%s  %s   %s" % ["ok  " if good else "FAIL", what, details])
