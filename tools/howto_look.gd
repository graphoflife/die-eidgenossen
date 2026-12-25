extends Node
## Open tools/howto_look.tscn and press F6. Takes the moving pictures of the
## cards "How it works" for swimming, riding and jumping into assets/howto/.
## The window must be visible.

@export var output_folder: String = "res://assets/howto"
@export var pictures: int = 8
@export var per_second: float = 8.0
@export var quality: float = 0.72

var _player: Player
var _rig: Node3D
var _eye := Camera3D.new()
var _from: Vector3
var _shape: TerrainShape


func _ready() -> void:
	get_window().size = Vector2i(1280, 720)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_folder))
	var world: Node = (load("res://scenes/dev_world.tscn") as PackedScene).instantiate()
	add_child(world)
	_player = world.get_node("Player")
	_rig = _player.get_node("CameraRig")
	_shape = TerrainShape.shared()
	_eye.fov = 46.0
	_eye.far = 6000.0
	add_child(_eye)
	Season.use(&"summer")
	Weather.jump_to(&"clear")
	DayClock.running = false
	DayClock.set_hours(10.5)
	await _wait(1.5)
	await _riding()
	await _jumping()
	await _swimming()
	get_tree().quit()


func _process(_delta: float) -> void:
	if _from == Vector3.ZERO:
		return
	_eye.global_position = _player.global_position + _from
	_eye.look_at(_player.global_position + Vector3.UP * 0.9)


func _riding() -> void:
	var jump: Array = RideYard.JUMPS[1]
	var turn: float = deg_to_rad(jump[1])
	var at: Vector2 = RideYard.PLACE + (jump[0] as Vector2) + Vector2(sin(turn), cos(turn)) * 14.0
	var own := OwnHorse.of(_player)
	_player.put_at(_shape.on_ground(at, 0.1), turn)
	await _wait(0.4)
	own.call_it()
	own.horse.global_transform = Transform3D(Basis(Vector3.UP, turn), _shape.on_ground(at, 0.05))
	own.mount()
	_look(turn, Vector3(6.5, 1.4, -1.6))
	await _wait(0.8)
	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	var goal: Vector3 = _shape.on_ground(RideYard.PLACE + (jump[0] as Vector2))
	while own.horse.global_position.distance_to(goal) > 5.0:
		await get_tree().physics_frame
	await _series("riding")
	_release()
	_player.on_foot()


func _jumping() -> void:
	var block := StaticBody3D.new()
	BuildingParts.add_box(block, Vector3(0, 0.9, 0), Vector3(4, 1.8, 4))
	var sketch := MeshSketch.new()
	sketch.box(Vector3(0, 0.9, 0), Vector3(4, 1.8, 4), BuildingParts.OLD_LOG)
	BuildingParts.add_mesh(block, sketch)
	add_child(block)
	block.global_position = _shape.on_ground(Vector2(-60, 122))
	_player.put_at(_shape.on_ground(Vector2(-60, 128), 0.05), 0.0)
	_look(0.0, Vector3(5.0, 1.8, 1.6))
	await _wait(0.6)
	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	await _wait(0.35)
	_series("jumping")
	await _wait(0.12)
	Input.action_press(&"jump")
	await _wait(1.6)
	_release()
	block.queue_free()


func _swimming() -> void:
	_player.put_at(Vector3(212, LakeBay.LEVEL - 1.8, 72), -2.2)
	_look(-2.2, Vector3(4.4, 1.3, -0.6))
	await _wait(0.8)
	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	await _wait(0.5)
	Input.action_press(&"jump")
	Input.action_press(&"roll")
	await _wait(0.08)
	await _series("swimming")
	_release()


func _look(yaw: float, from: Vector3) -> void:
	_from = Basis(Vector3.UP, yaw) * from
	_rig.set("yaw", yaw)
	_rig.set("pitch", 0.0)
	_rig.call("snap")
	_eye.make_current()


func _series(id: String) -> void:
	var made: Array[Image] = []
	for i: int in pictures:
		await RenderingServer.frame_post_draw
		made.append(get_viewport().get_texture().get_image())
		await _wait(1.0 / per_second)
	for i: int in made.size():
		made[i].resize(960, 540, Image.INTERPOLATE_LANCZOS)
		made[i].save_webp(output_folder.path_join("%s_%d.webp" % [id, i + 1]), true, quality)
	print("saved ", id)


func _release() -> void:
	for key: StringName in [&"move_forward", &"run", &"jump", &"roll"]:
		Input.action_release(key)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false, true).timeout
