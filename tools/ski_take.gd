extends Node
## Open tools/ski_take.tscn and press F6, needs a window. How skiing and sledging begin, in the lab lane with
## snow: ten pictures a second from the side, from behind and from the front, all on one sheet for each view.
## Steered by keys as a person would.

@export var output_folder: String = "res://.godot/take"
@export var mark: String = "now"
## Only these of CASES; empty = all.
@export var only: Array[String] = []
@export var cell := Vector2i(192, 216)
@export var columns: int = 10
@export var every: float = 0.1

const F: StringName = &"move_forward"
const B: StringName = &"move_back"
const R: StringName = &"move_right"
const L: StringName = &"move_left"
## what, metres down the hill, looking (degrees off straight down), keys from a second on, how long.
## At 0.5 s the thing is put on.
const CASES: Dictionary[String, Array] = {
	"old_flat": [&"old", 353.0, 0.0, {1.5: [F], 4.6: []}, 6.0],
	"old_across": [&"old", 50.0, 80.0, {1.5: [F], 3.5: [F, L], 5.0: [F]}, 6.0],
	"old_down": [&"old", 24.0, 0.0, {1.5: [F], 3.2: [L], 4.4: [R], 5.4: [B]}, 7.0],
	"old_up": [&"old", 290.0, 180.0, {1.0: [F]}, 4.0],
	"new_flat": [&"alpine", 353.0, 0.0, {1.5: [F], 4.6: []}, 6.0],
	"new_across": [&"alpine", 50.0, 80.0, {1.5: [F], 3.5: [F, L], 5.0: [F]}, 6.0],
	"new_down": [&"alpine", 24.0, 0.0, {1.5: [F], 3.2: [L], 4.4: [R], 5.4: [B]}, 7.0],
	"new_up": [&"alpine", 290.0, 180.0, {1.0: [F]}, 4.0],
	"sledge_flat": [&"sledge", 353.0, 0.0, {1.5: [F], 4.6: []}, 6.0],
	"sledge_down": [&"sledge", 24.0, 0.0, {1.5: [F], 3.8: [L], 4.8: [R], 5.6: [B]}, 7.0],
}
## Where the cameras stand, seen from the figure; x to the right, z behind.
const VIEWS: Dictionary[String, Vector3] = {"side": Vector3(5.4, 0.5, 0.0), "behind": Vector3(1.2, 1.0, 5.4), "front": Vector3(-1.4, 0.6, -5.4)}

var _eyes: Dictionary[String, SubViewport] = {}
var _player: Player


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
	_player = get_tree().get_first_node_in_group(&"player")
	for view: String in VIEWS:
		var eye := SubViewport.new()
		eye.size = cell * 2
		eye.world_3d = _player.get_world_3d()
		eye.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		var camera := Camera3D.new()
		camera.fov = 28.0
		eye.add_child(camera)
		add_child(eye)
		_eyes[view] = eye
	var hall: LabHall = get_tree().get_first_node_in_group(&"lab")
	hall.go_to(&"snow")
	await _wait(1.5)
	for id: String in CASES:
		if only.is_empty() or id in only:
			await _take(id, hall.lane(&"snow").position.x)
			print("TAKEN ", id)
	get_tree().quit()


func _take(id: String, x: float) -> void:
	var how: Array = CASES[id]
	var yaw: float = PI + deg_to_rad(how[2])
	_player.on_foot()
	_player.put_at(Vector3(x, LabHill.height(0.0, how[1]) + 0.05, LabHill.z_of(how[1])), yaw)
	var sheets: Dictionary[String, Image] = {}
	var count: int = int(float(how[4]) / every)
	for view: String in VIEWS:
		sheets[view] = Image.create_empty(cell.x * columns, cell.y * ceili(float(count) / columns), false, Image.FORMAT_RGB8)
	var sledge: HornSledge
	var time: float = 0.0
	var taken: int = 0
	var held: Array = []
	var facing: float = yaw
	while taken < count:
		if time >= 0.5 and _player.other_way == null:
			match how[0]:
				&"old": _player.go_by(Skiing.new())
				&"alpine": _player.go_by(AlpineSkiing.new(false, SkiOutfit.Kind.JACKET))
				&"sledge":
					sledge = HornSledge.new()
					_player.go_by(Sledging.new(sledge))
		var now: Array = []
		for from: float in how[3]:
			if time >= from:
				now = how[3][from]
		for key: StringName in held:
			if key not in now:
				Input.action_release(key)
		for key: StringName in now:
			if key not in held:
				Input.action_press(key)
		held = now
		var middle: Vector3 = Smooth.place(_player) + Vector3.UP * 0.85
		facing = lerp_angle(facing, Smooth.seen(_player.get_node(^"Body")).basis.get_euler().y, 0.1)
		for view: String in VIEWS:
			var at: Vector3 = middle + Basis(Vector3.UP, facing) * VIEWS[view]
			at.y = maxf(at.y, LabHill.height(at.x - x, at.z - LabHill.z_of(0.0)) + 0.3)
			(_eyes[view].get_child(0) as Camera3D).look_at_from_position(at, middle)
		await RenderingServer.frame_post_draw
		if time >= taken * every:
			for view: String in VIEWS:
				var picture: Image = _eyes[view].get_texture().get_image()
				picture.convert(Image.FORMAT_RGB8)
				picture.resize(cell.x, cell.y, Image.INTERPOLATE_BILINEAR)
				@warning_ignore("integer_division")
				sheets[view].blit_rect(picture, Rect2i(Vector2i.ZERO, cell), Vector2i(taken % columns * cell.x, taken / columns * cell.y))
			taken += 1
		await get_tree().process_frame
		time += get_process_delta_time()
	for key: StringName in held:
		Input.action_release(key)
	_player.on_foot()
	if sledge != null:
		sledge.queue_free()
	for view: String in VIEWS:
		sheets[view].save_jpg(output_folder.path_join("%s_%s_%s.jpg" % [mark, id, view]), 0.9)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout
