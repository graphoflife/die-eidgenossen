extends Node
## Open tools/motion_take.tscn and press F6. The real player in the lab stands, walks,
## runs, turns sharply, stops and jumps in one take, steered by keys as a person would.
## Every second picture goes into .godot/take/, once from the player's own camera, once
## from the side.

@export var output_folder: String = "res://.godot/take"
@export var mark: String = "now"
@export var woman: bool = false
@export var size := Vector2i(640, 400)
@export var starts_at := Vector3(0, 0.05, 40)
## Seconds into the take, keys that are held from then on.
@export var keys: Dictionary[float, Array] = {
	0.0: [], 0.7: [&"move_forward"], 3.5: [&"move_forward", &"run"], 6.3: [&"move_right", &"run"], 7.6: [&"move_left", &"run"],
	9.0: [], 10.4: [&"move_forward", &"run"], 11.6: [&"move_forward", &"run", &"jump"], 11.8: [&"move_forward", &"run"], 13.2: [], 14.2: [&"jump"], 14.4: []}
@export var lasts: float = 15.4
@export var side_distance: float = 5.2

var _side := SubViewport.new()
var _camera := Camera3D.new()


func _ready() -> void:
	Options.for_tools = true
	HowTo.at_boards = false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_folder))
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	get_tree().change_scene_to_file(Journey.SCENES[&"lab"])
	while get_tree().get_first_node_in_group(&"lab") == null:
		await get_tree().process_frame
	var player: Player = get_tree().get_first_node_in_group(&"player")
	if woman:
		var look: FigureLook = preload("res://tools/body_look.gd").person(&"maid", true)
		(player.find_children("*", "Figure", true, false)[0] as Figure).wear(look)
	_side.size = size
	_side.world_3d = player.get_world_3d()
	_side.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_side.msaa_3d = Viewport.MSAA_4X
	add_child(_side)
	_side.add_child(_camera)
	_camera.fov = 30.0
	player.put_at(starts_at, PI)
	for i: int in 50:
		await get_tree().process_frame
	await _play(player)
	get_tree().quit()


func _play(player: Player) -> void:
	var held: Array = []
	var time: float = 0.0
	var saved: int = 0
	var frame: int = 0
	while time < lasts:
		var now: Array = held
		for from: float in keys:
			if time >= from:
				now = keys[from]
		for key: StringName in held:
			if key not in now:
				Input.action_release(key)
		for key: StringName in now:
			if key not in held:
				Input.action_press(key)
		held = now
		var middle: Vector3 = player.global_position + Vector3.UP * 0.95
		_camera.look_at_from_position(middle + Vector3(side_distance, 0.25, 0.0), middle)
		await RenderingServer.frame_post_draw
		if frame % 2 == 0:
			_save(get_viewport().get_texture().get_image(), "own", saved)
			_save(_side.get_texture().get_image(), "side", saved)
			saved += 1
		await get_tree().process_frame
		frame += 1
		time += get_process_delta_time()


func _save(picture: Image, view: String, i: int) -> void:
	picture.convert(Image.FORMAT_RGB8)
	picture.resize(size.x, size.y, Image.INTERPOLATE_BILINEAR)
	picture.save_jpg(output_folder.path_join("%s_%s_%03d.jpg" % [mark, view, i]), 0.92)
