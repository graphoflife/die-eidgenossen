extends Node
## Open tools/music_look.tscn and press F6. Takes pictures of the music corner of
## the test world with a camera of its own, in a real window.

@export var output_folder: String = "res://docs/screenshots"
## Only these pictures; empty = all.
@export var only: Array[String] = []
@export var settle_seconds: float = 1.6

var _player: Player
var _yard: MusicYard
var _camera := Camera3D.new()


func _ready() -> void:
	get_window().size = Vector2i(1600, 900)
	var world: Node = (load("res://scenes/dev_world.tscn") as PackedScene).instantiate()
	add_child(world)
	_player = world.get_node("Player")
	_yard = world.find_children("*", "MusicYard", true, false)[0]
	add_child(_camera)
	_camera.fov = 50.0
	_camera.far = 3000.0
	DayClock.running = false
	_player.global_position = TerrainShape.shared().on_ground(MusicYard.HORN, 0.05)
	await _wait(2.0)
	# Name, instrument, place, turn, camera seen from the player, point to look at, hour, sitting.
	await _shot("95_alphorn", &"alphorn", MusicYard.HORN, 90.0, Vector3(2.9, 1.5, 1.7), Vector3(-0.3, 0.9, -2.2), 10.5, 4)
	await _shot("95_alphorn_close", &"alphorn", MusicYard.HORN, 90.0, Vector3(0.75, 1.62, -1.15), Vector3(0, 1.42, -0.15), 10.5, 4)
	await _shot("95_alphorn_evening", &"alphorn", MusicYard.HORN, 60.0, Vector3(3.6, 1.0, 2.6), Vector3(-1.0, 1.5, -3.0), 18.9, 4)
	await _shot("96_fife", &"fife", MusicYard.FIRE, 0.0, Vector3(0.9, 1.35, -2.1), Vector3(0.1, 0.95, 0), 19.3, 3, true)
	await _shot("96_fife_close", &"fife", MusicYard.FIRE + Vector2(4, 4), 0.0, Vector3(0.35, 1.62, -1.05), Vector3(0.1, 1.5, 0), 10.5, 3)
	await _shot("97_truempi_close", &"truempi", MusicYard.FIRE + Vector2(4, 4), 0.0, Vector3(-0.45, 1.60, -0.95), Vector3(0, 1.5, 0), 10.5, 2)
	await _shot("97_oergeli", &"oergeli", MusicYard.FIRE, 0.0, Vector3(0.75, 1.35, -1.7), Vector3(0.0, 0.95, 0), 15.5, 5, true)
	await _dance("98_dance")
	await _cows("99_cows")
	get_tree().quit()


func _wanted(id: String) -> bool:
	return only.is_empty() or id in only


func _shot(id: String, instrument: StringName, at: Vector2, turn: float, eye: Vector3, goal: Vector3, hour: float, note: int, sitting: bool = false) -> void:
	if not _wanted(id):
		return
	DayClock.set_hours(hour)
	_place(at, turn)
	var playing := Playing.new(instrument)
	_player.take_up(playing)
	if sitting:
		playing.sit_on(_yard.seats[0])
	await _wait(settle_seconds)
	_key(note, true)
	await _wait(0.5 if instrument != &"truempi" else 0.12)
	_look(_player.get_node("Body"), eye, goal)
	await _save(id)
	_key(note, false)


func _place(at: Vector2, turn: float) -> void:
	_player.put_away()
	_player.moves.stop()
	_player.velocity = Vector3.ZERO
	_player.global_position = TerrainShape.shared().on_ground(at, 0.05)
	_player.get_node("Body").rotation.y = deg_to_rad(turn)
	_player.get_node("CameraRig").set("yaw", deg_to_rad(turn))
	_player.get_node("CameraRig").call("snap")


func _look(from: Node3D, eye: Vector3, goal: Vector3) -> void:
	_camera.global_position = from.global_transform * eye
	_camera.look_at(from.global_transform * goal)
	_camera.make_current()


func _dance(id: String) -> void:
	if not _wanted(id):
		return
	DayClock.set_hours(17.5)
	_place(MusicYard.FIRE + Vector2(2.6, 6.5), 90.0)
	_player.take_up(Playing.new(&"fife"))
	await _wait(1.2)
	for i: int in 34:
		_key(i % 7, true)
		await _wait(0.2)
		_key(i % 7, false)
		await _wait(0.08)
	_look(_yard.dancers, Vector3(-2.2, 1.7, -4.6), Vector3(0.3, 0.85, 0))
	_key(3, true)
	await _save(id)
	_key(3, false)


func _cows(id: String) -> void:
	if not _wanted(id):
		return
	DayClock.set_hours(16.0)
	_place(MusicYard.HORN, 130.0)
	_player.take_up(Playing.new(&"alphorn"))
	await _wait(1.0)
	for i: int in 14:
		_key(3 + i % 3, true)
		await _wait(1.6)
		_key(3 + i % 3, false)
		await _wait(0.4)
	_key(5, true)
	_look(_player.get_node("Body"), Vector3(4.2, 2.3, 4.2), Vector3(-1.0, 0.8, -4.0))
	await _save(id)
	_key(5, false)


func _key(note: int, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = (KEY_1 + note) as Key
	event.pressed = down
	Input.parse_input_event(event)


func _save(id: String) -> void:
	await _wait(0.4)
	await RenderingServer.frame_post_draw
	var path: String = output_folder.path_join(id + ".png")
	print(path, "  ", "OK" if get_viewport().get_texture().get_image().save_png(path) == OK else "FAILED")


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
