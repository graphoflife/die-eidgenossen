extends Node
## Open tools/skills_look.tscn and press F6. Takes pictures of the test world
## and of every skill in use, in a real window.

@export var output_folder: String = "res://docs/screenshots"
## Only these pictures; empty = all.
@export var only: Array[String] = []
@export var settle_seconds: float = 0.8

var _player: Player
var _rig: Node3D
var _ground: PracticeGround


func _ready() -> void:
	get_window().size = Vector2i(1920, 1080)
	var world: Node = (load("res://scenes/dev_world.tscn") as PackedScene).instantiate()
	add_child(world)
	_player = world.get_node("Player")
	_rig = _player.get_node("CameraRig")
	_ground = world.get_node("World/PracticeGround")
	DayClock.running = false
	await _wait(1.5)
	await _shot("80_practice_ground", Vector2(4, 22), 28.0, -6.0, func() -> void: pass)
	await _shot("81_moves_yard", Vector2(-30, 4), 0.0, -8.0, func() -> void: pass)
	await _shot("82_fishing", Vector2(60, 17), 0.0, -12.0, _fish)
	await _shot("83_herbs", Vector2(-14, 31.4), 180.0, -28.0, func() -> void:
		_ground.call("_forage")
		await _press(&"interact", 0.1))
	await _shot("84_fencing", Vector2(-13, 14.8), 20.0, -8.0, func() -> void:
		var yard: FightYard = get_tree().get_first_node_in_group(&"fight_yard")
		yard.fence([yard.master]))
	await _shot("85_bow", Vector2(15, -14), 0.0, 1.0, func() -> void:
		_ground.call("_shoot", false)
		await _press(&"use", 1.0, false))
	await _shot("86_crossbow", Vector2(20, -14), 0.0, 1.0, func() -> void:
		_ground.call("_shoot", true)
		await _press(&"use", 2.9)
		await _press(&"aim", 0.6, false))
	await _shot("87_smithing", Vector2(18.5, 12.5), -60.0, -16.0, _forge)
	await _shot("88_drinking", Vector2(5.5, 29.6), 0.0, -8.0, func() -> void:
		(_player.get_node("Influence") as Influence).drunk = 0.9
		_ground.call("_drink", &"wine")
		await _wait(0.2))
	get_tree().quit()


func _fish() -> void:
	_player.global_position = Vector3(60, DevShape.POND_LEVEL + 0.5, 10.6)
	_player.moves.stop()
	_player.take_up(Fishing.new())
	await _wait(0.3)
	await _press(&"use", 0.9)
	await _wait(1.6)


func _forge() -> void:
	(_ground.stations[&"smithing"] as Station).used.emit()
	var skill := _player.skill as Smithing
	skill.heat = 1100.0
	skill.shape_done = 0.5
	await _press(&"interact", 0.1)
	await _wait(0.8)
	await _press(&"use", 0.05)
	skill.heat = 1080.0


func _shot(id: String, at: Vector2, yaw_deg: float, pitch_deg: float, act: Callable) -> void:
	if not only.is_empty() and id not in only:
		return
	_player.put_away()
	_player.moves.stop()
	_player.velocity = Vector3.ZERO
	_player.global_position = TerrainShape.shared().on_ground(at, 0.05)
	_player.get_node("Body").rotation.y = deg_to_rad(yaw_deg)
	_rig.set("yaw", deg_to_rad(yaw_deg))
	_rig.set("pitch", deg_to_rad(pitch_deg))
	_rig.call("snap")
	await _wait(0.4)
	await act.call()
	_rig.set("pitch", deg_to_rad(pitch_deg))
	await _wait(settle_seconds if id != "87_smithing" and id != "88_drinking" else 0.12)
	await RenderingServer.frame_post_draw
	var path: String = output_folder.path_join(id + ".png")
	print(path, "  ", "OK" if get_viewport().get_texture().get_image().save_png(path) == OK else "FAILED")
	for action: StringName in [&"use", &"aim", &"interact"]:
		Input.action_release(action)


func _press(action: StringName, seconds: float, let_go: bool = true) -> void:
	await get_tree().process_frame
	Input.action_press(action)
	await _wait(seconds)
	if let_go:
		Input.action_release(action)
		await get_tree().process_frame


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
