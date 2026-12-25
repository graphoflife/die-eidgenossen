extends Node
## Open tools/boat_test.tscn and press F6, works headless. Drives the motor boat
## in the lab as a player does; with a window it takes pictures into .godot/lab/.

const FOLDER: String = "res://.godot/lab/"
const KEYS: Array[StringName] = [&"move_forward", &"move_back", &"move_left", &"move_right", &"run", &"jump", &"interact"]
## Only these parts, by name, such as "_ramp"; empty = all.
const ONLY: Array[String] = []
## Stands far behind the round and beside the ramp.
const FREE := Vector3(0, LabLake.LEVEL, -40)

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
	_eye.fov = 40.0
	await _wait(1.0)
	while _hall.lane(&"boat") == null or not _hall.lane(&"boat").is_inside_tree():
		await get_tree().process_frame
	_hall.go_to(&"boat")
	await _wait(1.0)
	await _in()
	if not ONLY.is_empty():
		for one: String in ONLY:
			await call(one)
		get_tree().quit(_failures)
		return
	await _straight()
	await _slides()
	await _wake()
	await _ramp()
	await _shore()
	await _quay()
	await _round()
	await _out()
	print("boat test: %d failure(s)" % _failures)
	get_tree().quit(_failures)


func _in() -> void:
	await _picture("boat_lane")
	await _look_from("boat_front", Vector3(-4.2, 1.7, -5.4))
	await _look_from("boat_back", Vector3(4.6, 2.2, 5.0))
	_check(absf(_boat().global_position.y - LabLake.LEVEL) < 0.12 and _boat().velocity.length() < 0.3, "lies on the water: %.2f m" % (_boat().global_position.y - LabLake.LEVEL))
	_player().put_at(_lane().global_position + Vector3(4.4, 0.05, -19.0), 0.0)
	await _wait(0.4)
	await _press(&"interact")
	await _wait(0.8)
	_check(_player().other_way is Driving and _boat().driver == _player(), "E: one sits in the boat")
	_boat().happened.connect(func(what: StringName) -> void: _heard.append(what))
	await _look_from("boat_driver", Vector3(-3.0, 1.9, -2.6))
	await _look_from("boat_driver_near", Vector3(-1.9, 2.0, 1.9))


func _straight() -> void:
	await _start(Vector3(28, 0, -30), 0.0)
	_hold([&"move_forward", &"run"])
	await _wait(1.0)
	var rises: float = rad_to_deg(_boat()._at.x)
	await _look_from("boat_rises", Vector3(-7.0, 1.2, -0.5))
	await _wait(1.0)
	var two: float = _boat().speed
	await _wait(2.0)
	await _picture("boat_fast")
	await _look_from("boat_fast_side", Vector3(-8.0, 1.8, -4.0))
	_check(two > 11.0 and _boat().speed > 18.0 and rises > 3.0, "bow up %.0f degrees, %.0f km/h after 2 s, %.0f after 4 s" % [rises, two * 3.6, _boat().speed * 3.6])
	_hold([&"move_back"])
	var from: Vector3 = _boat().global_position
	await _until(func() -> bool: return _boat().speed < 0.5, 6.0)
	_check(from.distance_to(_boat().global_position) < 32.0, "stops within %.0f m" % from.distance_to(_boat().global_position))
	await _wait(1.5)
	_check(_boat().speed < -2.0, "then backwards: %.1f m/s" % _boat().speed)
	_heard.clear()
	await _start(FREE, 0.0)
	_boat().velocity = Vector3(0, 0, -12)
	_hold([&"move_forward", &"jump"])
	await _wait(0.35)
	_check(_boat().flying and &"leapt" in _heard, "tap: it hops, %.1f m" % (_boat().global_position.y - LabLake.LEVEL))
	_hold([])


func _slides() -> void:
	await _start(Vector3(-20, 0, -50), 0.0)
	_hold([&"move_forward", &"run"])
	await _wait(2.6)
	var before: float = _boat().velocity.length()
	_hold([&"move_forward", &"run", &"move_right", &"jump"])
	await _wait(0.7)
	var out: float = rad_to_deg(absf(atan2(_boat().drifts, _boat().speed)))
	await _picture("boat_slide")
	await _look_from("boat_slide_front", Vector3(-4.0, 2.0, -7.5))
	await _wait(0.5)
	var after: float = _boat().velocity.length()
	_check(out > 14.0 and out < 65.0 and _boat().sliding > 0.8, "slides %.0f degrees across" % out)
	_check(after > before * 0.65, "and keeps its speed: %.0f to %.0f km/h" % [before * 3.6, after * 3.6])
	_hold([&"move_forward", &"run"])
	await _wait(0.6)
	_check(&"pushed" in _heard, "a push at the end: %.0f km/h" % (_boat().speed * 3.6))
	_hold([])


## One wake laid down, then across it.
func _wake() -> void:
	await _start(Vector3(-20, 0, -100), -PI * 0.5)
	_boat().velocity = Vector3(18, 0, 0)
	_hold([&"move_forward", &"run"])
	await _wait(1.6)
	var there: Vector3 = _boat().global_position + Vector3(-14, 0, 0)
	_hold([])
	_heard.clear()
	# Without put_at, which would wipe the wake away.
	_boat().global_position = there + Vector3(0, 0, 14)
	_boat()._yaw = 0.0
	_boat().velocity = Vector3(0, 0, -17)
	_hold([&"move_forward", &"run"])
	var air: float = 0.0
	var highest: float = 0.0
	for i: int in 70:
		await get_tree().physics_frame
		air = maxf(air, _boat().air_time)
		highest = maxf(highest, _boat().global_position.y - LabLake.LEVEL)
		if _boat().air_time > 0.2 and air == _boat().air_time and _has_window and i % 9 == 0:
			await _look_from("boat_wake", Vector3(-7.0, 1.0, -2.0))
	_check(&"leapt" in _heard and air > 0.25, "leaps off its own wake: %.1f m, %.1f s" % [highest, air])
	_hold([])


func _ramp() -> void:
	await _start(Vector3(0, 0, -80), 0.0)
	_boat().velocity = Vector3(0, 0, -20)
	_hold([&"move_forward", &"run"])
	var highest: float = 0.0
	var air: float = 0.0
	var pictured: bool = false
	for i: int in 240:
		await get_tree().physics_frame
		highest = maxf(highest, _boat().global_position.y - LabLake.LEVEL)
		air = maxf(air, _boat().air_time)
		if _boat().air_time > 0.4 and not pictured:
			pictured = true
			await _picture("boat_jump")
			await _look_from("boat_jump_side", Vector3(-8.5, 0.4, -1.0))
	_check(highest > 2.4 and air > 0.7, "over the ramp: %.1f m high, %.1f s" % [highest, air])
	_check(absf(_boat().global_position.y - LabLake.LEVEL) < 0.5 and _boat().speed > 12.0, "and goes on: %.0f km/h" % (_boat().speed * 3.6))
	_hold([])


## Up the soft shore, and off again.
func _shore() -> void:
	await _start(Vector3(10, 0, -200), 0.0)
	_boat().velocity = Vector3(0, 0, -18)
	_hold([&"move_forward", &"run"])
	await _wait(3.0)
	var at: Vector3 = _boat().global_position - _lane().global_position
	await _look_from("boat_shore", Vector3(-6.0, 2.5, 5.0))
	_check(absf(_boat().speed) < 4.0 and at.z < -225.0 and at.z > -262.0 and at.y < 0.8, "runs up the shore and stops: z %.0f, y %.1f" % [at.z, at.y])
	_hold([&"move_back"])
	await _wait(9.0)
	at = _boat().global_position - _lane().global_position
	_check(at.z > -222.0 and at.y < 0.0, "and backs off it again: z %.0f" % at.z)
	_hold([])


func _quay() -> void:
	_heard.clear()
	await _start(Vector3(-15, 0, -40), PI)
	_boat().velocity = Vector3(0, 0, 15)
	_hold([&"move_forward"])
	var highest: float = -9.0
	for i: int in 180:
		await get_tree().physics_frame
		highest = maxf(highest, _boat().global_position.y - LabLake.LEVEL)
	var at: Vector3 = _boat().global_position - _lane().global_position
	_check(&"bumped" in _heard and at.z < -15.5 and highest < 0.5, "the quay stops it: z %.1f, %.1f m high" % [at.z, highest])
	_hold([])


## All the way round, steered towards the course: clock and gates count.
func _round() -> void:
	var race: Race = _lane().get("_race")
	var done: Array = []
	race.finished.connect(func(seconds: float, missed: int, best: bool) -> void: done.append([seconds, missed, best]))
	var first: Vector2 = race.middle.call(-6.0)
	_heard.clear()
	await _start(Vector3(first.x - _lane().global_position.x, 0, first.y), -0.2)
	var down: float = -6.0
	var seconds: float = 0.0
	while done.is_empty() and seconds < 60.0:
		var at := Vector2(_boat().global_position.x, _boat().global_position.z)
		while down < race.to + 20.0 and (race.middle.call(down) as Vector2).distance_to(at) < 13.0:
			down += 0.5
		var way: Vector2 = (race.middle.call(down) as Vector2) - at
		var off: float = wrapf(atan2(-way.x, -way.y) - _boat().heading(), -PI, PI)
		var keys: Array = [&"move_forward"]
		if absf(off) > 0.06:
			keys.append(&"move_left" if off > 0.0 else &"move_right")
		_hold(keys)
		if absf(seconds - 9.0) < 0.005:
			await _picture("boat_gates")
		await get_tree().physics_frame
		seconds += 1.0 / 60.0
	_check(not done.is_empty() and done[0][1] == 0 and done[0][2], "round the course: %s" % [done])
	_hold([])


func _out() -> void:
	await _start(FREE, 0.0)
	await _press(&"interact")
	await _wait(1.6)
	_check(_player().other_way is Swimmer, "E in the middle of the lake: one swims")
	await _look_from("boat_swims", Vector3(-5.0, 1.6, 4.0))
	# The door counts real time.
	await _until(func() -> bool: return _boat()._door.cooled_down() and _boat()._door.enabled, 20.0)
	await _press(&"interact")
	await _wait(1.0)
	_check(_player().other_way is Driving, "and climbs in again out of the water")
	await _start(Vector3(10, 0, -227), 0.0)
	await _wait(0.5)
	await _press(&"interact")
	await _wait(1.2)
	_check(_boat().driver == null, "E at the shore: one is out, %.1f m deep" % (LabLake.LEVEL - _player().global_position.y))
	var old: MotorBoat = _boat()
	_hall.put_back(&"boat")
	await _wait(0.5)
	_check(_boat() != old and absf(_boat().global_position.y - LabLake.LEVEL) < 0.12, "put back: a new boat")


# --- Helpers ----------------------------------------------------------------------

func _lane() -> LabLane:
	return _hall.lane(&"boat")


func _boat() -> MotorBoat:
	return _lane().get("boat")


func _player() -> Player:
	return get_tree().get_first_node_in_group(&"player")


func _start(at: Vector3, yaw: float) -> void:
	_hold([])
	_boat().put_at(_lane().global_position + Vector3(at.x, LabLake.LEVEL, at.z), yaw)
	_player().get_node(^"CameraRig").set("yaw", yaw)
	await get_tree().physics_frame
	await get_tree().physics_frame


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


## From a place in the space of the car.
func _look_from(id: String, from: Vector3) -> void:
	if not _has_window:
		return
	var before: Camera3D = get_viewport().get_camera_3d()
	_eye.global_position = _boat().global_transform * from
	_eye.look_at(_boat().global_position + Vector3.UP * 0.75)
	_eye.make_current()
	await _picture(id)
	before.make_current()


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
