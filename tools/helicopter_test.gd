extends Node
## Three tests in one script, side by side if one likes: helicopter_test.tscn (flying),
## helicopter_test_rescue.tscn (the rope) and helicopter_test_b.tscn (version B, breaking, jumping out).
## Open tools/helicopter_test.tscn and press F6, works headless. Flies the
## helicopter in the lab and does the whole rescue; with a window it takes pictures into .godot/lab/.

const FOLDER: String = "res://.godot/lab/"
const KEYS: Array[StringName] = [&"move_forward", &"move_back", &"move_left", &"move_right", &"run", &"jump", &"roll", &"interact", &"sneak"]

const LANE: GDScript = preload("res://scripts/lab/lanes/lane_helicopter.gd")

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
	_hall.go_to(&"helicopter")
	await _wait(1.5)
	for one: String in ["_stands", "_flies", "_walls", "_rescue", "_feeling", "_breaks", "_jumps"]:
		if parts.is_empty() or one in parts:
			await call(one)
	print("      %.0f s of play" % _played)
	print("helicopter test: %d failure(s)" % _failures)
	get_tree().quit(_failures)


func _stands() -> void:
	await _look_from("heli_front", Vector3(-6.5, 1.0, -7.5))
	await _look_from("heli_side", Vector3(-11.0, 0.6, 1.0))
	await _look_from("heli_back", Vector3(7.0, 2.4, 9.5))
	_check(_craft().above() < 0.08 and _craft().velocity.length() < 0.1, "stands on its skids")
	_player().put_at(_craft().global_position + Vector3(2.0, 0.08, -0.6), 0.0)
	await _wait(0.5)
	await _press(&"interact")
	await _wait(0.8)
	_check(_player().other_way is Piloting and _craft().driver == _player(), "interact: one sits in it")
	await _look_from("heli_pilot", Vector3(2.6, 0.5, -3.4))


func _flies() -> void:
	await _start(&"easy")
	_hold([&"jump"])
	await _until(func() -> bool: return _craft().flying, 4.0)
	_check(_craft().flying, "jump: rises")
	await _until(func() -> bool: return _craft().above() > 14.0, 5.0)
	_hold([])
	await _wait(1.0)
	var at: Vector3 = _craft().global_position
	await _picture("heli_hovers")
	await _wait(2.0)
	_check(at.distance_to(_craft().global_position) < 0.6, "A: without a hand it stands still in the air (%.2f m)" % at.distance_to(_craft().global_position))
	_hold([&"move_forward", &"run"])
	await _wait(2.5)
	_check(_craft().speed > 18.0, "A: forward, %.0f km/h" % (_craft().speed * 3.6))
	await _picture("heli_fast")
	_hold([])
	at = _craft().global_position
	await _wait(2.5)
	_check(_craft().speed < 1.5, "A: lets go and stops after %.0f m" % at.distance_to(_craft().global_position))
	var yaw: float = _craft().heading()
	_hold([&"move_left"])
	await _wait(1.0)
	_hold([])
	_check(wrapf(_craft().heading() - yaw, -PI, PI) > 0.7, "A: turns on the spot")
	_hold([&"sneak"])
	await _until(func() -> bool: return &"landed" in _heard, 12.0)
	_hold([])
	_check(&"landed" in _heard and not _craft().flying, "A: sinks and lands softly")


func _walls() -> void:
	await _start(&"easy")
	await _put(Vector3(LANE.ROCK.x + 14.0, 25.0, -120.0), 0.0)
	_heard.clear()
	_hold([&"move_forward", &"run"])
	await _wait(6.0)
	_hold([])
	_check(&"bumped" not in _heard and _craft().flying, "A: full gas at the wall: it stops before it")
	await _put(Vector3(-60.0, 30.0, -60.0), PI * 0.5)
	_hold([&"move_forward", &"run"])
	var most: float = 0.0
	for i: int in 700:
		await get_tree().physics_frame
		most = maxf(most, absf(_craft().global_position.x - _hall.lane(&"helicopter").position.x))
	_hold([])
	_check(most < 300.0, "the edge turns it back, %.0f m at most" % most)


func _rescue() -> void:
	await _start(&"easy")
	var lane: LabLane = _hall.lane(&"helicopter")
	var person: RescuePerson = lane.get("person")
	await _look_from("heli_waits", Vector3(4.0, 0.6, 5.0), person.global_position + Vector3.UP * 0.5)
	_hold([&"jump"])
	await _until(func() -> bool: return _craft().above() > 5.0, 6.0)
	_hold([])
	await _put(lane.to_local(person.global_position) + Vector3(-1.4 + 1.5, 17.0, 1.2), 0.0)
	await _wait(0.4)
	_check(int(lane.get("step")) == LANE.Step.ROPE, "over the ledge: now the rope")
	await _press(&"roll")
	await _wait(1.0)
	await _picture("heli_rope")
	await _until(func() -> bool: return person.state == RescuePerson.State.HANGS, 8.0)
	_check(person.state == RescuePerson.State.HANGS, "the hook finds them, also a little aside")
	await _wait(0.9)
	await _picture("heli_hangs")
	await _look_from("heli_hangs_near", Vector3(3.2, 0.4, 3.6), person.global_position + Vector3.UP * 0.9)
	# Fly on with them at the rope: the legs trail behind, and swing on when it stops.
	_hold([&"move_back"])
	for i: int in 6:
		if i == 3:
			_hold([])
		await _wait(0.3)
		if person.state == RescuePerson.State.HANGS:
			await _look_from("heli_swing_%d" % (i + 1), Vector3(4.2, 0.2, 0.4), person.global_position + Vector3.UP * 0.9)
	_hold([])
	await _until(func() -> bool: return person.state == RescuePerson.State.INSIDE, 10.0)
	_check(person.state == RescuePerson.State.INSIDE and int(lane.get("step")) == LANE.Step.HOME, "and brings them up into the cabin")
	await _look_from("heli_inside", Vector3(4.6, 0.6, -1.2))
	await _put(LANE.PAD + Vector3(1.5, 5.0, 1.0), 0.0)
	_hold([&"sneak"])
	await _until(func() -> bool: return not _craft().flying, 8.0)
	_hold([])
	await _wait(1.6)
	await _picture("heli_home")
	_check(int(lane.get("step")) == LANE.Step.DONE and person.state == RescuePerson.State.WALKS, "home: they walk off, %.1f s" % float(lane.get("seconds")))
	await _wait(3.0)
	_check(person.global_position.distance_to(_craft().global_position) > 4.0, "away from the rotor")


func _feeling() -> void:
	await _start(&"feeling")
	_hold([&"jump"])
	await _until(func() -> bool: return _craft().above() > 14.0, 8.0)
	_hold([])
	await _wait(1.5)
	_check(_craft().flying and _craft().above() > 8.0, "B: rises and stays up, %.0f m" % _craft().above())
	_hold([&"move_forward"])
	await _wait(2.5)
	await _picture("heli_b")
	_hold([])
	var pace: float = _craft().speed
	await _wait(1.0)
	_check(pace > 9.0 and _craft().speed > pace * 0.6, "B: leans, gains %.0f km/h and drifts on" % (pace * 3.6))
	_hold([&"move_back"])
	await _until(func() -> bool: return _craft().speed < 2.0, 5.0)
	_hold([])
	_check(_craft().speed < 2.5, "B: caught with the stick back")


func _breaks() -> void:
	await _start(&"feeling")
	await _put(Vector3(LANE.ROCK.x + 14.0, 25.0, -100.0), 0.0)
	_heard.clear()
	_hold([&"move_forward", &"run"])
	await _until(func() -> bool: return &"broke" in _heard, 9.0)
	_hold([])
	_check(&"broke" in _heard and _player().other_way is WingSuit, "B: into the rock: one hangs on the parachute")
	await _until(func() -> bool: return _player().other_way == null, 25.0)
	_check(_player().other_way == null and _craft().above() < 0.1 and int(_hall.lane(&"helicopter").get("step")) == LANE.Step.FLY, "it waits at home, whoever needs help waits too")


func _jumps() -> void:
	await _start(&"easy")
	await _put(Vector3(-40.0, 45.0, -80.0), 0.0)
	await _press(&"interact")
	await _wait(1.0)
	_check(_player().other_way is WingSuit, "interact in the air: out, on the parachute")
	await _until(func() -> bool: return _player().other_way == null, 30.0)
	await _wait(0.5)
	_check(_player().is_on_floor() and _craft().above() < 0.1, "lands; the empty helicopter is at home")


# --- Helpers ---------------------------------------------------------------------------

func _craft() -> Helicopter:
	return _hall.lane(&"helicopter").get("craft")


func _player() -> Player:
	return get_tree().get_first_node_in_group(&"player")


func _start(version: StringName) -> void:
	_hold([])
	_hall.choose(&"helicopter", version)
	_hall.lane(&"helicopter").call("start")
	await _wait(1.8)
	_heard.clear()
	if not _craft().happened.is_connected(_hear):
		_craft().happened.connect(_hear)


func _hear(what: StringName) -> void:
	_heard.append(what)


## In the air at a place of the lane, standing still.
func _put(at: Vector3, yaw: float) -> void:
	_craft().put_at(_hall.lane(&"helicopter").to_global(at), yaw)
	_craft().flying = true
	_craft().air_time = 5.0
	_craft().turning = 1.0
	await _wait(0.3)


func _look_from(id: String, from: Vector3, heart := Vector3.INF) -> void:
	if not _has_window:
		return
	var before: Camera3D = get_viewport().get_camera_3d()
	_eye.far = before.far
	var is_craft: bool = heart == Vector3.INF
	if is_craft:
		heart = _craft().global_position + Vector3.UP * 1.5
	_eye.global_position = heart + (Basis(Vector3.UP, _craft().heading()) * from if is_craft else from)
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
