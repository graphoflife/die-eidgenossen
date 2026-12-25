extends Node
## Open tools/lake_test.tscn and press F6, works headless. The open water of the
## lab: the numbers of the ground fit the bodies, one falls in from the quay,
## swims, walks out on the shore, and nothing falls out of the world.

const PICTURES: String = "res://.godot/lab/"

var _failures: int = 0
var _errors := ErrorCount.new()


func _ready() -> void:
	OS.add_logger(_errors)
	Options.for_tools = true
	HowTo.at_boards = false
	LabHall.trying = ["res://tools/lake_lane.gd"]
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	get_tree().change_scene_to_file(Journey.SCENES[&"lab"])
	while get_tree().get_first_node_in_group(&"lab") == null:
		await get_tree().process_frame
	await _wait(0.5)
	var hall: LabHall = get_tree().get_first_node_in_group(&"lab")
	var player := get_tree().get_first_node_in_group(&"player") as Player
	hall.go_to(&"lake")
	await _wait(0.8)
	var at: Vector3 = hall.lane(&"lake").global_position
	_check(hall.current == &"lake" and absf(player.global_position.y) < 0.1, "one arrives on the floor before it", "%.2f" % player.global_position.y)
	_picture("lake_quay")
	await _wait(0.3)

	var land: TerrainShape = TerrainShape.shared()
	var worst: float = 0.0
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	for ix: int in range(-46, 47, 3):
		for iz: int in range(-250, -5, 4):
			var from := Vector3(at.x + ix, 5.0, iz + 0.5)
			var ray := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 12.0, 0xFFFFFFFF, [player.get_rid()])
			var hit: Dictionary = space.intersect_ray(ray)
			worst = maxf(worst, 99.0 if hit.is_empty() else absf(hit.position.y - land.height_at(from.x, from.z)))
	_check(worst < 0.12, "the ground one asks for is the ground one stands on", "%.2f m apart" % worst)
	_check(is_equal_approx(land.water_level_at(at.x, -100.0), LabLake.LEVEL) and land.water_level_at(at.x, -5.0) < -50.0, "water in the lake, none before it", "")
	_check(is_equal_approx(land.water_depth_at(at.x, -100.0), LabLake.DEEP), "it is as deep as it says", "%.2f m" % land.water_depth_at(at.x, -100.0))

	player.put_at(at + Vector3(0, 0.05, -11.0), 0.0)
	Input.action_press(&"move_forward")
	await _wait(3.0)
	_check(player.moves.kind == Moves.Kind.SWIM or player.other_way is Swimmer, "one falls in from the quay and swims", "at %.1f, %.2f high" % [player.global_position.z, player.global_position.y])
	_picture("lake_swim")
	Input.action_release(&"move_forward")
	player.put_at(at + Vector3(0, LabLake.LEVEL, -LabLake.NEAR - LabLake.LONG + 14.0), 0.0)
	await _wait(0.5)
	Input.action_press(&"move_forward")
	await _wait(9.0)
	Input.action_release(&"move_forward")
	_check(player.other_way == null and absf(player.global_position.y) < 0.1 and player.global_position.z < -LabLake.NEAR - LabLake.LONG, "one walks out on the far shore", "at %.1f, %.2f high" % [player.global_position.z, player.global_position.y])
	player.put_at(at + Vector3(0, 0.05, -LabLake.NEAR - LabLake.LONG - 6.0), PI)
	await _wait(0.6)
	_picture("lake_far")
	await _wait(0.3)
	for x: float in [-300.0, 0.0, at.x - 46.0, at.x + 46.0, at.x + 200.0]:
		player.put_at(Vector3(x, 0.05, -300.0), 0.0)
		await _wait(0.4)
		_check(absf(player.global_position.y) < 0.15, "the floor carries", "at x %.0f" % x)
	var found: Array[String] = _errors.take()
	_check(found.is_empty(), "no errors", "" if found.is_empty() else found[0])
	print("lake test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _picture(what: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PICTURES))
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(PICTURES + what + ".jpg", 0.9)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _check(good: bool, what: String, detail: String) -> void:
	print("%s  %s   %s" % ["ok  " if good else "FAIL", what, detail])
	if not good:
		_failures += 1
