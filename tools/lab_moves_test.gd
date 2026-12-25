extends Node
## Open tools/lab_moves_test.tscn and press F6, works headless. Rides and runs
## through the lanes of movement in the lab as a player does.

const FOLDER: String = "res://.godot/lab/"

var _failures: int = 0
var _hall: LabHall
var _has_window: bool = DisplayServer.get_name() != "headless"


func _ready() -> void:
	Options.for_tools = true
	HowTo.at_boards = false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FOLDER))
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	get_tree().change_scene_to_file(Journey.SCENES[&"lab"])
	while get_tree().get_first_node_in_group(&"lab") == null:
		await get_tree().process_frame
	_hall = get_tree().get_first_node_in_group(&"lab")
	await _wait(1.0)
	await _horse()
	await _foot()
	await _swim()
	await _snow()
	print("lab moves test: %d failure(s)" % _failures)
	get_tree().quit(_failures)


func _horse() -> void:
	_hall.go_to(&"horse")
	_hall.choose(&"horse", &"playful")
	await _wait(0.6)
	var lane: LabLane = _hall.lane(&"horse")
	var horse: Horse = lane.get("horse")
	var own := OwnHorse.of(_player())
	_check(own.horse == horse, "the horse of the lane is one's own")
	_check(horse.global_position.distance_to(lane.global_position + Vector3(1.8, 0, -7.5)) < 1.5, "it stands behind the plates: %s" % (horse.global_position - lane.global_position))
	await _picture("horse")
	own.mount()
	await _wait(0.8)
	_check(_player().other_way is Riding, "one gets on")
	horse.global_transform = Transform3D(Basis.IDENTITY, lane.global_position + Vector3(0, 0.05, -10.0))
	_rig().set("yaw", 0.0)
	await _wait(0.2)
	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	var jumps: int = 0
	var flew: bool = false
	var highest: float = 0.0
	var seconds: float = 0.0
	var pictures: Dictionary = {-40.0: "horse_fences", -116.0: "horse_ramp"}
	while horse.global_position.z > -165.0 and seconds < 25.0:
		await get_tree().physics_frame
		seconds += 1.0 / 60.0
		if horse.flying and not flew:
			jumps += 1
		flew = horse.flying
		highest = maxf(highest, horse.global_position.y)
		for z: float in pictures.keys():
			if horse.global_position.z < z:
				await _picture(pictures[z])
				pictures.erase(z)
	_release()
	_check(horse.global_position.z <= -165.0 and jumps >= 5, "gallops through: %.1f s, %d jumps, z %.0f" % [seconds, jumps, horse.global_position.z])
	_check(highest > 4.5 and absf(horse.global_position.y) < 0.6, "over the ramp and its gap: %.1f m high" % highest)
	_hall.put_back(&"horse")
	await _wait(0.3)
	_check(_player().other_way == null and own.horse == lane.get("horse") and own.horse != horse, "put back: a new horse, on foot again")


func _foot() -> void:
	_hall.go_to(&"moves")
	_hall.choose(&"moves", &"acrobat")
	await _wait(0.6)
	var x: float = _hall.lane(&"moves").global_position.x
	# Jump, along the right wall, off it to the left one, up on the high platform.
	_player().put_at(Vector3(x + 0.9, 0.05, -52.0), -0.22)
	_rig().set("yaw", -0.22)
	await _wait(0.4)
	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	await _wait(0.75)
	await _jump()
	await _until(func() -> bool: return _player().acrobat.wall != Vector3.ZERO, 1.5)
	_check(_player().acrobat.wall != Vector3.ZERO, "runs along the wall")
	await _wait(0.45)
	await _picture("moves_wall")
	_rig().set("yaw", 0.12)
	await _jump()
	await _wait(0.3)
	await _jump()
	await _until(func() -> bool: return _player().is_on_floor(), 3.0)
	_check(_player().global_position.y > 2.9, "gets up on the high platform: %.1f m, z %.0f" % [_player().global_position.y, _player().global_position.z])
	_release()
	# The wide gap.
	_player().put_at(Vector3(x, 3.05, -69.6), 0.0)
	_rig().set("yaw", 0.0)
	await _wait(0.5)
	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	await _until(func() -> bool: return _player().global_position.z < -74.4, 2.0)
	await _jump()
	await _wait(0.4)
	Input.action_press(&"jump")
	await _wait(0.5)
	await _picture("moves_gap")
	await _until(func() -> bool: return _player().is_on_floor(), 4.0)
	_check(_player().global_position.y > 2.9 and _player().global_position.z < -83.0, "and over the wide gap: %.1f m, z %.0f" % [_player().global_position.y, _player().global_position.z])
	_release()
	_hall.choose(&"moves", &"quick")


## Bow after bow, a high leap with a turn, and the quick version beside it.
func _swim() -> void:
	_hall.go_to(&"swim")
	await _wait(0.6)
	await _picture("swim_lane")
	var near: Vector3 = _hall.lane(&"swim").global_position + Vector3(-1.3, 0, -8.0)
	_hall.choose(&"swim", &"quick")
	await _into(near + Vector3(-2.0, 3.0, -3.0), 0.0)
	Input.action_press(&"move_forward")
	await _wait(1.6)
	await _picture("swim_a")
	_check(_player().other_way is Swimmer and not _player().other_way is Dolphin, "A is the quick one")
	_release()
	_hall.choose(&"swim", &"dolphin")
	await _into(near + Vector3(1.5, 5.6, -2.0), 0.0)
	var swims := _player().other_way as Dolphin
	_check(swims != null, "B is the dolphin")
	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	var leaps: Array[int] = [0]
	swims.did.connect(func(what: StringName) -> void: leaps[0] += int(what == &"leapt"))
	var highest: float = 0.0
	var fastest: float = 0.0
	var seconds: float = 0.0
	var taken: Dictionary = {}
	while _player().other_way == swims and _player().global_position.z > near.z - 36.0 and seconds < 12.0:
		await get_tree().physics_frame
		seconds += 1.0 / 60.0
		highest = maxf(highest, _player().global_position.y - LabBasin.LEVEL)
		fastest = maxf(fastest, _player().velocity.length())
		if swims.at == Swimmer.At.AIR and swims.air_time > 0.35 and not taken.has(leaps[0]):
			taken[leaps[0]] = true
			await _picture("swim_bow%d" % leaps[0])
		elif swims.at == Swimmer.At.UNDER and swims.surface_above() > 1.2 and leaps[0] == 1 and not taken.has(&"under"):
			taken[&"under"] = true
			await _picture("swim_bow_under")
	_release()
	_check(leaps[0] >= 2 and highest > 1.0 and fastest > 10.0, "bow after bow: %d leaps in %.1f s, %.1f m high, %.1f m/s" % [leaps[0], seconds, highest, fastest])
	# Straight up from the bed.
	await _into(near + Vector3(-1.0, 0.5, -12.0), 0.0)
	swims = _player().other_way as Dolphin
	Input.action_press(&"jump")
	await _until(func() -> bool: return swims.at == Swimmer.At.AIR, 3.0)
	Input.action_release(&"jump")
	await _wait(0.2)
	Input.action_press(&"roll")
	highest = 0.0
	seconds = 0.0
	while swims.at == Swimmer.At.AIR and seconds < 4.0:
		await get_tree().physics_frame
		seconds += 1.0 / 60.0
		highest = maxf(highest, _player().global_position.y - LabBasin.LEVEL)
		if seconds > 0.3 and not taken.has(&"flip"):
			taken[&"flip"] = true
			await _picture("swim_flip")
	Input.action_release(&"roll")
	_check(highest > 3.5 and swims.flips == 1, "high out of the water with a turn: %.1f m" % highest)
	await _wait(0.4)
	# Left alone it comes to rest at the surface; ashore one stands with the hat on.
	await _until(func() -> bool: return swims.at == Swimmer.At.SURFACE, 6.0)
	_check(swims.at == Swimmer.At.SURFACE, "comes to rest at the surface")
	var hat: bool = _player().get_node("Body").motion.has_hat
	await _picture("swim_rest")
	_player().on_foot()
	await get_tree().process_frame
	await get_tree().process_frame
	_check(not hat and _player().get_node("Body").motion.has_hat, "the hat hangs at the back and comes on again")
	_hall.choose(&"swim", &"quick")


func _into(at: Vector3, yaw: float) -> void:
	_player().on_foot()
	_player().put_at(at, yaw)
	_rig().set("yaw", yaw)
	_rig().set("pitch", -0.12)
	await _until(func() -> bool: return _player().other_way is Swimmer, 2.0)


## Down through the gates against the clock, steering like a hand on two keys.
func _snow() -> void:
	_hall.go_to(&"snow")
	await _wait(1.0)
	var lane: LabLane = _hall.lane(&"snow")
	var race: Race = lane.get("_race")
	for way: StringName in [&"alpine", &"sledge"]:
		_hall.choose(&"snow", way)
		await _wait(0.3)
		race.best = INF
		var done: Array = []
		race.finished.connect(func(time: float, missed: int, _best: bool) -> void: done.append_array([time, missed]), CONNECT_ONE_SHOT)
		lane.call("start")
		await _wait(0.4)
		_check(_player().other_way != null and _player().global_position.y > 20.0, "gates: %s begins up there" % way)
		var seconds: float = 0.0
		var shown: bool = false
		while done.is_empty() and seconds < 60.0:
			var at: Vector3 = _player().global_position
			var goal := Vector3(lane.global_position.x, 0, at.z + 25.0)
			for gate: PisteGate in race.gates:
				if gate.global_position.z > at.z + 1.0:
					goal = gate.global_position
					break
			var v: Vector3 = _player().velocity
			var soon: float = clampf((goal.z - at.z) / maxf(v.z, 3.0), 0.5, 2.0)
			# Down is +z, so the right hand points to -x.
			var off: float = (goal.x - at.x) / soon - v.x
			for key: StringName in [&"move_forward", &"move_left", &"move_right"]:
				Input.action_release(key)
			if v.length() < 8.0:
				Input.action_press(&"move_forward")
			if absf(off) > 0.5:
				Input.action_press(&"move_left" if off > 0.0 else &"move_right", clampf(absf(off) * 0.25, 0.25, 1.0))
			await get_tree().physics_frame
			seconds += 1.0 / 60.0
			if not shown and at.z > LabHill.z_of(262.5 if way == &"sledge" else 128.0):
				shown = true
				await _picture("gates_%s" % way)
		_release()
		_check(not done.is_empty() and done[0] > 5.0 and done[0] < 40.0, "gates: %s reaches the finish: %s" % [way, done])
		_check(not done.is_empty() and done[1] == 0, "gates: %s can take every gate" % way)
		_check(done.is_empty() or done[1] > 0 or is_equal_approx(race.best, done[0]), "gates: %s, the best time is kept" % way)


# --- Helpers ----------------------------------------------------------------------

func _player() -> Player:
	return get_tree().get_first_node_in_group(&"player")


func _rig() -> Node3D:
	return _player().get_node(^"CameraRig")


func _jump() -> void:
	Input.action_release(&"jump")
	await get_tree().physics_frame
	Input.action_press(&"jump")
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release(&"jump")


func _release() -> void:
	for key: StringName in [&"move_forward", &"move_left", &"move_right", &"run", &"jump"]:
		Input.action_release(key)


func _until(done: Callable, longest: float) -> void:
	var seconds: float = 0.0
	while not done.call() and seconds < longest:
		await get_tree().physics_frame
		seconds += 1.0 / 60.0


func _wait(seconds: float) -> void:
	for i: int in ceili(seconds * 60.0):
		await get_tree().physics_frame


func _picture(id: String) -> void:
	if not _has_window:
		return
	get_tree().paused = true
	for i: int in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(FOLDER + id + ".png")
	get_tree().paused = false


func _check(good: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if good else "FAIL", what])
	if not good:
		_failures += 1
