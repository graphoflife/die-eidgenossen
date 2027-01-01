extends "res://tools/hook_test.gd"
## Open tools/work_strip.tscn, run with --fixed-fps 60, in a real window: each blow at work
## from the side and from in front, fifteen pictures a second.
## Pictures: output_folder/<scene>_<side or front>_<number>.png

@export var output_folder: String = "res://.godot/work"
## Lane, where one stands, what one strikes at.
@export var scenes: Array[Array] = [["felling", Vector3(0.0, 0, -8.6), Vector3(0.0, 1.0, -10.0)], ["rock", Vector3(-1.8, 0, -6.2), Vector3(-1.8, 0.6, -8.0)]]
@export var blows: int = 2
@export var pictures: int = 24
@export var every: int = 4

var _side := Camera3D.new()


func _run() -> void:
	get_window().size = Vector2i(640, 640)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_folder))
	_side.fov = 40.0
	add_child(_side)
	for one: Array in scenes:
		_hall.go_to(StringName(one[0]))
		await _wait(1.2)
		_lane = _hall.lane(StringName(one[0]))
		for view: String in ["side", "front"]:
			await _film(one[0], view, one[1], one[2])


func _film(id: String, view: String, from: Vector3, goal: Vector3) -> void:
	_lane.put_back()
	await _wait(0.5)
	_player.put_at(_lane.to_global(from), 0.0)
	_rig.set("yaw", 0.0)
	_player.gear.draw()
	await _wait(1.0)
	var middle: Vector3 = _lane.to_global(from.lerp(goal, 0.35)) * Vector3(1, 0, 1) + Vector3.UP * 1.05
	_side.global_position = middle + (Vector3(3.9, 0.15, 0.2) if view == "side" else Vector3(2.9, 0.4, -2.3))
	_side.look_at(middle)
	_side.make_current()
	for canvas: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		(canvas as CanvasLayer).visible = false
	var number: int = 0
	for blow: int in blows:
		Input.action_press(&"use")
		for i: int in pictures:
			for k: int in every:
				await get_tree().process_frame
			if i == 0:
				Input.action_release(&"use")
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%s_%s_%02d.png" % [output_folder, id, view, number])
			number += 1
	_eye.make_current()
	_player.put_away()
	await _wait(0.3)
