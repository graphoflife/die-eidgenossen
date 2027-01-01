extends "res://tools/hook_test.gd"
## Open tools/hook_strip.tscn, run with --fixed-fps 60, in a real window: the grapnel
## in its lane from the side, fifteen pictures a second, see output_folder.

@export var output_folder: String = "res://.godot/hook_film"
@export var scenes: Array[String] = ["edge", "behind", "flow", "tree"]
## Every so many pictures one is kept.
@export var every: int = 4
@export var version: StringName = &"pull"

var _side := Camera3D.new()


func _run() -> void:
	get_window().size = Vector2i(720, 720)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_folder))
	_side.fov = 38.0
	add_child(_side)
	_hall.choose(&"hook", version)
	for one: String in scenes:
		await call("_film_" + one, one)


func _film_edge(id: String) -> void:
	await _throw_and_film(id, Vector3(-4.6, 0, -6.0), Vector3(-4.6, 3.6, -10.0), Vector3(1.6, 3.6, -8.6), [])


func _film_flow(id: String) -> void:
	await _throw_and_film(id, Vector3(-4.6, 0, -6.0), Vector3(-4.6, 3.6, -10.0), Vector3(1.6, 3.6, -8.6), [&"move_forward"])


func _film_behind(id: String) -> void:
	await _throw_and_film(id, Vector3(-4.6, 0, -6.0), Vector3(-4.6, 3.6, -10.0), Vector3(-2.6, 3.4, -5.2), [])


func _film_tree(id: String) -> void:
	await _throw_and_film(id, Vector3(4.8, 0, -8.0), Vector3(4.8, 7.0, -14.0), Vector3(3.2, 6.4, -12.2), [])


func _throw_and_film(id: String, from: Vector3, goal: Vector3, eye: Vector3, keys: Array) -> void:
	await _put(from)
	await _look_at(goal)
	_side.global_position = _lane.to_global(eye)
	_side.look_at(_lane.to_global(Vector3(goal.x, goal.y + 0.1, goal.z + 0.9)))
	_side.make_current()
	for key: StringName in keys:
		Input.action_press(key)
	Input.action_press(&"use")
	await _pictures(id, 0, 3)
	Input.action_release(&"use")
	await _pictures(id, 3, 13)
	if keys.is_empty():
		Input.action_press(&"jump")
	await _pictures(id, 16, 2)
	Input.action_release(&"jump")
	await _pictures(id, 18, 14)
	for key: StringName in keys:
		Input.action_release(key)
	_eye.make_current()
	_player.put_away()
	await _wait(0.5)


func _pictures(id: String, first: int, count: int) -> void:
	for i: int in count:
		for k: int in every:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s_%02d.png" % [output_folder, id, first + i])
