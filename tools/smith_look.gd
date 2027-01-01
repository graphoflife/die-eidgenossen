extends "res://tools/hook_test.gd"
## Open tools/smith_look.tscn, run with --fixed-fps 60, in a real window: the blow on the hot iron from near by,
## one picture after the other. Pictures: output_folder/smith_<number>.png

@export var output_folder: String = "res://.godot/smith"
@export var pictures: int = 14
@export var every: int = 2


func _run() -> void:
	get_window().size = Vector2i(720, 720)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_folder))
	var eye := Camera3D.new()
	eye.near = 0.02
	eye.fov = 34.0
	add_child(eye)
	_hall.go_to(&"smithing")
	await _wait(1.0)
	_lane = _hall.lane(&"smithing")
	for i: int in 200:
		if _player.skill is QuickSmithing:
			break
		await get_tree().process_frame
	var skill := _player.skill as QuickSmithing
	_check("the smith stands at the anvil", skill != null, "")
	if skill == null:
		return
	await _wait(0.6)
	for canvas: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		(canvas as CanvasLayer).visible = false
	var iron: Vector3 = (skill.get(&"_iron") as Node3D).global_position
	eye.look_at_from_position(iron + Vector3(1.5, 0.45, 0.9), iron + Vector3.UP * 0.15)
	eye.make_current()
	Input.action_press(&"use")
	for i: int in pictures:
		for k: int in every:
			await get_tree().process_frame
		if i == 1:
			Input.action_release(&"use")
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/smith_%02d.png" % [output_folder, i])
	_eye.make_current()
