extends Node
## Open tools/moves_look.tscn and press F6. Takes pictures of skis, water,
## boats and saddle in the test world, in a real window.

@export var output_folder: String = "res://docs/screenshots"
## Only these pictures; empty = all.
@export var only: Array[String] = []
@export var hour: float = 11.0

var _player: Player
var _rig: Node3D
var _ground: PracticeGround
var _eye := Camera3D.new()


func _ready() -> void:
	get_window().size = Vector2i(1920, 1080)
	var world: Node = (load("res://scenes/dev_world.tscn") as PackedScene).instantiate()
	add_child(world)
	_player = world.get_node("Player")
	_rig = _player.get_node("CameraRig")
	_ground = world.get_node("World/PracticeGround")
	_eye.fov = 48.0
	_eye.far = 6000.0
	add_child(_eye)
	DayClock.running = false
	DayClock.set_hours(hour)
	await _wait(1.0)
	for id: String in _shots():
		if only.is_empty() or id in only:
			await (_shots()[id] as Callable).call(id)
			_release()
			_player.on_foot()
	get_tree().quit()


func _shots() -> Dictionary:
	return {
		"90_ski_slope": func(id: String) -> void:
			await _skis(Vector2(70, -366), 0.0)
			await _hold([&"move_forward"], 1.2)
			await _save(id),
		"91_ski_run": func(id: String) -> void:
			await _skis(Vector2(70, -345), 6.0)
			await _hold([&"move_forward"], 2.2)
			await _hold([&"move_right"], 0.9)
			await _save(id),
		"91_ski_run_side": func(id: String) -> void:
			await _skis(Vector2(70, -345), 6.0)
			await _hold([&"move_forward"], 2.0)
			await _save(id, Vector3(4.0, 1.0, -1.2)),
		"92_ski_turn": func(id: String) -> void:
			await _skis(Vector2(76, -345), 8.0)
			await _wait(1.0)
			await _hold([&"move_right"], 0.9)
			await _save(id, Vector3(2.2, 1.0, -5.0)),
		"93_ski_telemark": func(id: String) -> void:
			await _skis(Vector2(62, -345), 8.0)
			await _wait(0.8)
			await _hold([&"move_left", &"run"], 1.0)
			await _save(id, Vector3(-3.4, 0.8, -2.8)),
		"94_ski_plough": func(id: String) -> void:
			await _skis(Vector2(70, -345), 7.0)
			await _hold([&"move_back"], 0.7)
			await _save(id, Vector3(1.6, 1.1, -4.0)),
		"95_ski_push": func(id: String) -> void:
			await _skis(Vector2(70, -100), 0.0)
			await _hold([&"move_forward"], 1.75)
			await _save(id, Vector3(3.6, 0.9, -1.0)),
		"96_ski_climb": func(id: String) -> void:
			await _skis(Vector2(70, -180), 0.0, 0.0)
			await _hold([&"move_forward"], 2.6)
			await _save(id, Vector3(2.2, 0.8, 3.4)),
		"97_ski_jump": func(id: String) -> void:
			await _skis(Vector2(81, -300), 9.0)
			await _hold([&"move_forward", &"jump"], 3.0, func() -> bool: return _player.global_position.z > SnowSlope.TOP.y + SnowSlope.KICKER.x - 0.6)
			await _wait(0.32)
			await _save(id, Vector3(4.2, 1.4, -3.4)),
		"98_ski_fall": func(id: String) -> void:
			await _skis(Vector2(70, -320), 7.0)
			await _wait(0.3)
			(_player.other_way as Skiing).fall()
			await _wait(0.5)
			await _save(id, Vector3(3.0, 1.2, -2.4)),
		"98_ski_rest": func(id: String) -> void:
			await _skis(Vector2(70, -320), 7.0)
			await _wait(0.3)
			(_player.other_way as Skiing).fall()
			await _wait(2.4)
			await _save(id, Vector3(3.0, 1.2, -2.4)),
		"100_swim": func(id: String) -> void:
			await _swim(Vector2(200, 66), -90.0)
			await _hold([&"move_forward"], 3.6)
			await _save(id, Vector3(-2.6, 2.3, -2.2), 1.1),
		"101_dive": func(id: String) -> void:
			await _dive(Vector2(196, 62), -80.0, 0.0, -0.35)
			await _hold([&"move_forward"], 2.6)
			await _save(id),
		"102_dive_wreck": func(id: String) -> void:
			await _dive(Vector2(203.0, 53.5), -150.0, 2.0, -0.35)
			await _hold([&"move_forward"], 2.2)
			await _save(id),
		"103_dive_side": func(id: String) -> void:
			await _dive(Vector2(203, 60), 0.0, 2.2, -0.2)
			await _hold([&"move_forward"], 2.75)
			await _save(id, Vector3(2.6, 0.3, -1.2), 0.3),
		"104_dive_up": func(id: String) -> void:
			await _dive(Vector2(208, 56), 60.0, 3.6, 0.5)
			await _hold([&"jump"], 1.2)
			await _save(id, Vector3(1.6, -1.3, 1.9), 0.9),
		"105_dive_hold": func(id: String) -> void:
			await _dive(Vector2(197, 57), -90.0, 1.7, -0.3)
			await _hold([&"use", &"move_forward"], 2.4)
			await _save(id, Vector3(2.0, 0.5, -1.4), 0.3),
		"106_dive_cup": func(id: String) -> void:
			await _dive(Vector2(205.2, 48.6), -140.0, 3.2, -0.45)
			await _hold([&"move_forward"], 0.6)
			await _save(id),
		"107_lake": func(id: String) -> void:
			await _stand(Vector2(172, 66), -100.0)
			await _save(id),
		"110_ship_helm": func(id: String) -> void:
			await _sail(Vector2(230, 90), -75.0, false, &"clear")
			await _hold([&"move_forward"], 4.0)
			await _save(id),
		"111_ship_row": func(id: String) -> void:
			await _sail(Vector2(235, 80), -75.0, false, &"clear")
			await _hold([&"move_forward"], 3.7)
			await _save(id, Vector3(6.5, 1.6, -9.0), 0.2),
		"112_ship_sail": func(id: String) -> void:
			Weather.wind_override = 8.0
			await _sail(Vector2(225, 85), -85.0, true, &"fair")
			await _wait(5.0)
			await _save(id, Vector3(-11.0, 1.2, -13.0), 1.6),
		"113_ship_sail_helm": func(id: String) -> void:
			Weather.wind_override = 8.0
			await _sail(Vector2(225, 85), -85.0, true, &"fair")
			await _hold([&"move_right"], 4.0)
			await _save(id),
		"114_ship_storm": func(id: String) -> void:
			Weather.wind_override = 14.0
			await _sail(Vector2(260, 85), -60.0, true, &"thunderstorm")
			await _wait(2.5)
			await _save(id, Vector3(9.5, 0.6, -10.0), 1.4)
			Weather.jump_to(&"clear")
			Weather.wind_override = -1.0,
		"115_ship_steersman": func(id: String) -> void:
			await _sail(Vector2(230, 90), -75.0, false, &"clear")
			await _hold([&"move_forward", &"move_left"], 2.5)
			await _save(id, Vector3(2.0, 0.7, -2.4), 0.8),
		"116_ship_jetty": func(id: String) -> void:
			await _stand(Vector2(LakeYard.JETTY.x + 1.0, LakeYard.JETTY.y), -90.0)
			_player.global_position.y = LakeBay.LEVEL + 0.6
			await _wait(0.6)
			await _save(id, Vector3(-9.0, 2.6, -9.5), 0.9),
		"120_horse": func(id: String) -> void:
			var horse: Horse = _ground.find_children("*", "Horse", true, false)[0]
			var beside: Vector3 = horse.global_transform * Vector3(-2.2, 0, 1.5)
			await _stand(Vector2(beside.x, beside.z), rad_to_deg(horse.rotation.y) - 40.0)
			await _save(id, Vector3(-1.2, 1.7, 3.6), 1.0),
		"121_horse_mount": func(id: String) -> void:
			await _ride(Vector2(-60, 125), 60.0, 0.0, false)
			await _wait(0.75)
			await _save(id, Vector3(-2.6, 1.0, 2.2), 0.8),
		"122_horse_walk": func(id: String) -> void:
			await _ride(Vector2(-60, 125), 60.0, 1.6)
			await _hold([&"move_forward"], 0.9)
			await _save(id, Vector3(3.6, 0.9, -1.6), 0.9),
		"123_horse_trot": func(id: String) -> void:
			await _ride(Vector2(-60, 125), 60.0, 3.4)
			await _hold([&"move_forward"], 2.2)
			await _save(id, Vector3(4.2, 0.6, -0.4), 0.8),
		"124_horse_gallop": func(id: String) -> void:
			await _ride(Vector2(-50, 135), 60.0, 9.5)
			await _hold([&"move_forward", &"run"], 2.3)
			await _save(id, Vector3(4.4, 0.4, -2.6), 0.8),
		"125_horse_behind": func(id: String) -> void:
			await _ride(Vector2(-50, 135), 60.0, 9.5)
			await _hold([&"move_forward", &"run"], 2.6)
			await _save(id),
		"126_horse_jump": func(id: String) -> void:
			var at: Vector2 = RideYard.PLACE + (RideYard.JUMPS[1][0] as Vector2)
			var turn: float = deg_to_rad(RideYard.JUMPS[1][1])
			var horse: Horse = await _ride(at + Vector2(sin(turn), cos(turn)) * 14.0, RideYard.JUMPS[1][1], 6.0)
			_hold([&"move_forward", &"run"], 5.0)
			var left: float = 5.0
			while left > 0.0 and not (horse.flying and horse.velocity.y < 1.6):
				await get_tree().physics_frame
				left -= get_physics_process_delta_time()
				if Vector2(horse.global_position.x, horse.global_position.z).distance_to(at) < 5.0 and not horse.flying:
					horse.ask_jump()
			await _save(id, Vector3(4.6, 0.3, -2.4), 0.9),
		"127_horse_rider": func(id: String) -> void:
			await _ride(Vector2(-60, 125), 60.0, 0.0)
			await _save(id, Vector3(1.7, 1.0, -2.3), 1.0),
	}


## In the saddle, already moving; sits = false: just getting on.
func _ride(at: Vector2, yaw_deg: float, speed: float, sits: bool = true) -> Horse:
	if Season.current != &"summer":
		Season.use(&"summer")
	Weather.jump_to(&"clear")
	var horse: Horse = _ground.find_children("*", "Horse", true, false)[0]
	await _stand(at, yaw_deg)
	horse.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_deg)), TerrainShape.shared().on_ground(at, 0.05))
	_player.global_position = horse.global_transform * Vector3(-0.95, 0.1, 0.1)
	_player.go_by(Riding.new(horse))
	if sits:
		await _wait(1.8)
		(_player.other_way as Riding).rest(speed)
		_rig.call("snap")
	return horse


func _swim(at: Vector2, yaw_deg: float) -> void:
	if Season.current != &"summer":
		Season.use(&"summer")
	await _stand(at, yaw_deg)
	_player.global_position.y = TerrainShape.shared().water_level_at(at.x, at.y) - 1.4
	_rig.call("snap")
	await _wait(0.8)


func _sail(at: Vector2, yaw_deg: float, under_sail: bool, weather: StringName) -> void:
	Season.use(&"summer")
	Weather.jump_to(weather)
	var ship: Nauen = _ground.find_children("*", "Nauen", true, false)[0]
	await _stand(at, yaw_deg)
	ship.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_deg)), Vector3(at.x, LakeBay.LEVEL, at.y))
	ship.velocity = -ship.global_basis.z * 1.8
	ship.sail.hoisted = 1.0 if under_sail else 0.0
	ship.sail.wanted = ship.sail.hoisted
	_player.go_by(Helm.new(ship))
	_rig.call("snap")
	await _wait(1.5)


## deep: metres of water above the diver's origin.
func _dive(at: Vector2, yaw_deg: float, deep: float, pitch: float) -> void:
	await _swim(at, yaw_deg)
	_player.go_by(Diving.new())
	if deep > 0.0:
		_player.global_position.y = maxf(TerrainShape.shared().water_level_at(at.x, at.y) - deep, TerrainShape.shared().height_at(at.x, at.y) + 0.3)
	_rig.set("pitch", pitch)
	await _wait(0.8)


func _skis(at: Vector2, speed: float, yaw_deg: float = 180.0) -> void:
	if Season.current != &"winter":
		Season.use(&"winter")
	await _stand(at, yaw_deg)
	var skis := Skiing.new()
	_player.go_by(skis)
	_player.velocity = OtherWay.heading(skis.yaw) * speed
	if speed > 0.0:
		await get_tree().physics_frame


func _stand(at: Vector2, yaw_deg: float) -> void:
	_player.on_foot()
	_player.put_away()
	_player.moves.stop()
	_player.velocity = Vector3.ZERO
	_player.global_position = TerrainShape.shared().on_ground(at, 0.05)
	_player.get_node("Body").rotation.y = deg_to_rad(yaw_deg)
	_rig.set("yaw", deg_to_rad(yaw_deg))
	_rig.set("pitch", -0.12)
	_rig.call("snap")
	await _wait(0.5)


func _hold(actions: Array[StringName], seconds: float, until := Callable()) -> void:
	_release()
	for action: StringName in actions:
		Input.action_press(action)
	var left: float = seconds
	while left > 0.0 and not (until.is_valid() and until.call()):
		await get_tree().physics_frame
		left -= get_physics_process_delta_time()
	if until.is_valid():
		_release()


## from: place of the camera, seen from the player's direction (right, up, back); zero = the game's own.
func _save(id: String, from := Vector3.ZERO, look_up: float = 0.75) -> void:
	if from != Vector3.ZERO:
		var turn := Basis(Vector3.UP, (_player.get_node("Body") as Node3D).global_rotation.y)
		var at: Vector3 = _player.global_position
		_eye.global_position = at + turn * from
		_eye.global_position.y = maxf(_eye.global_position.y, TerrainShape.shared().height_at(_eye.global_position.x, _eye.global_position.z) + 0.5) if from.y > 0.0 else _eye.global_position.y
		_eye.look_at(at + Vector3.UP * look_up)
		_eye.make_current()
	get_tree().paused = true
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var path: String = output_folder.path_join(id + ".png")
	print(path, "  ", "OK" if get_viewport().get_texture().get_image().save_png(path) == OK else "FAILED")
	get_tree().paused = false
	(_rig.get_node("Arm/Camera") as Camera3D).make_current()


func _release() -> void:
	for action: StringName in [&"move_forward", &"move_back", &"move_left", &"move_right", &"run", &"jump", &"sneak", &"use", &"aim", &"interact"]:
		Input.action_release(action)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout
