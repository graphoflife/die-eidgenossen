extends Node
## Four tests in one script, side by side if one likes: aeroplane_test.tscn (rises, the round),
## aeroplane_test_land.tscn, aeroplane_test_b.tscn (version B) and aeroplane_test_out.tscn (breaking, jumping out).
## Open tools/aeroplane_test.tscn and press F6, works headless. Flies the small
## aeroplane in the lab as a player does; with a window it takes pictures into .godot/lab/.

const FOLDER: String = "res://.godot/lab/"
const KEYS: Array[StringName] = [&"move_forward", &"move_back", &"move_left", &"move_right", &"run", &"jump", &"roll", &"interact", &"sneak"]

const LANE: GDScript = preload("res://scripts/lab/lanes/lane_aeroplane.gd")

## Only these parts, by name; empty = all. Each test scene has its own share.
@export var parts: Array[String] = []

var _failures: int = 0
var _played: float = 0.0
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
	_hall.go_to(&"aeroplane")
	await _wait(1.5)
	for one: String in ["_stands", "_rises", "_round", "_lands", "_edge", "_feeling", "_loop", "_breaks", "_jumps"]:
		if parts.is_empty() or one in parts:
			await call(one)
	print("      %.0f s of play" % _played)
	print("aeroplane test: %d failure(s)" % _failures)
	get_tree().quit(_failures)


func _stands() -> void:
	await _look_from("plane_front", Vector3(-6.0, 1.6, -7.0))
	await _look_from("plane_side", Vector3(-8.5, 0.8, 0.6))
	await _look_from("plane_back", Vector3(6.5, 2.6, 7.0))
	_check(_plane().above() < 0.05 and _plane().velocity.length() < 0.1, "stands on its wheels")
	_player().put_at(_plane().global_position + Vector3(-1.9, 0.05, 0.3), 0.0)
	await _wait(0.5)
	await _press(&"interact")
	await _wait(0.8)
	_check(_player().other_way is Piloting and _plane().driver == _player(), "interact: one sits in it")
	await _look_from("plane_pilot", Vector3(-2.4, 0.9, -2.0))


func _rises() -> void:
	await _start(&"easy")
	var from: float = _plane().global_position.z
	_hold([&"move_forward"])
	await _until(func() -> bool: return _plane().flying, 6.0)
	_check(_plane().flying and from - _plane().global_position.z < 40.0, "A: rises by itself after %.0f m" % (from - _plane().global_position.z))
	await _look_from("plane_rises", Vector3(-8.0, 0.2, -7.0))
	await _wait(1.6)
	_check(_plane().above() > 5.0, "still holding forward it climbs: %.0f m" % _plane().above())
	await _picture("plane_climbs")
	_hold([])
	await _wait(1.0)
	var high: float = _plane().global_position.y
	await _wait(2.0)
	_check(absf(_plane().global_position.y - high) < 1.5 and _plane().pace > 20.0, "without a hand it flies level, %.0f km/h" % (_plane().pace * 3.6))
	_hold([&"move_back"])
	await _wait(4.0)
	_check(_plane().pace > 20.0 and _plane().global_position.y > high + 30.0, "climbs %.0f m in 4 s and never stalls: %.0f km/h" % [_plane().global_position.y - high, _plane().pace * 3.6])
	_hold([&"move_left"])
	await _wait(1.0)
	var yaw: float = _plane().heading()
	await _look_from("plane_turn", Vector3(2.0, 1.4, 11.0))
	await _picture("plane_turn_player")
	await _wait(0.5)
	_check(angle_difference(yaw, _plane().heading()) > 0.35, "left is left: %.0f degrees in half a second" % rad_to_deg(angle_difference(yaw, _plane().heading())))
	_hold([])
	await _press(&"roll")
	await _wait(0.25)
	await _look_from("plane_roll", Vector3(2.0, 1.4, 11.0))
	_check(&"rolled" in _heard, "one button rolls it over")


func _round() -> void:
	await _start(&"easy")
	var race: Race = _lane()._race
	_hold([&"move_forward"])
	await _until(func() -> bool: return _plane().flying, 6.0)
	await _pilot(func() -> bool: return race.seconds > 5.0 and not race.running, 60.0, "plane_round")
	_check(race.missed <= 1 and race.seconds > 10.0, "A: the round in %.1f s, missed %d" % [race.seconds, race.missed])


func _lands() -> void:
	await _start(&"easy")
	_air(Vector3(-62, 40, -420), PI)
	_hold([&"move_forward"])
	await _until(func() -> bool: return &"landed" in _heard, 25.0)
	await _look_from("plane_lands", Vector3(-9.0, 0.8, -5.0))
	_check(&"landed" in _heard and not _plane().flying, "A: down to the ground with the nose down all the way, it lands (%s)" % ", ".join(_heard))
	await _wait(0.4)
	_check(not _plane().flying, "forward still held does not lift it off again")
	_hold([])
	await _wait(0.2)
	_hold([&"move_back"])
	await _until(func() -> bool: return _plane().speed < 0.5, 6.0)
	_check(_plane().speed < 0.5, "stops")
	_hold([])
	await _press(&"interact")
	await _wait(1.2)
	_check(_player().other_way == null and _player().is_on_floor(), "and one gets out")


func _edge() -> void:
	await _start(&"easy")
	_air(Vector3(110, 60, -500), -PI * 0.5)
	var farthest: float = 0.0
	for i: int in 2400:
		await get_tree().physics_frame
		farthest = maxf(farthest, absf(_plane().global_position.x - _lane().position.x))
	_check(farthest < 700.0 and _hall.current == &"aeroplane", "turns back by itself, %.0f m out at the most" % farthest)
	_hold([&"move_back"])
	await _wait(14.0)
	_check(_plane().global_position.y < 345.0, "and not higher than %.0f m" % _plane().global_position.y)


func _feeling() -> void:
	await _start(&"feeling")
	_hold([&"move_forward"])
	await _until(func() -> bool: return _plane().flying, 6.0)
	_check(_plane().flying, "B: rises")
	await _wait(1.0)
	_hold([&"run"])
	await _wait(1.0)
	_hold([])
	var before: float = _plane().global_position.y
	await _wait(2.0)
	_check(_plane().flying and _plane().global_position.y > before - 6.0, "B: flies on without a hand, %.0f km/h" % (_plane().pace * 3.6))
	_hold([&"move_right"])
	await _wait(0.45)
	_hold([&"move_back"])
	var yaw: float = _plane().heading()
	await _wait(1.0)
	await _look_from("plane_b_bank", Vector3(2.0, 1.4, 11.0))
	_check(angle_difference(yaw, _plane().heading()) < -0.5, "B: on its wing and pulled it goes round: %.0f degrees in a second" % -rad_to_deg(angle_difference(yaw, _plane().heading())))
	_air(Vector3(0, 200, -300), 0.0)
	_plane().throttle = 0.0
	_plane().pace = 12.0
	_hold([&"move_back"])
	await _wait(2.5)
	_check(_plane().pace > 12.0 and _plane().global_position.y < 195.0, "B: pulled without gas it sinks softly, %.0f m in 2.5 s, %.0f km/h" % [200.0 - _plane().global_position.y, _plane().pace * 3.6])


func _loop() -> void:
	await _start(&"feeling")
	_air(Vector3(0, 90, -300), 0.0)
	_plane().pace = 46.0
	_plane().throttle = 1.0
	_hold([&"move_back"])
	var over: bool = false
	var top: float = 0.0
	for i: int in 420:
		await get_tree().physics_frame
		if _plane().frame.y.y < -0.8 and not over:
			over = true
			await _look_from("plane_loop", Vector3(-14.0, 0.0, 0.0))
		top = maxf(top, _plane().global_position.y)
		if over and _plane().frame.y.y > 0.9:
			break
	_check(over and _plane().frame.y.y > 0.9 and _plane().flying, "B: a loop, %.0f m high" % (top - 90.0))


func _breaks() -> void:
	for version: StringName in [&"easy", &"feeling"]:
		await _start(version)
		_air(Vector3(LANE.PYLONS[2].x, 30, LANE.PYLONS[2].y + 60.0), 0.0)
		_plane().pace = 30.0
		var player: Player = _player()
		await _until(func() -> bool: return &"bumped" in _heard or &"broke" in _heard, 5.0)
		await _wait(0.15)
		await _picture("plane_breaks_" + str(version))
		if version == &"easy":
			_check(&"bumped" in _heard and player.other_way is Piloting, "A: springs off a pylon and flies on")
		else:
			_check(&"broke" in _heard and player.other_way is WingSuit, "B: too hard: one hangs on the parachute")
			await _until(func() -> bool: return player.other_way == null, 20.0)
			await _wait(0.4)
			_check(player.is_on_floor() and _plane().above() < 0.1 and _hall.current == &"aeroplane", "and comes down, the aeroplane waits at its place")


func _jumps() -> void:
	await _start(&"easy")
	_air(Vector3(0, 60, -300), 0.0)
	await _wait(0.5)
	await _press(&"interact")
	await _wait(0.6)
	_check(_player().other_way is WingSuit, "interact in the air: out")
	await _picture("plane_jumped")
	await _until(func() -> bool: return _player().other_way == null, 30.0)
	_check(_player().other_way == null and _plane().above() < 0.1, "lands; the empty aeroplane is at home")


## Steers for the next ring.
func _pilot(done: Callable, longest: float, picture: String) -> void:
	var seconds: float = 0.0
	var shots: int = 0
	var next: int = 0
	var gates: Array[PisteGate] = _lane()._race.gates
	while not done.call() and seconds < longest:
		var at: Vector3 = _plane().global_position + Vector3.UP
		var goal: Vector3 = gates[next].global_position if next < gates.size() else Vector3(_lane().position.x - 60.0, 30.0, -40.0)
		var far: float = at.distance_to(goal)
		if next < gates.size() and (gates[next].global_transform.affine_inverse() * at).z < 1.0 and far < 40.0:
			next += 1
		var to: Vector3 = goal - at
		var off: float = angle_difference(_plane().heading(), atan2(-to.x, -to.z))
		var keys: Array[StringName] = []
		if absf(off) > 0.05:
			keys.append(&"move_left" if off > 0.0 else &"move_right")
		var dip: float = atan2(-to.y, Vector2(to.x, to.z).length())
		if dip > _plane().dip + 0.05:
			keys.append(&"move_forward")
		elif dip < _plane().dip - 0.05:
			keys.append(&"move_back")
		_hold(keys)
		await get_tree().physics_frame
		seconds += 1.0 / 60.0
		if shots < 6 and seconds > 1.0 + shots * 5.0:
			shots += 1
			await _picture("%s_%d" % [picture, shots])
	_hold([])


## In the seat, at the beginning of the meadow.
func _start(version: StringName) -> void:
	_hold([])
	_player().on_foot()
	_lane().choose_version(version)
	_lane().start()
	await _wait(0.7)
	_heard.clear()
	if not _plane().happened.is_connected(_hear):
		_plane().happened.connect(_hear)


func _hear(what: StringName) -> void:
	_heard.append(what)


## In the air at once.
func _air(at: Vector3, yaw: float) -> void:
	_plane().put_at(at + Vector3(_lane().position.x, 0, 0), yaw)
	_plane().flying = true
	_plane().pace = 28.0
	_plane()._climbs_out = false
	_plane()._in_air = 1.0


func _lane() -> LabLane:
	return _hall.lane(&"aeroplane")


func _plane() -> Aeroplane:
	return _lane().get("plane")


func _player() -> Player:
	return get_tree().get_first_node_in_group(&"player")


## From beside the aeroplane: x right, z behind, as it flies.
func _look_from(id: String, from: Vector3) -> void:
	if not _has_window:
		return
	var before: Camera3D = get_viewport().get_camera_3d()
	var heart: Vector3 = _plane().global_position + Vector3.UP * 1.3
	_eye.global_position = heart + Basis(Vector3.UP, _plane().heading()) * from
	_eye.look_at(heart)
	_eye.make_current()
	await _picture(id)
	before.make_current()


func _physics_process(delta: float) -> void:
	_played += delta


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
