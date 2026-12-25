extends Node
## Open one of the hunt_test_ scenes and press F6. Hunts by itself: does a careful
## hunter come within range and a careless one not, does the wind betray, can
## a wounded animal be found by its trail? hunt_test_near_chamois, _near_hare
## _shots and _trails run one part each, at the same time if you like.

@export var with_shots: bool = true
@export var with_trails: bool = true
@export var approaches: Array[StringName] = [&"chamois", &"hare"]

const TIME_SCALE: float = 2.5
## A shot from here is a good one, metres.
const RANGE: float = 20.0

var _player: Player
var _rig: Node3D
var _yard: HuntYard
var _failures: int = 0


func _ready() -> void:
	var world: Node = (load("res://scenes/dev_world.tscn") as PackedScene).instantiate()
	add_child(world)
	_player = world.get_node("Player")
	_rig = _player.get_node("CameraRig")
	_yard = get_tree().get_first_node_in_group(&"hunt_yard")
	Engine.time_scale = TIME_SCALE
	Engine.physics_ticks_per_second = int(60 * TIME_SCALE)
	Engine.max_physics_steps_per_frame = 30
	await _wait(1.0)
	if with_shots:
		await _test_good_shot()
	if with_trails:
		await _test_trail()
		await _test_bad_shot()
	await _test_approach()
	print("hunt test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


## Along the prints to the end; then the grass that shows the wind.
func _test_trail() -> void:
	for side: int in 2:
		_wind_from_quarry(side)
		await _place(Vector2(63, -74), 0.0)
		var skill: Hunting = _yard.hunt(&"chamois", side)
		var place: Vector3 = _yard.field.quarry.place
		var wild: float = _yard._shape.forest_at(place.x, place.z, 0.0)
		var read: bool = false
		for at: Vector2 in _yard.field.right_way:
			await _go_to(at, 0.6, false, 20.0)
			if at == _yard.field.right_way[2]:
				await _tap(&"interact")
				await _wait(1.0)
				read = _player.rooted and (_player.get_node("Body") as Figure).motion.act == &"kneel"
				await _wait(2.4)
		var far: float = _yard.field.quarry.nearest_to(_player.global_position).at.distance_to(_player.global_position)
		_check("the trail leads near the animals (%d)" % side, far > 25.0 and far < 62.0 and skill.stage == Hunting.Stage.STALK and read and wild < 0.4, "%.0f m, forest %.2f, prints read: %s" % [far, wild, read])
		await _peace()


## Four ways to come: only the careful one arrives.
func _test_approach() -> void:
	for kind: StringName in approaches:
		for how: String in ["careful", "runs", "walks", "with the wind"]:
			# The careful one tries both meadows, the others one each.
			for side: int in ([0, 1] if how == "careful" else [1] if how == "walks" else [0]):
				_wind_from_quarry(side)
				if how == "with the wind":
					Weather.wind_direction_deg += 180.0
					await _wait(0.3)
				var goal: Vector2 = HuntYard.MEADOWS[side]
				var from: Vector2 = goal + (_trail_end(side) - goal).normalized() * 48.0
				await _place(from, 0.0)
				var skill: Hunting = _yard.hunt(kind, side)
				var fled: Array[StringName] = []
				_yard.field.quarry.fled.connect(func(cause: StringName) -> void: fled.append(cause))
				var closest: float = await _come_close(fled, how)
				var good: bool = fled.is_empty() and closest <= RANGE if how == "careful" else not fled.is_empty() and closest > RANGE * (0.6 if kind == &"hare" else 0.9)
				_check("%s, side %d: %s" % [kind, side, how], good, "closest %.0f m, fled: %s" % [closest, fled])
				if is_instance_valid(skill):
					await _peace()


func _come_close(fled: Array[StringName], how: String) -> float:
	var closest: float = INF
	var seconds: float = 0.0
	while fled.is_empty() and seconds < 130.0:
		await get_tree().physics_frame
		seconds += 1.0 / 60.0
		var quarry: Quarry = _yard.field.quarry
		var animal: Animal = quarry.nearest_to(_player.global_position)
		closest = minf(closest, animal.at.distance_to(_player.global_position))
		if closest < RANGE - 1.0:
			break
		_turn_to(animal.at)
		var go: bool = true
		if how == "careful" or how == "with the wind":
			go = quarry.unease() < 0.2 and not quarry.animals.any(func(one: Animal) -> bool: return one.state == ShyBeasts.WATCH and one.look != 0.0)
			_player.sneaking = true
		_press(&"run", how == "runs")
		_press(&"move_forward", go)
	_release()
	return closest


func _test_good_shot() -> void:
	for kind: StringName in HuntField.KINDS:
		var skill: Hunting = await _in_range(kind)
		var quarry: Quarry = _yard.field.quarry
		var clean: Array[bool] = []
		quarry.hit.connect(func(good: bool) -> void: clean.append(good))
		await _shoot_at_heart(quarry)
		if clean != [true]:
			# It may take a step while the bolt flies: once more.
			print("      first shot %.2f m from the heart" % quarry.body.last_miss)
			await _peace()
			skill = await _in_range(kind)
			quarry = _yard.field.quarry
			clean.clear()
			quarry.hit.connect(func(good: bool) -> void: clean.append(good))
			await _shoot_at_heart(quarry)
		_check("a good shot is a clean one (%s)" % kind, clean == [true], "%s, %.2f m from the heart" % [clean, quarry.body.last_miss])
		if clean.is_empty():
			await _peace()
			continue
		await _until(func() -> bool: return quarry.struck.state == Quarry.LIES, 8.0)
		var done: Array[bool] = []
		skill.finished.connect(func(good: bool) -> void: done.append(good))
		await _go_to(Vector2(quarry.struck.at.x, quarry.struck.at.z), 1.7, false, 30.0)
		await _tap(&"interact")
		await _wait(1.6)
		var kneels: bool = _player.rooted and (_player.get_node("Body") as Figure).motion.act == &"kneel"
		await _wait(5.0)
		_check("one kneels down and goes home (%s)" % kind, kneels and done == [true] and _player.skill == null and not _player.rooted, "kneels %s, end %s" % [kneels, done])
		await _peace()


func _test_bad_shot() -> void:
	for kind: StringName in HuntField.KINDS:
		var skill: Hunting = await _in_range(kind)
		var quarry: Quarry = _yard.field.quarry
		quarry.take_shot(false)
		var start: Vector3 = quarry.struck.at
		await _wait(6.0)
		# From sign to sign, never looking at the animal itself.
		var next: int = 0
		var widest: float = 0.0
		var seconds: float = 0.0
		while seconds < 120.0:
			var signs: PackedVector3Array = _yard.field.flight.signs
			if next >= signs.size():
				if quarry.struck.state == Quarry.LIES:
					break
				await _wait(0.5)
				seconds += 0.5
				continue
			if next > 0:
				widest = maxf(widest, signs[next].distance_to(signs[next - 1]))
			await _go_to(Vector2(signs[next].x, signs[next].z), 1.5, true, 12.0)
			next += 1
		var far: float = quarry.struck.at.distance_to(_player.global_position)
		var run: float = quarry.struck.at.distance_to(start)
		_check("a wounded %s can be followed" % kind, quarry.struck.state == Quarry.LIES and far < 10.0 and run > 25.0 and widest < 12.0, "ran %.0f m, last sign %.0f m from it, widest gap %.0f m, %d signs, %d points, stage %d" % [run, far, widest, _yard.field.flight.signs.size(), quarry.trail.size(), skill.stage])
		await _go_to(Vector2(quarry.struck.at.x, quarry.struck.at.z), 1.7, false, 20.0)
		await _tap(&"interact")
		await _wait(7.0)
		_check("and is not left behind (%s)" % kind, _player.skill == null, "")
		await _peace()


# --- Helpers ------------------------------------------------------------------------

func _in_range(kind: StringName) -> Hunting:
	_wind_from_quarry(0)
	await _place(HuntYard.MEADOWS[0] + (_trail_end(0) - HuntYard.MEADOWS[0]).normalized() * 18.0, 0.0)
	_player.sneaking = true
	var skill: Hunting = _yard.hunt(kind, 0)
	await _wait(0.6)
	return skill


func _shoot_at_heart(quarry: Quarry) -> void:
	_turn_to(quarry.body.heart())
	_press(&"use", true)
	await _wait(2.9)
	_press(&"use", false)
	await _wait(0.6)
	for i: int in 2400:
		_aim_at(quarry.body.heart())
		await get_tree().process_frame
		# Only from the side, and only while it stands.
		if i > 40 and quarry.body.animal.state != ShyBeasts.STEP and absf(quarry.body.animal.ahead().dot((quarry.body.animal.at - _player.global_position).normalized())) < 0.75:
			break
	await _tap(&"use")
	await _wait(1.2)


func _aim_at(at: Vector3) -> void:
	for i: int in 3:
		var camera: Camera3D = _rig.get_node("Arm/Camera")
		var now: Vector3 = -camera.global_basis.z
		var wish: Vector3 = (at - camera.global_position).normalized()
		_rig.set("yaw", float(_rig.get("yaw")) + angle_difference(atan2(-now.x, -now.z), atan2(-wish.x, -wish.z)) * 0.6)
		_rig.set("pitch", float(_rig.get("pitch")) + (asin(wish.y) - asin(now.y)) * 0.6)


func _trail_end(side: int) -> Vector2:
	return DevShape.game_trails[1 + side][-1]


## The wind blows from the animals to the end of their trail.
func _wind_from_quarry(side: int) -> void:
	var way: Vector2 = _trail_end(side) - HuntYard.MEADOWS[side]
	Weather.wind_direction_deg = fposmod(rad_to_deg(atan2(way.x, -way.y)), 360.0)
	Weather.wind_override = 3.0


func _turn_to(at: Vector3) -> void:
	var to: Vector3 = at - _player.global_position
	_rig.set("yaw", atan2(-to.x, -to.z))


func _go_to(at: Vector2, close: float, runs: bool, seconds: float) -> void:
	var stuck: float = 0.0
	var aside: float = 0.0
	while seconds > 0.0 and at.distance_to(Vector2(_player.global_position.x, _player.global_position.z)) > close:
		_turn_to(Vector3(at.x, 0, at.y))
		_press(&"run", runs)
		_press(&"move_forward", true)
		# Around a rick or a wall.
		if Vector2(_player.velocity.x, _player.velocity.z).length() < 0.8:
			stuck += 1.0 / 60.0
			aside = 0.7
		aside -= 1.0 / 60.0
		_press(&"move_right", aside > 0.0 and fmod(stuck, 3.0) < 1.5)
		_press(&"move_left", aside > 0.0 and fmod(stuck, 3.0) >= 1.5)
		await get_tree().physics_frame
		seconds -= 1.0 / 60.0
	_release()
	if seconds <= 0.0:
		print("      did not reach %s, stands at %s" % [at, _player.global_position])


func _press(action: StringName, on: bool) -> void:
	if not InputMap.has_action(action):
		return
	if on:
		Input.action_press(action)
	else:
		Input.action_release(action)


func _peace() -> void:
	_release()
	_player.put_away()
	_player.sneaking = false
	await _wait(0.4)


func _place(at: Vector2, yaw_deg: float) -> void:
	_release()
	_player.moves.stop()
	_player.velocity = Vector3.ZERO
	_player.rooted = false
	_player.global_position = TerrainShape.shared().on_ground(at, 0.05)
	_rig.set("yaw", deg_to_rad(yaw_deg))
	_rig.call("snap")
	await _wait(0.4)


func _release() -> void:
	for action: StringName in [&"move_forward", &"move_right", &"move_left", &"run", &"use", &"aim", &"interact"]:
		Input.action_release(action)


func _tap(action: StringName) -> void:
	await get_tree().process_frame
	Input.action_press(action)
	await get_tree().physics_frame
	await get_tree().process_frame
	Input.action_release(action)


func _until(done: Callable, seconds: float) -> void:
	while seconds > 0.0 and not done.call():
		await get_tree().process_frame
		seconds -= get_process_delta_time()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _check(what: String, good: bool, details: String) -> void:
	print("%s  %s   %s" % ["ok  " if good else "FAIL", what, details])
	if not good:
		_failures += 1
