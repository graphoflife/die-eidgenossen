extends Node
## Open tools/motion_strip.tscn, run with --fixed-fps 60, in a real window. A movement picture by
## picture from three sides at once: one row each from the side, from ahead and from behind.
## Steered by keys as a person would. Sheets: output_folder/<case>_<mark>.png; the numbers of the
## legs in every picture are printed for the worst one.

@export var output_folder: String = "res://.godot/strip"
@export var mark: String = "now"
## Only these of CASES; empty = all.
@export var only: Array[String] = []
@export var cell := Vector2i(230, 270)
## Close to the legs and feet instead of the whole body.
@export var legs_only: bool = false

## Prints the feet in every picture; without a window there are only the numbers.
@export var prints: bool = false

const U: StringName = &"use"
const L: StringName = &"move_left"
const R: StringName = &"move_right"
const F: StringName = &"move_forward"
const B: StringName = &"move_back"
const RUN: StringName = &"run"
## what: thing in hand, lane with a place to stand in it ("" = open floor), keys from a picture on, first
## picture taken, pictures between two, how many.
const CASES: Dictionary[String, Array] = {
	"sword_hold_walk": [&"sword", "", {0: [U], 24: [U, L], 84: []}, 20, 6, 14],
	"sword_hold_start": [&"sword", "", {0: [U], 24: [U, F], 60: []}, 22, 3, 14],
	"sword_hold_back": [&"sword", "", {0: [U], 24: [U, L], 54: [U, R], 84: []}, 48, 4, 14],
	"sword_walk_hold": [&"sword", "", {0: [L], 60: [L, U], 120: [L]}, 58, 6, 14],
	"two_hold_walk": [&"two_hander", "", {0: [U], 24: [U, L], 84: []}, 20, 6, 14],
	"axe_hold_walk": [&"axe", "", {0: [U], 24: [U, L], 84: []}, 20, 6, 14],
	"pickaxe_hold_run": [&"pickaxe", "", {0: [U], 24: [U, L, RUN], 84: []}, 20, 6, 14],
	"sword_blows": [&"sword", "", {0: [U], 4: [], 26: [U], 30: [], 52: [U], 56: []}, 2, 6, 14],
	"axe_walk": [&"axe", "", {0: [L]}, 60, 5, 14],
	"pickaxe_walk": [&"pickaxe", "", {0: [L]}, 60, 5, 14],
	"sword_walk": [&"sword", "", {0: [L]}, 60, 5, 14],
	"axe_run": [&"axe", "", {0: [L, RUN]}, 60, 4, 14],
	"fell": [&"axe", "felling", {0: [U], 4: [], 76: [U], 80: []}, 0, 4, 28],
	"fell_fine": [&"axe", "felling", {0: [U], 4: []}, 2, 2, 28],
	"rock": [&"pickaxe", "rock", {0: [U], 4: [], 76: [U], 80: []}, 0, 4, 28],
}
const PLACES: Dictionary[String, Vector3] = {"felling": Vector3(0.0, 0, -8.6), "rock": Vector3(-1.8, 0, -6.2)}
const OPEN := Vector3(14.0, 0.05, 8.0)
const COLUMNS: int = 14
## Seen from the figure; x to the right, z behind.
const VIEWS: Array[Vector3] = [Vector3(5.4, 0.2, -0.4), Vector3(-2.2, 0.5, -5.0), Vector3(1.6, 0.7, 5.2)]

var _eyes: Array[SubViewport] = []
var _player: Player
var _figure: Figure
var _hall: LabHall


func _ready() -> void:
	Options.for_tools = true
	HowTo.at_boards = false
	Device.kind = Device.Kind.PAD
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_folder))
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	get_tree().change_scene_to_file(Journey.SCENES[&"lab"])
	while get_tree().get_first_node_in_group(&"lab") == null:
		await get_tree().process_frame
	_hall = get_tree().get_first_node_in_group(&"lab")
	_player = get_tree().get_first_node_in_group(&"player")
	_figure = _player.get_node(^"Body") as Figure
	for view: Vector3 in VIEWS:
		var eye := SubViewport.new()
		eye.size = cell * 2
		eye.world_3d = _player.get_world_3d()
		eye.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		var camera := Camera3D.new()
		camera.fov = 13.0 if legs_only else 26.0
		eye.add_child(camera)
		add_child(eye)
		_eyes.append(eye)
	await _pictures(90)
	for id: String in CASES:
		if only.is_empty() or id in only:
			await _take(id)
			print("TAKEN ", id)
	get_tree().quit()


func _pictures(number: int) -> void:
	for i: int in number:
		await get_tree().process_frame


func _take(id: String) -> void:
	var how: Array = CASES[id]
	_player.put_away()
	_press([])
	await _pictures(10)
	if how[1] == "":
		_player.put_at(OPEN, 0.0)
		_player.gear.choose(how[0])
	else:
		_hall.go_to(StringName(how[1]))
		await _pictures(70)
		var lane: LabLane = _hall.lane(StringName(how[1]))
		lane.put_back()
		await _pictures(30)
		_player.put_at(lane.to_global(PLACES[how[1]]), 0.0)
	_player.get_node(^"CameraRig").set("yaw", 0.0)
	_player.gear.draw()
	await _pictures(60)
	var first: int = how[3]
	var number: int = how[5]
	var sheet := Image.create_empty(cell.x * COLUMNS, cell.y * VIEWS.size() * ceili(float(number) / COLUMNS), false, Image.FORMAT_RGB8)
	# In the open the camera looks along the way one walks.
	var facing := Basis(Vector3.UP, PI * 0.5 if how[1] == "" and not F in (how[2] as Dictionary).values().reduce(func(a: Array, b: Array) -> Array: return a + b, []) else 0.0)
	var n: int = 0
	var worst: Dictionary[String, Vector2] = {}
	for i: int in first + int(how[4]) * number:
		if (how[2] as Dictionary).has(i):
			_press(how[2][i])
		var at: Vector3 = Smooth.place(_player) + Vector3.UP * (0.35 if legs_only else 0.98)
		for v: int in VIEWS.size():
			var camera: Camera3D = _eyes[v].get_child(0)
			camera.look_at_from_position(at + facing * VIEWS[v], at)
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
		_measure(i, worst)
		if DisplayServer.get_name() != "headless" and i >= first and (i - first) % int(how[4]) == 0 and n < number:
			for v: int in VIEWS.size():
				var image: Image = _eyes[v].get_texture().get_image()
				image.convert(Image.FORMAT_RGB8)
				image.resize(cell.x, cell.y, Image.INTERPOLATE_LANCZOS)
				@warning_ignore("integer_division")
				sheet.blit_rect(image, Rect2i(Vector2i.ZERO, cell), Vector2i(n % COLUMNS * cell.x, (n / COLUMNS * VIEWS.size() + v) * cell.y))
			n += 1
		await get_tree().process_frame
	_press([])
	for what: String in worst:
		print("%s %s %.3f at picture %d" % [id, what, worst[what].x, int(worst[what].y)])
	if DisplayServer.get_name() != "headless":
		sheet.save_png("%s/%s%s_%s.png" % [output_folder, id, "_legs" if legs_only else "", mark])


func _press(keys: Array) -> void:
	for key: StringName in [U, L, R, F, B, RUN]:
		if key in keys:
			Input.action_press(key)
		else:
			Input.action_release(key)


## What no leg may do: miss its goal, bend the foot too far, slide or jump, metres and radians.
func _measure(i: int, worst: Dictionary[String, Vector2]) -> void:
	var motion: FigureMotion = _figure.motion
	var bones: Skeleton3D = _figure.find_children("*", "Skeleton3D", true, false)[0]
	for k: int in 2:
		var thigh: int = FigureRig.THIGH_L if k == 0 else FigureRig.THIGH_R
		var ankle: Transform3D = bones.get_bone_global_pose(thigh + 2)
		var shin: Transform3D = bones.get_bone_global_pose(thigh + 1)
		_keep(worst, "misses", ankle.origin.distance_to(motion.leg_goals[k]), i)
		_keep(worst, "foot_bends", shin.basis.y.angle_to(ankle.basis.y), i)
		_keep(worst, "foot_from_hip", Vector2(ankle.origin.x - motion.pelvis.origin.x, ankle.origin.z - motion.pelvis.origin.z).length(), i)
		var now: Vector3 = _figure.global_transform * ankle.origin
		var name_of: String = "ankle%d" % k
		if prints:
			var lunge: FigureLunge = motion.lunge
			print("%3d foot %d at %.2f %.2f %.2f, %.1f m/s  from hip %.2f  into %.2f coil %.2f share %.2f walks %.2f step %.2f" % [i, k, now.x, now.y, now.z, (get_meta(name_of, now) as Vector3).distance_to(now) * 60.0, Vector2(ankle.origin.x - motion.pelvis.origin.x, ankle.origin.z - motion.pelvis.origin.z).length(), lunge.into, lunge.coil, lunge.share, lunge.get(&"_walks"), lunge.get(&"_step")])
		if i > 0 and has_meta(name_of):
			_keep(worst, "foot_speed", (get_meta(name_of) as Vector3).distance_to(now) * 60.0, i)
		set_meta(name_of, now)


func _keep(worst: Dictionary[String, Vector2], what: String, value: float, i: int) -> void:
	if not worst.has(what) or worst[what].x < value:
		worst[what] = Vector2(value, i)
