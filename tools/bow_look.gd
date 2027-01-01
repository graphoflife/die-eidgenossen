extends Node
## Open tools/bow_look.tscn (_cross for the crossbow), run with --fixed-fps 60, in a real window: drawing, holding,
## loosing, standing, walking, aiming up and down, each from three sides.
## Pictures: output_folder/<weapon>_<moment>_<side>.png

@export var output_folder: String = "res://.godot/bow"
@export var weapon: StringName = &"bow"
## Picture number after the button goes down, 60 a second.
@export var draw_pictures: Array[int] = [6, 18, 34, 100]
## The same after letting go.
@export var loose_pictures: Array[int] = [2, 8, 20]
@export var start := Vector3(14.0, 0.05, 8.0)

## Head, hands and string from near by, from five sides.
@export var close: bool = false
const CLOSE_SIDES: Dictionary[String, Vector3] = {"front": Vector3(0.25, 0.05, -2.6), "left": Vector3(-2.3, 0.1, -0.1), "right": Vector3(2.3, 0.1, -0.1), "behind": Vector3(0.5, 0.25, 2.3), "above": Vector3(0.02, 2.4, 0.05)}
const SIDES: Dictionary[String, Vector3] = {"left": Vector3(-3.1, 0.15, -0.5), "front": Vector3(0.7, 0.15, -3.1), "right": Vector3(2.9, 0.5, 1.2)}

var _player: Player
var _rig: Node3D
var _eye := Camera3D.new()


func _ready() -> void:
	get_window().size = Vector2i(720, 720) if close else Vector2i(420, 560)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_folder))
	Options.for_tools = true
	HowTo.at_boards = false
	Device.kind = Device.Kind.PAD
	var lab: Node = (load("res://scenes/lab.tscn") as PackedScene).instantiate()
	add_child(lab)
	_player = lab.get_node(^"Player")
	_rig = _player.get_node(^"CameraRig")
	_eye.near = 0.02
	_eye.fov = 36.0
	add_child(_eye)
	await _wait(120)
	_player.gear.choose(weapon)
	_player.gear.draw()
	await _shots("carried", 60)
	Input.action_press(&"use")
	var gone: int = 0
	for at: int in draw_pictures:
		await _wait(at - gone)
		gone = at
		await _shots("draw_%03d" % at, 0)
	Input.action_release(&"use")
	gone = 0
	for at: int in loose_pictures:
		await _wait(at - gone)
		gone = at
		await _shots("loose_%03d" % at, 0)
	for pitch: Array in [["up", 0.6], ["down", -0.6]]:
		await _aim(pitch[0], pitch[1], [])
	await _aim("level", 0.0, [])
	await _aim("walks", 0.0, [&"move_forward"])
	await _aim("aside", 0.0, [&"move_right"])
	get_tree().quit()


func _aim(what: String, pitch: float, keys: Array) -> void:
	await _wait(60)
	_player.put_at(start, 0.0)
	_rig.set("yaw", 0.0)
	_rig.set("pitch", pitch)
	if not _player.gear.drawn:
		_player.gear.draw()
	await _wait(30)
	Input.action_press(&"use")
	for key: StringName in keys:
		Input.action_press(key)
	for i: int in 90 if weapon == &"bow" else 170:
		_rig.set("pitch", pitch)
		if weapon != &"bow" and i == 110:
			Input.action_release(&"use")  # wound: now it is aimed
		await get_tree().process_frame
	await _shots(what, 0)
	for key: StringName in keys:
		Input.action_release(key)
	Input.action_release(&"use")
	_rig.set("pitch", 0.0)


func _wait(pictures: int) -> void:
	for i: int in pictures:
		await get_tree().process_frame


## The game stands still while it is looked at from all sides.
func _shots(what: String, before: int) -> void:
	await _wait(before)
	# Only after a whole picture: before that the weapon is still where the figure was one step ago.
	await RenderingServer.frame_post_draw
	get_tree().paused = true
	var body: Node3D = _player.get_node(^"Body")
	var sides: Dictionary[String, Vector3] = CLOSE_SIDES if close else SIDES
	_eye.fov = 33.0 if close else 36.0
	for side: String in sides:
		var middle: Vector3 = Smooth.place(_player) + (Vector3.UP * 1.50 - body.global_basis.z * 0.26 if close else Vector3.UP * 1.05)
		_eye.look_at_from_position(middle + body.global_basis * sides[side], middle, -body.global_basis.z if side == "above" else Vector3.UP)
		_eye.make_current()
		for one: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
			(one as CanvasLayer).visible = false
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s_%s_%s.png" % [output_folder, weapon, what, side])
	get_tree().paused = false
