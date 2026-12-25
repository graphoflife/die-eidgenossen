extends Node
## Open tools/ride_look.tscn and press F6. Takes pictures of the horse that
## comes at a whistle, gallops uphill, jumps and swims, in a real window.

@export var output_folder: String = "res://.godot/ride"

var _player: Player
var _rig: Node3D
var _eye := Camera3D.new()
var _own: OwnHorse


func _ready() -> void:
	get_window().size = Vector2i(1600, 900)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_folder))
	var world: Node = (load("res://scenes/dev_world.tscn") as PackedScene).instantiate()
	add_child(world)
	_player = world.get_node("Player")
	_rig = _player.get_node("CameraRig")
	_own = OwnHorse.of(_player)
	_eye.fov = 50.0
	_eye.far = 6000.0
	add_child(_eye)
	Season.use(&"summer")
	Weather.jump_to(&"clear")
	DayClock.running = false
	DayClock.set_hours(10.5)
	await _wait(1.5)
	await _comes()
	await _hill()
	await _jump()
	await _lake()
	await _arms()
	get_tree().quit()


func _comes() -> void:
	_player.put_at(TerrainShape.shared().on_ground(Vector2(-60, 125), 0.1), 0.3)
	await _wait(0.5)
	_own.call_it()
	await _wait(0.7)
	for id: String in ["comes", "near", "stands"]:
		var to: Vector3 = _own.horse.global_position - _player.global_position
		print("horse %.1f m away" % to.length())
		to.y = 0.0
		_eye.global_position = _player.global_position + Vector3.UP * 2.0 - to.normalized() * 4.5 + to.normalized().cross(Vector3.UP) * 1.4
		_eye.look_at(_own.horse.global_position + Vector3.UP * 0.8)
		await _save(id, Vector3.INF)
		await _wait(0.9)
	_own.mount()
	await _wait(0.8)


func _hill() -> void:
	await _lead(Vector2(70, -120), 0.0)
	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	await _wait(3.2)
	await _save("hill")
	await _save("gallop_close", Vector3(2.6, 1.9, -1.3))
	_release()


func _jump() -> void:
	var jump: Array = RideYard.JUMPS[1]
	var turn: float = deg_to_rad(jump[1])
	var at: Vector2 = RideYard.PLACE + (jump[0] as Vector2)
	await _lead(at + Vector2(sin(turn), cos(turn)) * 15.0, turn)
	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	var left: float = 4.0
	while left > 0.0 and not (_own.horse.flying and _own.horse.velocity.y < 1.0):
		await get_tree().physics_frame
		left -= 1.0 / 60.0
	await _save("jump_side", Vector3(5.0, 0.9, -0.8))
	_release()


func _lake() -> void:
	await _lead(Vector2(180, 72), -PI * 0.5)
	Input.action_press(&"move_forward")
	await _wait(5.0)
	await _save("swims")
	await _save("swims_side", Vector3(4.2, 1.4, -1.4))
	_release()


func _arms() -> void:
	await _lead(Vector2(-30, 128), PI * 0.5)
	_player.take_up(Archery.new())
	Input.action_press(&"move_forward")
	Input.action_press(&"use")
	await _wait(0.8)
	_rig.set("yaw", _own.horse.rotation.y + 1.0)
	await _wait(0.3)
	await _save("bow")
	await _save("bow_side", Vector3(-3.4, 1.6, -1.6))
	_release()


func _lead(at: Vector2, yaw: float) -> void:
	_release()
	var horse: Horse = _own.horse
	horse.global_transform = Transform3D(Basis(Vector3.UP, yaw), TerrainShape.shared().on_ground(at, 0.05))
	horse.speed = 0.0
	horse.velocity = Vector3.ZERO
	_rig.set("yaw", yaw)
	_rig.set("pitch", -0.12)
	if _player.other_way == null:
		_player.go_by(Riding.new(horse))
	_rig.call("snap")
	await _wait(0.6)


## from: place of the camera seen from the horse (right, up, back); zero = the game's own.
func _save(id: String, from := Vector3.ZERO) -> void:
	if from == Vector3.INF:
		_eye.make_current()
	elif from != Vector3.ZERO:
		var horse: Horse = _own.horse
		_eye.global_position = horse.global_position + Basis(Vector3.UP, horse.rotation.y) * from
		_eye.look_at(horse.global_position + Vector3.UP * 1.3)
		_eye.make_current()
	get_tree().paused = true
	for i: int in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(output_folder.path_join(id + ".png"))
	print("saved ", id, "  %.1f m/s" % _own.horse.speed)
	get_tree().paused = false
	(_rig.get_node("Arm/Camera") as Camera3D).make_current()


func _release() -> void:
	for key: StringName in [&"move_forward", &"run", &"use"]:
		Input.action_release(key)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout
