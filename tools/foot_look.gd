extends Node
## Open tools/foot_look.tscn and press F6. Pictures of the second version on foot
## (wall run, jump off the wall, jump in the air, glide) into .godot/foot/.

@export var output_folder: String = "res://.godot/foot"

var _player: Player
var _rig: Node3D
var _eye := Camera3D.new()
var _shape: TerrainShape


func _ready() -> void:
	get_window().size = Vector2i(1280, 720)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_folder))
	var world: Node = (load("res://scenes/dev_world.tscn") as PackedScene).instantiate()
	add_child(world)
	_player = world.get_node("Player")
	_rig = _player.get_node("CameraRig")
	_shape = TerrainShape.shared()
	_eye.fov = 48.0
	add_child(_eye)
	Season.use(&"summer")
	Weather.jump_to(&"clear")
	DayClock.running = false
	DayClock.set_hours(10.5)
	var before: Dictionary = Options.play_ways.duplicate()
	PlayWays.choose(Player.LEVEL, Acrobat.WAY)
	var wall := StaticBody3D.new()
	BuildingParts.add_box(wall, Vector3(0, 4, 0), Vector3(1, 12, 60))
	var sketch := MeshSketch.new()
	sketch.box(Vector3(0, 4, 0), Vector3(1, 12, 60), BuildingParts.OLD_LOG)
	BuildingParts.add_mesh(wall, sketch)
	add_child(wall)
	wall.global_position = _shape.on_ground(Vector2(-58.6, 110))
	await _wait(1.5)
	_player.put_at(_shape.on_ground(Vector2(-60, 128), 0.05), -0.12)
	_rig.set("yaw", -0.12)
	_rig.call("snap")
	await _wait(0.5)
	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	await _wait(0.5)
	await _jump_key()
	while _player.acrobat.wall == Vector3.ZERO:
		await get_tree().physics_frame
	await _wait(0.25)
	await _save("wall")
	await _save("wall_side", Vector3(-3.4, 1.4, -1.6))
	await _wait(0.2)
	await _jump_key()
	await _wait(0.14)
	await _save("off", Vector3(-3.0, 1.0, -3.0))
	await _wait(0.2)
	Input.action_press(&"jump")
	await _wait(0.2)
	await _save("second", Vector3(-3.6, 0.8, -0.8))
	await _wait(0.65)
	await _save("glide", Vector3(-3.6, 0.8, -0.8))
	await _save("glide_behind")
	Options.choose(&"play_ways", before)
	get_tree().quit()


func _save(id: String, from := Vector3.ZERO) -> void:
	if from != Vector3.ZERO:
		var at: Vector3 = _player.global_position
		_eye.global_position = at + from
		_eye.look_at(at + Vector3.UP * 1.0)
		_eye.make_current()
	get_tree().paused = true
	for i: int in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(output_folder.path_join(id + ".png"))
	print("saved ", id)
	get_tree().paused = false
	(_rig.get_node("Arm/Camera") as Camera3D).make_current()


func _jump_key() -> void:
	Input.action_press(&"jump")
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release(&"jump")


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false, true).timeout
