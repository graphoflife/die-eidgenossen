extends Node
## Open tools/fight_look.tscn and press F6. Pictures of fights and of the hunt
## in the test world, in a real window.

@export var output_folder: String = "res://docs/screenshots"
## Only these pictures; empty = all.
@export var only: Array[String] = []

var _player: Player
var _rig: Node3D
var _yard: FightYard
var _camera := Camera3D.new()


func _ready() -> void:
	get_window().size = Vector2i(1920, 1080)
	var world: Node = (load("res://scenes/dev_world.tscn") as PackedScene).instantiate()
	add_child(world)
	_player = world.get_node("Player")
	_rig = _player.get_node("CameraRig")
	_yard = get_tree().get_first_node_in_group(&"fight_yard")
	_camera.fov = 45.0
	add_child(_camera)
	DayClock.running = false
	await _wait(1.5)
	await _hunts()
	for list: Array in [_fights(), _people()]:
		for shot: Array in list:
			if only.is_empty() or shot[0] in only:
				await _shoot(shot)
	get_tree().quit()


## Name, weapon, opponents, side, moment of the opponent's (o) or own (p) blow, own camera or from beside.
func _fights() -> Array[Array]:
	var y: FightYard = _yard
	const S := FightWeapon.Kind.LONG_SWORD
	const B := FightWeapon.Kind.SWORD_BUCKLER
	const H := FightWeapon.Kind.HALBERD
	const D := FightWeapon.Kind.DAGGER
	return [
		["f_master_above", S, [y.master], SwordPlay.Cut.ABOVE, "o_show", true], ["f_master_right", S, [y.master], SwordPlay.Cut.RIGHT, "o_show", true],
		["f_master_left", S, [y.master], SwordPlay.Cut.LEFT, "o_show", true], ["f_master_thrust", S, [y.master], SwordPlay.Cut.THRUST, "o_show", true],
		["f_hit", S, [y.master], SwordPlay.Cut.RIGHT, "p_hit", false], ["f_parry", S, [y.master], SwordPlay.Cut.RIGHT, "o_parry", false],
		["f_buckler_guard", B, [y.youth], SwordPlay.Cut.LEFT, "o_parry", false], ["f_buckler_view", B, [y.youth], SwordPlay.Cut.ABOVE, "o_show", true],
		["f_halberd_above", H, [y.halberdier], SwordPlay.Cut.ABOVE, "o_show", false], ["f_halberd_right", S, [y.halberdier], SwordPlay.Cut.RIGHT, "o_show", false],
		["f_halberd_left", S, [y.halberdier], SwordPlay.Cut.LEFT, "o_show", false], ["f_halberd_thrust", S, [y.halberdier], SwordPlay.Cut.THRUST, "o_show", false],
		["f_halberd_met", H, [y.halberdier], SwordPlay.Cut.ABOVE, "o_parry", false], ["f_halberd_own", H, [y.halberdier], SwordPlay.Cut.THRUST, "p_hit", false],
		["f_two", S, [y.youth, y.friend], SwordPlay.Cut.RIGHT, "o_show", true], ["f_dagger", D, [y.friend], SwordPlay.Cut.RIGHT, "p_hit", false],
		["f_roll", S, [y.halberdier], SwordPlay.Cut.ABOVE, "roll", false], ["f_step", S, [y.master], SwordPlay.Cut.ABOVE, "step", false],
		["f_lost", S, [y.halberdier], SwordPlay.Cut.ABOVE, "lost", false], ["f_won", S, [y.master], SwordPlay.Cut.ABOVE, "won", false],
	]


func _people() -> Array[Array]:
	return [["f_yard", FightWeapon.Kind.LONG_SWORD, [], SwordPlay.Cut.ABOVE, "yard", true], ["f_rack", FightWeapon.Kind.LONG_SWORD, [], SwordPlay.Cut.ABOVE, "rack", true]]


## The hunt from the hunter's own camera, wind from the animals.
func _hunts() -> void:
	const NAMES: Array[String] = ["h_yard", "h_trail", "h_read", "h_grass", "h_stalk", "h_watch", "h_aim", "h_signs", "h_kneel", "h_near"]
	if not only.is_empty() and not only.any(func(id: String) -> bool: return id in NAMES):
		return
	var yard: HuntYard = get_tree().get_first_node_in_group(&"hunt_yard")
	Weather.wind_direction_deg = 107.0
	Weather.wind_override = 3.0
	var early: bool = only.is_empty() or only.any(func(id: String) -> bool: return id in NAMES.slice(0, 6))
	if not early:
		await _late_hunts(yard)
		return
	await _stand_at(Vector2(60, -64), 0.05, -0.10)
	await _wait(1.0)
	await _picture("h_yard")
	yard.hunt(&"chamois", 0)
	var field: HuntField = yard.field
	await _stand_at(Vector2(72.4, -91), -0.7, -0.40)
	await _wait(1.0)
	await _picture("h_trail")
	await _tap(&"interact")
	await _wait(1.2)
	await _picture("h_read")
	await _wait(3.0)
	await _stand_at(Vector2(56, -121), 1.3, -0.10)
	await _wait(0.8)
	(_player.skill as Hunting).throw_grass()
	await _wait(1.1)
	await _picture("h_grass")
	await _stand_at(Vector2(40, -127), 0.0, -0.08)
	_look_at_animal(field)
	_player.sneaking = true
	await _wait(1.5)
	await _picture("h_stalk")
	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	_player.sneaking = false
	await _until(func() -> bool: return field.quarry.unease() > 0.5)
	Input.action_release(&"run")
	Input.action_release(&"move_forward")
	await _wait(0.35)
	await _picture("h_watch")
	await _late_hunts(yard)


func _late_hunts(yard: HuntYard) -> void:
	const LATE: Array[String] = ["h_aim", "h_signs", "h_near", "h_kneel"]
	if not only.is_empty() and not only.any(func(id: String) -> bool: return id in LATE):
		return
	var field: HuntField = yard.field
	yard.hunt(&"chamois", 0)
	await _stand_at(Vector2(35, -128), 0.0, -0.08)
	_player.sneaking = true
	_look_at_animal(field)
	Input.action_press(&"use")
	await _wait(2.9)
	Input.action_release(&"use")
	Input.action_press(&"aim")
	await _wait(1.0)
	_look_at_animal(field)
	await _wait(0.2)
	await _picture("h_aim")
	Input.action_release(&"aim")
	_player.sneaking = false
	field.quarry.take_shot(false)
	await _wait(24.0)
	if field.flight.signs.size() > 3:
		var at: Vector3 = field.flight.signs[2]
		var next: Vector3 = field.flight.signs[3]
		var way := Vector2(next.x - at.x, next.z - at.z).normalized()
		await _stand_at(Vector2(at.x, at.z) - way * 1.5, atan2(-way.x, -way.y), -0.22)
		await _wait(0.8)
		await _picture("h_signs")
	await _until(func() -> bool: return field.quarry.struck.state == Quarry.LIES)
	await _until(func() -> bool: return field.quarry.struck.state == Quarry.LIES)
	var lies: Vector3 = field.quarry.struck.at
	await _stand_at(Vector2(lies.x + 1.3, lies.z + 1.3), 0.78, -0.35)
	await _wait(0.6)
	await _picture("h_near")
	await _tap(&"interact")
	await _wait(1.8)
	await _picture("h_kneel")
	_player.put_away()


## Pressed before the nodes of a frame work, or none of them would notice.
func _tap(action: StringName) -> void:
	await get_tree().process_frame
	Input.action_press(action)
	await get_tree().process_frame
	await get_tree().process_frame
	Input.action_release(action)


func _picture(id: String) -> void:
	if only.is_empty() or id in only:
		await _save(id)


func _look_at_animal(field: HuntField) -> void:
	var to: Vector3 = field.quarry.nearest_to(_player.global_position).at - _player.global_position
	_rig.set("yaw", atan2(-to.x, -to.z))


func _stand_at(at: Vector2, yaw: float, pitch: float) -> void:
	_player.velocity = Vector3.ZERO
	_player.global_position = TerrainShape.shared().on_ground(at, 0.05)
	_rig.set("yaw", yaw)
	_rig.set("pitch", pitch)
	_rig.call("snap")
	await _wait(0.1)


func _shoot(shot: Array) -> void:
	_player.put_away()
	_player.moves.stop()
	_player.rooted = false
	_player.velocity = Vector3.ZERO
	_player.global_position = TerrainShape.shared().on_ground(Vector2(-13, 11.5), 0.05)
	_rig.set("yaw", 0.0)
	_rig.set("pitch", -0.14)
	_rig.call("snap")
	(_player.get_node("Survival") as Survival).stamina = 1.0
	var how: String = shot[4]
	(_rig.get_node("Arm/Camera") as Camera3D).current = true
	if how == "yard" or how == "rack":
		if how == "yard":
			_player.global_position = TerrainShape.shared().on_ground(Vector2(-10, 24), 0.05)
			_rig.set("yaw", 0.15)
		else:
			_player.global_position = TerrainShape.shared().on_ground(Vector2(-6.6, 13.2), 0.05)
			_rig.set("yaw", -1.35)
		await _wait(1.4)
		await _save(shot[0])
		return
	var against: Array[Opponent] = []
	against.assign(shot[2])
	_yard.chosen = shot[1]
	for i: int in against.size():
		against[i]._to(Opponent.State.REST)
		against[i].figure.stand()
		against[i].global_position = _player.global_position + Vector3(-1.4 + 2.6 * i if against.size() > 1 else 0.0, 0, -2.1 if against.size() < 2 or i == 0 else -3.0)
	var skill: Fencing = _yard.fence(against)
	var one: Opponent = against[0]
	for other: Opponent in against:
		other.mind._next = 99.0
		other.mind.temper = FightTemper.master()
		other.mind.temper.guards = -2.0
		other.mind.temper.steps_back = 0.0
		other.mind.temper.distance = 0.92
	await _wait(1.0)
	if not shot[5]:
		_look_from_beside(one)
	var side: SwordPlay.Cut = shot[3]
	if how.begins_with("o_") or how in ["roll", "step"]:
		one.mind.temper.warning = 0.8
		one.mind._next = -1.0
		one.mind.temper.feints = 0.0
		one.mind.temper.heavy = 0.0
		await _until(func() -> bool: return one.mind.act == FightMind.Act.SHOW)
		one.mind._real = side
		one.mind._side = side
		one.mind.threat = side
		if how == "o_show":
			await _wait(0.72)
		else:
			skill.play.side = SwordPlay.against(side)
			await _until(func() -> bool: return one.me.play.striking())
			if how == "o_parry":
				Input.action_press(&"aim")
				await _until(func() -> bool: return one.me.play.met or one.me.play.shock > 0.0)
			else:
				Input.action_press(&"move_right")
				Input.action_press(&"roll" if how == "roll" else &"jump")
				await _wait(0.24 if how == "roll" else 0.14)
	elif how == "p_hit":
		skill.play.side = side
		await get_tree().process_frame
		Input.action_press(&"use")
		await get_tree().process_frame
		await get_tree().process_frame
		Input.action_release(&"use")
		await _until(func() -> bool: return skill.play.met)
	elif how == "lost":
		skill.me.hits_left = 1
		one.mind._next = -1.0
		await _until(func() -> bool: return skill._down_for > 1.3)
		_look_from_beside(one)
	elif how == "won":
		one.me.hits_left = 1
		Input.action_press(&"use")
		await _wait(0.1)
		Input.action_release(&"use")
		await _wait(1.7)
		_look_from_beside(one)
	await _save(shot[0])
	for action: StringName in [&"use", &"aim", &"move_right", &"roll", &"jump"]:
		Input.action_release(action)


func _look_from_beside(one: Opponent) -> void:
	var a: Vector3 = _player.global_position
	var b: Vector3 = one.global_position
	var aside: Vector3 = (b - a).cross(Vector3.UP).normalized()
	_camera.look_at_from_position((a + b) * 0.5 - aside * 4.3 + Vector3.UP * 1.5 + (a - b).normalized() * 1.2, (a + b) * 0.5 + Vector3.UP * 1.0)
	_camera.current = true


func _save(id: String) -> void:
	await RenderingServer.frame_post_draw
	var path: String = output_folder.path_join(id + ".png")
	print(path, "  ", "OK" if get_viewport().get_texture().get_image().save_png(path) == OK else "FAILED")


func _until(done: Callable) -> void:
	var left: float = 6.0
	while left > 0.0 and not done.call():
		await get_tree().process_frame
		left -= get_process_delta_time()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
