extends Node
## Open tools/water_look.tscn and press F6. Takes pictures of wading, swimming,
## diving and leaping with the game's own camera, in a real window.

@export var output_folder: String = "res://.godot/water"

## [name, depth of the water in metres, pitch, keys held, seconds, body starts so far under water]
const SHOTS: Array[Array] = [
	["wade_level", 0.9, -0.08, [], 0.8, 0.0], ["wade_up", 0.9, 0.18, [], 0.8, 0.0], ["wade_up2", 1.2, 0.45, [], 0.8, 0.0],
	["tread", 3.0, -0.08, [], 1.5, 1.35], ["tread_up", 3.0, 0.15, [], 1.5, 1.35], ["tread_down", 3.0, -0.5, [], 1.5, 1.35],
	["crawl", 3.0, -0.2, [&"move_forward"], 2.1, 1.35], ["sprint", 3.0, -0.2, [&"move_forward", &"run"], 2.0, 1.35],
	["under", 5.0, -0.1, [&"move_forward"], 1.2, 3.0], ["under_down", 5.0, -0.5, [&"move_forward"], 0.7, 2.5], ["under_up", 5.0, 0.5, [], 0.6, 3.6],
	["dash", 5.0, -0.25, [&"move_forward", &"roll"], 0.55, 2.6], ["leap", 5.0, -0.12, [&"move_forward", &"run"], 1.0, 1.35],
	["dolphin", 6.0, 0.6, [&"move_forward", &"jump"], 0.75, 3.4],
	["side_crawl", 4.0, -0.2, [&"move_forward"], 1.55, 1.35], ["side_crawl2", 4.0, -0.2, [&"move_forward"], 1.75, 1.35], ["side_tread", 4.0, -0.2, [], 1.5, 1.35],
	["side_under", 5.0, 0.0, [&"move_forward"], 0.9, 3.0], ["side_leap", 5.0, -0.12, [&"move_forward", &"run"], 1.0, 1.35], ["side_dolphin", 6.0, 0.6, [&"move_forward", &"jump"], 0.75, 3.4]]

var _player: Player
var _rig: Node3D
var _eye := Camera3D.new()


func _ready() -> void:
	get_window().size = Vector2i(1600, 900)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_folder))
	var world: Node = (load("res://scenes/dev_world.tscn") as PackedScene).instantiate()
	add_child(world)
	_player = world.get_node("Player")
	_rig = _player.get_node("CameraRig")
	_eye.far = 6000.0
	_eye.fov = 50.0
	add_child(_eye)
	Season.use(&"summer")
	Weather.jump_to(&"clear")
	DayClock.running = false
	DayClock.set_hours(11.0)
	await _wait(1.5)
	var wanted: PackedStringArray = OS.get_cmdline_user_args()
	for shot: Array in SHOTS:
		if wanted.is_empty() or shot[0] in wanted:
			await _take(shot)
	get_tree().quit()


func _take(shot: Array) -> void:
	var at: Vector2 = spot_with(shot[1])
	var shape: TerrainShape = TerrainShape.shared()
	var y: float = shape.height_at(at.x, at.y) + 0.05
	if shot[5] > 0.0:
		y = shape.water_level_at(at.x, at.y) - float(shot[5])
	_player.put_at(Vector3(at.x, y, at.y), -PI * 0.5)
	_rig.set("pitch", shot[2])
	if float(shot[5]) > 1.5:
		await _wait(0.2)
		_player.global_position.y = y
	for key: StringName in shot[3]:
		Input.action_press(key)
	await _wait(shot[4])
	if str(shot[0]).ends_with("leap"):
		Input.action_press(&"jump")
		await _wait(0.42)
		Input.action_release(&"jump")
	if str(shot[0]).begins_with("side"):
		_eye.global_position = _player.global_position + Vector3(0.4, 0.85, 3.0)
		_eye.look_at(_player.global_position + Vector3(0.0, 0.35, 0.0))
		_eye.make_current()
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(output_folder.path_join(str(shot[0]) + ".png"))
	print(shot[0], " camera ", (_rig.get_node("Arm/Camera") as Node3D).global_position.y - shape.water_level_at(at.x, at.y), " body ", _player.global_position.y - shape.water_level_at(at.x, at.y))
	(_rig.get_node("Arm/Camera") as Camera3D).make_current()
	for key: StringName in shot[3]:
		Input.action_release(key)


## Going east from the shore until the lake is this deep.
static func spot_with(deep: float) -> Vector2:
	var at := Vector2(182.0, 72.0)
	while at.x < 260.0 and TerrainShape.shared().water_depth_at(at.x, at.y) < deep:
		at.x += 0.1
	return at


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout
