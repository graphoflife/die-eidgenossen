extends Node
## Open tools/hold_look.tscn, run with --fixed-fps 60, in a real window: everything that
## can be held. For each thing: the hand close from outside and from in front, the whole
## body from two sides, and a row of pictures while walking and running.
## Pictures: output_folder/<thing>_<what>.png. Shared among hold_look, _2 and _3.

## These are no gear: they lie about and are taken with one hand.
const HANDS: Array[StringName] = [&"lantern", &"jug", &"plank"]

@export var output_folder: String = "res://.godot/hold"
@export var things: Array[StringName] = Gear.ALL
@export var walks: bool = true
@export var row: int = 4
## Only the rows, with the button held first, then the stick: a strong blow that waits while one walks.
@export var holds_a_blow: bool = false
## Pictures drawn from one of a row to the next.
@export var apart: int = 9
@export var start := Vector3(14.0, 0.05, 8.0)

var _player: Player
var _eye := Camera3D.new()


func _ready() -> void:
	get_window().size = Vector2i(640, 640)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_folder))
	Options.for_tools = true
	HowTo.at_boards = false
	Device.kind = Device.Kind.PAD
	var lab: Node = (load("res://scenes/lab.tscn") as PackedScene).instantiate()
	add_child(lab)
	_player = lab.get_node(^"Player")
	_eye.near = 0.02
	add_child(_eye)
	await _wait(2.0)
	for id: StringName in things:
		if holds_a_blow:
			await _row(id, "hold_walk", [&"move_left"])
			await _row(id, "hold_run", [&"move_left", &"run"])
		else:
			await _show(id)
	get_tree().quit()


func _wait(seconds: float) -> void:
	var left: float = seconds
	while left > 0.0:
		await get_tree().process_frame
		left -= get_process_delta_time()


func _show(id: StringName) -> void:
	_player.put_at(start, 0.0)
	_player.get_node(^"CameraRig").set("yaw", 0.0)
	_take(id)
	await _wait(1.2)
	var body: Node3D = _player.get_node(^"Body")
	for i: int in 2:
		var hand: Vector3 = _hand(i)
		var name_of: String = "%s_%s" % [id, "left" if i == 0 else "right"]
		var side: float = i * 2.0 - 1.0
		await _shoot(name_of + "_a", hand, body.global_basis * Vector3(side * 0.42, 0.10, -0.12), 40.0)
		await _shoot(name_of + "_b", hand, body.global_basis * Vector3(-side * 0.10, 0.08, -0.44), 40.0)
	await _shoot("%s_shoulder" % id, body.global_transform * Vector3(0.18, 1.5, 0.05), body.global_basis * Vector3(0.75, 0.35, -0.75), 45.0)
	var middle: Vector3 = body.global_position + Vector3.UP * 1.0
	await _shoot("%s_side" % id, middle, body.global_basis * Vector3(3.6, 0.1, -0.3), 38.0)
	await _shoot("%s_front" % id, middle, body.global_basis * Vector3(1.0, 0.2, -3.5), 38.0)
	if walks:
		await _row(id, "walk", [&"move_left"])
		await _row(id, "run", [&"move_left", &"run"])
	_empty()
	await _wait(0.3)


func _empty() -> void:
	_player.put_away()
	for i: int in 2:
		var thing: Carried = _player.hands.things[i]
		if thing != null:
			_player.hands.hand_over(i)
			thing.queue_free()


## Takes the thing into the hand.
func _take(id: StringName) -> void:
	if id in HANDS:
		var thing: Carried = Lantern.new() if id == &"lantern" else Jug.new() if id == &"jug" else Plank.new()
		_player.get_parent().add_child(thing)
		_player.hands.take(thing, 1)
		return
	_player.gear.choose(id)
	_player.gear.draw()


func _row(id: StringName, what: String, keys: Array[StringName]) -> void:
	_empty()
	await _wait(0.1)
	_player.put_at(start, 0.0)
	_take(id)
	if holds_a_blow:
		await _wait(0.4)
		Input.action_press(&"use")
		await _wait(0.4)
	for key: StringName in keys:
		Input.action_press(key)
	await _wait(0.1 if holds_a_blow else 1.0)
	for i: int in row:
		for k: int in apart:
			await get_tree().process_frame
		await _shoot("%s_%s_%d" % [id, what, i], Smooth.place(_player) + Vector3.UP * 1.0, Vector3(-1.6, 0.3, -3.2), 38.0)
	for key: StringName in keys:
		Input.action_release(key)
	Input.action_release(&"use")
	await _wait(0.5)


func _hand(i: int) -> Vector3:
	var body := _player.get_node(^"Body") as Figure
	return (Smooth.seen(body) * body.motion.hand_place(i)).origin


func _shoot(id: String, at: Vector3, from: Vector3, angle: float) -> void:
	_eye.fov = angle
	_eye.look_at_from_position(at + from, at)
	_eye.make_current()
	for one: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		(one as CanvasLayer).visible = false
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [output_folder, id])
