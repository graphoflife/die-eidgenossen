extends Node
## Open one of the skills_test scenes and press F6. The player tries every
## movement and every skill in the test world by itself.
## skills_test_moves, _crafts, _long and _fishing run one part each, at the same time if
## you like. Fights and the hunt have their own: fight_test, hunt_test_shots and so on.

@export var with_moves: bool = true
@export var with_crafts: bool = true
@export var with_long_crafts: bool = true
@export var with_fishing: bool = true

const TIME_SCALE: float = 2.5

var _player: Player
var _rig: Node3D
var _ground: PracticeGround
var _failures: int = 0


func _ready() -> void:
	# Measured against the realistic body; the playful one: foot_test.
	Levels.choose(Player.LEVEL, Levels.Kind.REAL)
	var world: Node = (load("res://scenes/dev_world.tscn") as PackedScene).instantiate()
	add_child(world)
	_player = world.get_node("Player")
	_rig = _player.get_node("CameraRig")
	_ground = world.get_node("World/PracticeGround")
	Engine.time_scale = TIME_SCALE
	Engine.physics_ticks_per_second = int(60 * TIME_SCALE)
	Engine.max_physics_steps_per_frame = 30
	await _wait(1.0)
	if with_moves:
		await _moves()
	if with_crafts:
		await _crafts()
	if with_long_crafts:
		await _long_crafts()
	if with_fishing:
		await _test_fishing()
	print("skills test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _moves() -> void:
	await _test_start_and_stop()
	await _test_roll()
	await _test_vault()
	for i: int in 4:
		await _test_block(i)
	await _test_stairs()
	await _test_gap()
	await _test_sneak()
	await _test_slide()
	await _test_swim()
	await _test_fall()


func _crafts() -> void:
	await _test_drinking()
	await _test_foraging()
	await _test_shooting(false)
	await _test_shooting(true)
	await _test_straw_men()


func _long_crafts() -> void:
	await _test_smithing()


# --- Movement -----------------------------------------------------------------

func _test_start_and_stop() -> void:
	await _place(Vector2(0, 14), 0.0)
	Input.action_press(&"move_forward")
	var needed: float = 0.0
	while _speed() < _player.walk_speed * 0.9 and needed < 3.0:
		await get_tree().physics_frame
		needed += 1.0 / 60.0
	await _wait(0.6)
	var walking: float = _speed()
	Input.action_release(&"move_forward")
	var from: Vector3 = _player.global_position
	await _wait(1.0)
	var slid: float = _player.global_position.distance_to(from)
	_check("starts and stops softly", needed > 0.1 and needed < 0.7 and slid > 0.05 and slid < 0.8 and _speed() < 0.02,
			"%.2f s to %.1f m/s, %.2f m to stop" % [needed, walking, slid])


func _test_roll() -> void:
	await _place(Vector2(0, 14), 0.0)
	Input.action_press(&"move_forward")
	await _wait(0.6)
	var from: Vector3 = _player.global_position
	await _tap(&"roll")
	_check("the roll begins", _player.moves.kind == Moves.Kind.ROLL, "")
	while _player.moves.busy():
		await get_tree().physics_frame
	Input.action_release(&"move_forward")
	var far: float = _player.global_position.distance_to(from)
	_check("the roll goes about three metres", far > 2.2 and far < 4.6, "%.1f m" % far)


func _test_vault() -> void:
	await _place(Vector2(-39.0, -5.0), 0.0)
	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	await _until(func() -> bool: return _player.global_position.z < -7.05, 3.0)
	await _tap(&"jump")
	var kind: Moves.Kind = _player.moves.kind
	await _wait(1.0)
	_release()
	_check("jumps over a wall of 0.8 m", kind == Moves.Kind.VAULT and _player.global_position.z < -8.6 and _above() < 0.2,
			"z %.1f, move %d" % [_player.global_position.z, kind])


func _test_block(i: int) -> void:
	var high: float = [0.9, 1.3, 1.7, 2.1][i]
	await _place(Vector2(-28.0 + i * 5.0, -6.9), 0.0)
	Input.action_press(&"move_forward")
	await _wait(0.5)
	await _tap(&"jump")
	await _wait(0.5)
	_release()
	await _wait(1.2)
	_check("climbs a block of %.1f m" % high, absf(_above() - high) < 0.12, "%.2f m above the ground" % _above())


func _test_stairs() -> void:
	await _place(Vector2(-45.5, -20.0), -90.0)
	Input.action_press(&"move_forward")
	await _until(func() -> bool: return _player.global_position.x > -39.6, 8.0)
	_check("walks up the stairs", _above() > 1.7, "%.2f m up" % _above())
	await _until(func() -> bool: return _player.global_position.x > -33.0, 8.0)
	_release()
	_check("walks along the beam", _above() > 1.7, "%.2f m up at x %.1f" % [_above(), _player.global_position.x])


func _test_gap() -> void:
	await _place(Vector2(-31.9, -20.0), -90.0)
	_player.global_position.y = DevShape.LEVEL + 1.85
	await _wait(0.2)
	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	await _until(func() -> bool: return _player.global_position.x > -30.55, 3.0)
	await _tap(&"jump")
	await _wait(1.4)
	_release()
	_check("jumps across the first gap", _above() > 1.6 or _player.global_position.x > -28.0, "%.2f m up at x %.1f" % [_above(), _player.global_position.x])


func _test_sneak() -> void:
	await _place(Vector2(-14.0, -26.6), 0.0)
	Input.action_press(&"move_forward")
	await _wait(1.6)
	var standing: float = _player.global_position.z
	await _tap(&"sneak")
	await _wait(6.5)
	_release()
	var there: float = _player.global_position.z
	_check("only someone who sneaks gets under the roof", standing > -27.8 and there < -31.0, "standing z %.1f, sneaking z %.1f" % [standing, there])
	if _player.sneaking:
		await _tap(&"sneak")


func _test_slide() -> void:
	await _place(DevShape.HILL + Vector2(0, -3), 0.0)
	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	await _wait(1.3)
	var from: float = _player.global_position.y
	await _tap(&"sneak")
	var kind: Moves.Kind = _player.moves.kind
	var fastest: float = 0.0
	for i: int in 100:
		await get_tree().physics_frame
		fastest = maxf(fastest, _speed())
	_release()
	await _until(func() -> bool: return not _player.moves.busy(), 8.0)
	_check("slides down the steep side", kind == Moves.Kind.SLIDE and from - _player.global_position.y > 4.0 and not _player.moves.busy(),
			"%.1f m down, up to %.1f m/s" % [from - _player.global_position.y, fastest])


func _test_swim() -> void:
	Levels.choose(Swimmer.LEVEL, Levels.Kind.REAL)
	await _place(Vector2(38.5, 0.0), -90.0)
	Input.action_press(&"move_forward")
	await _until(func() -> bool: return _player.moves.kind == Moves.Kind.SWIM, 12.0)
	await _wait(2.0)
	var low: float = DevShape.POND_LEVEL - _player.global_position.y
	_check("swims in deep water", _player.moves.kind == Moves.Kind.SWIM and absf(low - _player.swim_low) < 0.15 and _speed() > 0.5,
			"feet %.2f m below the surface, %.1f m/s" % [low, _speed()])
	await _until(func() -> bool: return not _player.moves.busy() and _player.global_position.x > 70.0, 60.0)
	await _wait(3.0)
	_release()
	_check("walks out on the other side", _player.global_position.x > 78.0 and not _player.moves.busy(), "x %.1f" % _player.global_position.x)
	# From the water up onto the pier.
	_player.global_position = Vector3(60.0, DevShape.POND_LEVEL - 1.3, 7.2)
	_player.velocity = Vector3.ZERO
	_rig.set("yaw", PI)
	Input.action_press(&"move_forward")
	await _wait(3.5)
	await _tap(&"jump")
	await _wait(2.0)
	_release()
	_check("climbs from the water onto the pier", _player.global_position.y > DevShape.POND_LEVEL + 0.3, "%.2f m above the water" % (_player.global_position.y - DevShape.POND_LEVEL))


func _test_fall() -> void:
	await _place(Vector2(0, 14), 0.0)
	_player.global_position.y += 6.0
	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	_player.velocity = Vector3(0, 0, -5)
	await _until(func() -> bool: return _player.moves.busy(), 3.0)
	var kind: Moves.Kind = _player.moves.kind
	_release()
	await _wait(1.0)
	_check("a deep fall with speed ends in a roll", kind == Moves.Kind.ROLL, "move %d" % kind)


# --- Crafts -------------------------------------------------------------------

func _test_drinking() -> void:
	var influence: Influence = _player.get_node("Influence")
	influence.onset_seconds = 2.0
	await _place(Vector2(3.5, 29.5), 0.0)
	for i: int in 4:
		_ground.call("_drink", &"wine")
		await _until(func() -> bool: return _player.skill == null, 5.0)
	await _wait(6.0)
	var drunk: float = influence.drunk
	Input.action_press(&"move_forward")
	_rig.set("yaw", PI)
	var from: Vector3 = _player.global_position
	await _wait(5.0)
	_release()
	var way: Vector3 = _player.global_position - from
	_check("four cups of wine make drunk", drunk > 0.5 and influence.unsteady() > 0.2, "drunk %.2f, unsteady %.2f" % [drunk, influence.unsteady()])
	_check("the straight way becomes a curve", absf(way.x) > 0.15, "%.1f m aside on %.1f m" % [way.x, way.z])
	for i: int in 3:
		_ground.call("_drink", &"water")
		await _until(func() -> bool: return _player.skill == null, 5.0)
	_check("water and bread help", influence.drunk < 0.05, "drunk %.2f" % influence.drunk)


func _test_foraging() -> void:
	var influence: Influence = _player.get_node("Influence")
	_ground.call("_forage")
	var skill := _player.skill as Foraging
	var cut: Array[StringName] = []
	for good: bool in [true, false]:
		var plant: Dictionary = skill.field.filter(func(it: Dictionary) -> bool: return Plants.KINDS[it.kind].good == good)[0]
		var at: Vector3 = (plant.node as Node3D).global_position
		await _place(Vector2(at.x, at.z + 0.7), 0.0)
		await _tap(&"interact")
		await _wait(0.7)
		var seen: StringName = skill.looked_at
		await _tap(&"interact")
		await _wait(0.3)
		await _tap(&"use")
		await _wait(0.8)
		cut.append(seen)
	_check("plants can be looked at and cut", skill.basket == cut and cut.size() == 2, str(skill.basket))
	var wrong: int = skill.judge().y
	_ground.call("_judge_basket")
	await _wait(6.0)
	_check("a wrong plant has consequences", wrong == 1 and influence.total() > 0.2, "%d wrong, felt %.2f" % [wrong, influence.total()])
	influence.sober_up(3.0)
	_player.put_away()


func _test_shooting(crossbow: bool) -> void:
	await _place(Vector2(15.0, -14.0), 0.0)
	_ground.call("_shoot", crossbow)
	var hits: Array[int] = [0, 0]
	for disc: Node in _ground.find_children("*", "AnimatableBody3D", true, false):
		if not disc is TargetDisc:
			continue
		(disc as TargetDisc).hit_ring.connect(func(points: int) -> void:
			hits[0] += 1
			hits[1] += points)
	var camera: Camera3D = _rig.get_node("Arm/Camera")
	var goal := Vector3(15.0, DevShape.LEVEL + 1.40, -28.0)
	for shot: int in 5:
		if crossbow:
			Input.action_press(&"use")
			await _wait(3.0)
			Input.action_release(&"use")
			await _wait(0.3)
		Input.action_press(&"aim")
		if not crossbow:
			Input.action_press(&"use")
		await _wait(1.4)
		for turn: int in 40:
			var to: Vector3 = camera.global_position.direction_to(goal)
			var look: Vector3 = -camera.global_basis.z
			_rig.set("yaw", float(_rig.get("yaw")) + wrapf(atan2(-to.x, -to.z) - atan2(-look.x, -look.z), -PI, PI) * 0.6)
			_rig.set("pitch", float(_rig.get("pitch")) + (asin(to.y) - asin(look.y)) * 0.6)
			await get_tree().process_frame
		if crossbow:
			await _tap(&"use")
		else:
			Input.action_release(&"use")
		await _wait(0.8)
		Input.action_release(&"aim")
	_check("%s hits the target 14 m away" % ("the crossbow" if crossbow else "the bow"), hits[0] >= 4, "%d of 5 shots, %d points" % hits)
	_player.put_away()


func _test_straw_men() -> void:
	var yard: FightYard = _ground.find_children("*", "FightYard", true, false)[0]
	var man: StrawMan = yard.straw_men[0]
	await _place(Vector2(man.global_position.x + 1.5, man.global_position.z), 90.0)
	yard.fence([])
	await _wait(0.3)
	var errors := ErrorCount.new()
	OS.add_logger(errors)
	await _tap(&"use")
	await _wait(1.2)
	OS.remove_logger(errors)
	_check("the sword hits the straw man", man.hits == 1, "%d hits" % man.hits)
	var found: Array[String] = errors.take()
	_check("and the blow is felt to its end, without errors", found.is_empty(), str(found))
	_player.put_away()


func _test_smithing() -> void:
	await _place(Vector2(18.5, 13.0), 0.0)
	(_ground.stations[&"smithing"] as Station).used.emit()
	var skill := _player.skill as Smithing
	var result: Array[float] = []
	skill.finished.connect(func(quality: float) -> void: result.append(quality))
	var seconds: float = 0.0
	while result.is_empty() and seconds < 150.0:
		if skill.spot == Smithing.Spot.FIRE:
			Input.action_press(&"use")
			await _until(func() -> bool: return skill.heat > 1130.0, 20.0)
			Input.action_release(&"use")
			await _tap(&"interact")
		elif skill.shape_done < 1.0:
			if skill.heat < 880.0:
				await _tap(&"interact")
			else:
				if skill.get("_same_side") >= 5:
					await _tap(&"aim")
				await _tap(&"use")
				await _wait(0.5)
				seconds += 0.6
		elif skill.heat < 800.0:
			await _tap(&"interact")
			await _wait(1.5)
		else:
			await _wait(0.2)
		seconds += 0.1
	_release()
	_check("a good knife can be forged", result.size() == 1 and result[0] > 0.7, "quality %s after %.0f s, bent %.2f, cracks %.2f" % [result, seconds, skill.bent, skill.cracks])
	await _wait(5.5)
	_check("the smith is free again", _player.skill == null and not _player.rooted, "")


## Good play lands a fish of every kind; bad play loses it.
func _test_fishing() -> void:
	await _place(Vector2(60.0, 10.6), 0.0)
	_player.global_position.y = DevShape.POND_LEVEL + 0.5
	(_ground.stations[&"fishing"] as Station).used.emit()
	var skill := _player.skill as Fishing
	skill.least_wait = 0.6
	skill.most_wait = 1.2
	_check("a fish can be caught", await _angle(skill, true, 60.0), "%s %.1f kg, states %s" % [skill.catches, skill.kilos, _seen_states.keys()])
	_check("fish show themselves", skill.reading.lies.size() >= 2, "%d" % skill.reading.lies.size())
	# Let it swim, then the same again, hauling all the time.
	await _wait(1.6)
	await _tap(&"use")
	skill.reading.legend_chance = 1.0
	skill.reading.most = 0
	for lie: WaterReading.Lie in skill.reading.lies.duplicate():
		skill.reading.drop(lie)
	var how: Array[String] = []
	skill.lost.connect(func(what: String) -> void: how.append(what))
	var before: int = skill.catches.size()
	skill.bait = FishKind.Bait.MINNOW
	var rounds: int = 0
	while how.is_empty() and rounds < 4:
		rounds += 1
		await _angle(skill, false, 40.0)
		await _wait(1.6)
		if skill.state == Fishing.State.SHOW:
			await _tap(&"use")
	_check("a big fish breaks away from one who only hauls", not how.is_empty(), "%s, caught in between %d" % [how, skill.catches.size() - before])
	_player.put_away()
	_check("the rod is away and the legs are free", _player.skill == null and _player.speed_limit == INF, "")


var _seen_states: Dictionary = {}


## One fish, from the cast to its end. True = landed.
func _angle(skill: Fishing, well: bool, longest: float) -> bool:
	var before: int = skill.catches.size()
	var seconds: float = 0.0
	var fought: bool = false
	while skill.catches.size() == before and seconds < longest:
		await get_tree().process_frame
		seconds += get_process_delta_time()
		_seen_states[skill.state] = true
		match skill.state:
			Fishing.State.READY:
				_release()
				if fought and not well:
					return false
				await _wait(0.2)
				await get_tree().process_frame
				Input.action_press(&"use")
				await _wait(0.8)
				Input.action_release(&"use")
				await _wait(0.2)
			Fishing.State.BITE:
				if not well:
					# Small perch do come in by hauling, so the bad angler always gets a big pike.
					skill.fish_kind = FishKind.all().filter(func(kind: FishKind) -> bool: return kind.id == &"pike")[0]
				await _tap(&"use")
			Fishing.State.FIGHT:
				fought = true
				var mode: FishFight.Mode = skill.fight.mode
				var pull: bool = not well or skill.tension < 0.68 and mode in [FishFight.Mode.REST, FishFight.Mode.DIVE, FishFight.Mode.SHAKE]
				if pull:
					Input.action_press(&"use")
				else:
					Input.action_release(&"use")
				var lean: StringName = &"move_left" if skill.fight.side > 0.0 else &"move_right"
				Input.action_release(&"move_left")
				Input.action_release(&"move_right")
				if well and mode == FishFight.Mode.RUN:
					Input.action_press(lean)
	_release()
	return skill.catches.size() > before


# --- Helpers ------------------------------------------------------------------

func _place(at: Vector2, yaw_deg: float) -> void:
	_release()
	_player.moves.stop()
	_player.velocity = Vector3.ZERO
	_player.rooted = false
	_player.global_position = TerrainShape.shared().on_ground(at, 0.05)
	_rig.set("yaw", deg_to_rad(yaw_deg))
	_rig.set("pitch", -0.05)
	_rig.call("snap")
	await _wait(0.4)


func _release() -> void:
	for action: StringName in [&"move_forward", &"run", &"use", &"aim", &"jump", &"sneak", &"roll", &"interact"]:
		Input.action_release(action)


## The body reads its keys in physics frames, tools read theirs in picture frames.
func _tap(action: StringName) -> void:
	if action in [&"jump", &"roll", &"sneak"]:
		await get_tree().physics_frame
	else:
		await get_tree().process_frame
	Input.action_press(action)
	await get_tree().physics_frame
	await get_tree().process_frame
	Input.action_release(action)
	await get_tree().process_frame


func _speed() -> float:
	return Vector2(_player.velocity.x, _player.velocity.z).length()


func _above() -> float:
	var at: Vector3 = _player.global_position
	return at.y - TerrainShape.shared().height_at(at.x, at.z)


func _until(done: Callable, longest: float) -> void:
	var left: float = longest
	while left > 0.0 and not done.call():
		await get_tree().physics_frame
		left -= 1.0 / 60.0


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _check(what: String, good: bool, details: String) -> void:
	print("%s  %s   %s" % ["ok  " if good else "FAIL", what, details])
	if not good:
		_failures += 1
