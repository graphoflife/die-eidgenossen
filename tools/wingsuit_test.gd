extends Node
## Open tools/wingsuit_test.tscn and press F6, works headless. Flies the wingsuit
## in the lab as a player does; with a window it takes pictures into .godot/lab/.

const FOLDER: String = "res://.godot/lab/"
const KEYS: Array[StringName] = [&"move_forward", &"move_back", &"move_left", &"move_right", &"run", &"jump", &"roll"]
## Only these parts, by name, such as "_crash"; empty = all.
const ONLY: Array[String] = []

var _failures: int = 0
var _hall: LabHall
var _eye := Camera3D.new()
var _heard: Array[StringName] = []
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
	add_child(_eye)
	_eye.fov = 45.0
	await _wait(1.0)
	while _hall.lane(&"wingsuit") == null or not _hall.lane(&"wingsuit").is_inside_tree():
		await get_tree().process_frame
	await _wait(1.0)
	_check(_lane().mountain == null, "the mountain is not built while nobody is near")
	_hall.go_to(&"wingsuit")
	var began: int = Time.get_ticks_msec()
	var worst: int = 0
	while not _lane()._stands and Time.get_ticks_msec() - began < 30000:
		var one: int = Time.get_ticks_msec()
		await get_tree().process_frame
		worst = maxi(worst, Time.get_ticks_msec() - one)
	_check(_lane()._stands, "stands %d ms after one came, longest frame %d ms" % [Time.get_ticks_msec() - began, worst])
	await _wait(0.5)
	await _picture("wing_foot")
	for one: String in ["_top", "_glide", "_hands_off", "_dive", "_roll", "_chute", "_crash", "_wall"]:
		if ONLY.is_empty() or one in ONLY:
			await call(one)
	print("wingsuit test: %d failure(s)" % _failures)
	get_tree().quit(_failures)


func _top() -> void:
	await _up(&"glide")
	_check(_player().is_on_floor() and _player().other_way == null, "stands on the platform")
	await _picture("wing_top")


## Through the rings, steering with the keys only.
func _glide() -> void:
	await _jump(&"glide")
	_check(_suit() != null, "stepping off the edge one flies")
	var race: Race = _lane()._race
	await _pilot(func() -> bool: return _suit() == null or _suit().state != WingSuit.State.FLIES, 40.0, "wing_glide")
	_check(race.missed <= 1 and race.seconds > 5.0, "A: through the rings, missed %d, %.1f s, points %d" % [race.missed, race.seconds, int(_lane()._flight.points)])
	_check(_lane()._flight.points > 40.0, "close to the rock counts")
	_check(_suit() != null and _suit().state == WingSuit.State.HANGS, "the parachute opened by itself")
	await _picture("wing_hangs")
	await _look_from("wing_hangs_side", Vector3(-9, 2, -7), 3.0)
	await _until(func() -> bool: return _suit() == null, 25.0)
	await _wait(0.5)
	_check(_suit() == null and _player().is_on_floor(), "stands on the ground again")


func _hands_off() -> void:
	await _jump(&"glide")
	var least: float = 99.0
	for i: int in 3000:
		if _suit() == null or _suit().state != WingSuit.State.FLIES:
			break
		least = minf(least, _suit().pace)
		await get_tree().physics_frame
	_check(&"crashed" not in _heard and least > 14.0, "A without a hand on the stick: no crash, never under %.0f m/s" % least)
	await _until(func() -> bool: return _suit() == null, 25.0)
	await _wait(0.5)
	_check(_player().is_on_floor(), "and lands")


func _dive() -> void:
	await _jump(&"dive")
	_put(Vector3(0, 420, 60))
	_suit().pace = 25.0
	_hold([&"move_forward"])
	await _wait(2.0)
	var fast: float = _suit().pace
	await _look_from("wing_dive", Vector3(-4, 1, -5))
	await _picture("wing_dive_player")
	var low: float = _player().global_position.y
	_hold([&"move_back"])
	var top: float = low
	for i: int in 240:
		await get_tree().physics_frame
		top = maxf(top, _player().global_position.y)
		low = minf(low, _player().global_position.y)
	_check(fast > 36.0, "B: %.0f km/h after 2 s of diving" % (fast * 3.6))
	_check(top - low > 15.0, "B: pulling up gives back %.0f m" % (top - low))
	_check(_suit() != null and _suit().pace < fast * 0.75, "and costs speed: %.0f km/h" % (_suit().pace * 3.6))
	await _jump(&"dive")
	var race: Race = _lane()._race
	await _pilot(func() -> bool: return _suit() == null or _suit().state != WingSuit.State.FLIES, 40.0, "")
	_check(&"crashed" not in _heard, "B: down the gully in %.1f s, missed %d, points %d" % [race.seconds, race.missed, int(_lane()._flight.points)])


func _roll() -> void:
	await _jump(&"glide")
	_put(Vector3(0, 420, 60))
	await _wait(0.5)
	await _look_from("wing_front", Vector3(0.8, 0.6, -3.4))
	await _look_from("wing_back", Vector3(1.6, 2.6, 2.6))
	await _look_from("wing_below", Vector3(-1.8, -2.2, -1.4))
	await _press(&"roll")
	await _wait(0.2)
	await _look_from("wing_roll", Vector3(1.5, 1.4, 3.6))
	_check(&"rolled" in _heard, "rolls over")
	_hold([&"move_right"])
	await _wait(0.8)
	await _look_from("wing_turn", Vector3(0, 1.4, 4.6))
	await _picture("wing_turn_player")
	var yaw: float = _suit().yaw
	await _wait(0.5)
	_check(angle_difference(yaw, _suit().yaw) < -0.3, "right is right: %.0f degrees in half a second" % rad_to_deg(angle_difference(yaw, _suit().yaw)))


func _chute() -> void:
	await _jump(&"glide")
	_put(Vector3(0, 400, 200))
	await _wait(0.6)
	await _press(&"jump")
	await _wait(0.12)
	await _look_from("wing_opens", Vector3(-8, 2, -7), 3.0)
	_check(_suit().state == WingSuit.State.HANGS, "jump opens the parachute")
	await _wait(1.0)
	_check(_player().velocity.y > -5.0, "sinks with %.1f m/s" % -_player().velocity.y)
	await _look_from("wing_chute", Vector3(-1.5, 1.2, -2.8), 1.2)
	_hold([&"move_left"])
	await _wait(1.0)
	await _picture("wing_chute_turn")


func _crash() -> void:
	for version: StringName in [&"glide", &"dive"]:
		await _jump(version)
		_put(Vector3(0, WingMountain.height(0, 250) + 14.0, 250))
		_suit().yaw = PI * 0.5
		if version == &"glide":
			# It climbs away from every slope by itself; only what stands upright stops it.
			var pillar: Vector3 = WingMountain.NEEDLES[0]
			_put(Vector3(pillar.y, WingMountain.height(WingMountain.bend(pillar.x) + pillar.y, pillar.x) + 12.0, pillar.x - 25.0))
			_player().global_position.x = _lane().position.x + WingMountain.bend(pillar.x) + pillar.y
		_suit().dip = 0.0
		_suit().pace = 32.0
		_hold([&"move_forward"])
		await _until(func() -> bool: return &"crashed" in _heard, 6.0)
		_check(&"crashed" in _heard, "%s: straight into the rock is too much" % version)
		await _wait(0.3)
		await _look_from("wing_tumble", Vector3(-4, 2, 3))
		_hold([])
		var seconds: float = 0.0
		while _suit() != null and seconds < 5.0:
			await get_tree().physics_frame
			seconds += 1.0 / 60.0
		await _wait(0.2)
		_check(seconds < 1.0 and _player().is_on_floor() and _player().global_position.y > 360.0, "back at the top after %.1f s" % (seconds + 0.3))


## A shallow touch only throws one off.
func _wall() -> void:
	await _jump(&"dive")
	_put(Vector3(0, 0, 250))
	var x: float = WingMountain.bend(250) - 8.0
	_player().global_position.x = _lane().position.x + x
	_player().global_position.y = WingMountain.height(x, 250) + 2.0
	_suit().dip = 0.55
	_suit().pace = 24.0
	await _until(func() -> bool: return &"grazed" in _heard or &"crashed" in _heard, 3.0)
	_check(&"crashed" not in _heard, "a graze is no crash (%s)" % ", ".join(_heard))


## Steers for the next ring, or for the middle of the gully.
func _pilot(done: Callable, longest: float, picture: String) -> void:
	var seconds: float = 0.0
	var shots: int = 0
	while not done.call() and seconds < longest:
		var at: Vector3 = _player().global_position
		var goal := Vector3(_lane().position.x, 0, WingMountain.z_of(600))
		for gate: PisteGate in _lane()._race.gates:
			if gate.global_position.z > at.z + 4.0:
				goal = gate.global_position
				break
		var to: Vector3 = goal - at - Vector3.UP
		var off: float = angle_difference(_suit().yaw, atan2(-to.x, -to.z))
		var keys: Array[StringName] = []
		if absf(off) > 0.05:
			keys.append(&"move_left" if off > 0.0 else &"move_right")
		var dip: float = atan2(-to.y, Vector2(to.x, to.z).length())
		if goal.y > 1.0 and dip > _suit().dip + 0.05:
			keys.append(&"move_forward")
		elif goal.y > 1.0 and dip < _suit().dip - 0.05:
			keys.append(&"move_back")
		_hold(keys)
		await get_tree().physics_frame
		seconds += 1.0 / 60.0
		if picture != "" and shots < 6 and seconds > 1.0 + shots * 1.7:
			shots += 1
			await _picture("%s_%d" % [picture, shots])
	_hold([])


func _up(version: StringName) -> void:
	_hold([])
	_heard.clear()
	_player().on_foot()
	_lane().choose_version(version)
	_lane().start()
	await _wait(0.6)


func _jump(version: StringName) -> void:
	await _up(version)
	_hold([&"move_forward", &"run"])
	await _until(func() -> bool: return _suit() != null, 5.0)
	_hold([])
	if _suit() != null:
		_suit().did.connect(func(what: StringName) -> void: _heard.append(what))


## Aside of the gully's middle, height, metres down.
func _put(at: Vector3) -> void:
	_player().global_position = Vector3(_lane().position.x + WingMountain.bend(at.z) + at.x, at.y, WingMountain.z_of(at.z))
	_suit().yaw = PI


func _lane() -> LabLane:
	return _hall.lane(&"wingsuit")


func _player() -> Player:
	return get_tree().get_first_node_in_group(&"player")


func _suit() -> WingSuit:
	return _player().other_way as WingSuit


## Seen from beside the flier: x right, z behind, as they fly.
func _look_from(id: String, from: Vector3, up: float = 0.95) -> void:
	if not _has_window or _suit() == null:
		return
	var before: Camera3D = get_viewport().get_camera_3d()
	var heart: Vector3 = _player().global_position + Vector3.UP * up
	_eye.global_position = heart + Basis(Vector3.UP, _suit().yaw) * from
	_eye.look_at(heart)
	_eye.make_current()
	await _picture(id)
	before.make_current()


func _hold(keys: Array) -> void:
	for key: StringName in KEYS:
		if key in keys:
			Input.action_press(key)
		else:
			Input.action_release(key)


func _press(key: StringName) -> void:
	Input.action_press(key)
	await get_tree().physics_frame
	await get_tree().process_frame
	await get_tree().physics_frame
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
