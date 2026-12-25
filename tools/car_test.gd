extends Node
## Open tools/car_test.tscn and press F6, works headless. Drives through the lane
## of the car as a player does; with a window it takes pictures into .godot/lab/.
## Two tests: car_test.tscn (the car of 1970), car_test_new.tscn (the one of 2020 and the change).

const FOLDER: String = "res://.godot/lab/"
const KEYS: Array[StringName] = [&"move_forward", &"move_back", &"move_left", &"move_right", &"run", &"jump", &"interact"]

## Test the electric car instead of the old one.
@export var electric: bool = false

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
	_hall.go_to(&"car")
	await _wait(0.8)
	if electric:
		await _new_one()
		print("car test: %d failure(s)" % _failures)
		get_tree().quit(_failures)
		return
	_hall.choose(&"car", &"old")
	await _in()
	await _straight()
	await _posts()
	await _slides()
	await _ramp()
	await _people()
	await _wall()
	await _out()
	print("car test: %d failure(s)" % _failures)
	get_tree().quit(_failures)


func _in() -> void:
	await _picture("car_lane")
	await _look_from("car_front", Vector3(-3.4, 1.3, -4.6))
	await _look_from("car_back", Vector3(3.6, 1.7, 4.4))
	_check(absf(_car().global_position.y) < 0.03 and _car().velocity.length() < 0.1, "stands still on the floor: %.3f m" % _car().global_position.y)
	_player().put_at(_car().global_transform * Vector3(-1.6, 0.05, 0.3), 0.0)
	await _wait(0.4)
	await _press(&"interact")
	await _wait(0.2)
	await _look_from("car_hop", Vector3(-4.4, 1.6, -1.0))
	await _wait(0.6)
	_check(_player().other_way is Driving and _car().driver == _player(), "E: one sits in the car")
	_car().happened.connect(func(what: StringName) -> void: _heard.append(what))
	await _look_from("car_driver", Vector3(-3.0, 1.5, -2.6))
	await _look_from("car_driver_near", Vector3(-1.9, 1.75, 0.9))


func _straight() -> void:
	_start(Vector3(8.0, 0, -10.0), 0.0)
	_hold([&"move_forward", &"run"])
	await _wait(2.0)
	var two: float = _car().speed
	await _picture("car_fast")
	await _wait(2.0)
	var four: float = _car().speed
	_check(two > 17.0 and four > 27.0, "gathers speed: %.0f km/h after 2 s, %.0f after 4 s" % [two * 3.6, four * 3.6])
	_hold([&"move_back"])
	var from: Vector3 = _car().global_position
	await _until(func() -> bool: return _car().speed < 0.5, 5.0)
	_check(from.distance_to(_car().global_position) < 32.0, "stops within %.0f m" % from.distance_to(_car().global_position))
	await _wait(1.0)
	_check(_car().speed < -3.0, "then backwards: %.1f m/s" % _car().speed)
	_hold([])


## Seconds and metres until the car goes that fast.
func _gathers(until: float) -> Vector2:
	_start(Vector3(8.0, 0, -10.0), 0.0)
	await _wait(0.3)
	_hold([&"move_forward", &"run"])
	var frames: int = 0
	var from: Vector3 = _car().global_position
	while _car().speed < until and frames < 600:
		await get_tree().physics_frame
		frames += 1
	_hold([])
	return Vector2(frames / 60.0, from.distance_to(_car().global_position))


## How far across it goes in a hard bend, without the slide button.
func _across() -> float:
	_start(Vector3(8.0, 0, -10.0), 0.0)
	_car().velocity = Vector3(0, 0, -20.0)
	_hold([&"move_forward", &"move_left"])
	var most: float = 0.0
	for i: int in 50:
		await get_tree().physics_frame
		most = maxf(most, absf(_car().drifts))
	_hold([])
	return most


func _new_one() -> void:
	_hall.choose(&"car", &"old")
	_player().put_at(_car().global_transform * Vector3(-1.6, 0.05, 0.3), 0.0)
	await _wait(0.4)
	await _press(&"interact")
	await _wait(0.9)
	var old: Car = _car()
	_check(old.driver == _player() and old is not Murmeli, "one sits in the old one")
	var slow: Vector2 = await _gathers(14.0)
	var loose: float = await _across()
	_hall.choose(&"car", &"new")
	await _wait(0.4)
	_check(_car() is Murmeli and _car().driver == _player() and old.driver == null, "the sign: one sits in the other car at once")
	_check(OwnCar.of(_player()).car == _car(), "and that is the one the whistle calls")
	await _look_from("new_front", Vector3(-3.4, 1.3, -4.6))
	await _look_from("new_back", Vector3(3.6, 1.7, 4.4))
	await _look_from("new_side", Vector3(-5.4, 1.0, 0.0))
	await _look_from("new_near", Vector3(-2.2, 1.6, -1.9))
	_car().happened.connect(func(what: StringName) -> void: _heard.append(what))
	var quick: Vector2 = await _gathers(14.0)
	var tight: float = await _across()
	_check(quick.x < slow.x * 0.75, "strong from standstill: 50 km/h after %.2f s, the old one %.2f s" % [quick.x, slow.x])
	_check(tight < loose * 0.7, "holds in the bend: %.1f m/s across, the old one %.1f" % [tight, loose])
	# A surge straight ahead, once, then it rests.
	_start(Vector3(8.0, 0, -10.0), 0.0)
	await _wait(3.0)
	_hold([&"move_forward"])
	await _wait(1.6)
	_heard.clear()
	var before: float = _car().speed
	_hold([&"move_forward", &"jump"])
	await _wait(0.7)
	_check(_car().speed > before + 5.0 and _heard.count(&"pushed") == 1, "a surge: %.0f to %.0f km/h" % [before * 3.6, _car().speed * 3.6])
	_hold([&"move_forward"])
	await _wait(0.1)
	_hold([&"move_forward", &"jump"])
	await _wait(0.3)
	_check(_heard.count(&"pushed") == 1, "not twice at once")
	_hold([])
	_start(Vector3(-8.0, 0, -20.0), 0.0)
	_hold([&"move_forward", &"run"])
	await _wait(1.2)
	_hold([&"move_forward", &"run", &"move_right"])
	await _wait(0.4)
	await _picture("new_bend")
	_hold([])
	await _ramp()
	await _people()
	await _wall()
	await _out()
	_hall.choose(&"car", &"old")
	_check(_car() is not Murmeli, "and back to the old one, on foot")
	# Getting into the other car chooses it, too.
	var parked: Car = _lane().get("cars")[&"new"]
	_player().put_at(parked.global_transform * Vector3(1.6, 0.05, -0.1), 0.0)
	await _wait(0.5)
	await _press(&"interact")
	await _wait(0.6)
	_check(_car() == parked and _hall.chosen(&"car") == &"new" and OwnCar.of(_player()).car == parked, "getting into the other car chooses it")


func _posts() -> void:
	_start(Vector3(0.0, 0, -14.0), 0.0)
	_hold([&"move_forward"])
	await _wait(2.2)
	await _picture("car_posts")
	var post: Node = null
	var fallen: int = 0
	for one: Node in _lane()._loose.get_children():
		post = one
		if one is KnockPost and one.get("_loose"):
			fallen += 1
	_check(post != null and fallen >= 2 and _car().speed > 12.0, "posts fly, the car goes on: %d posts, %.1f m/s" % [fallen, _car().speed])


func _slides() -> void:
	_start(Vector3(-6.0, 0, -20.0), 0.0)
	_hold([&"move_forward", &"run"])
	await _wait(1.8)
	var before: float = _car().velocity.length()
	_hold([&"move_forward", &"run", &"move_right", &"jump"])
	await _wait(0.6)
	var out: float = rad_to_deg(absf(atan2(_car().drifts, _car().speed)))
	await _picture("car_slide")
	await _look_from("car_slide_front", Vector3(-3.0, 1.6, -5.5))
	await _wait(0.5)
	var after: float = _car().velocity.length()
	_check(out > 12.0 and out < 60.0 and _car().sliding > 0.8, "one button: slides %.0f degrees across" % out)
	_check(after > before * 0.7, "and keeps its speed: %.0f to %.0f km/h" % [before * 3.6, after * 3.6])
	_hold([&"move_forward", &"run"])
	await _wait(0.5)
	_check(&"pushed" in _heard and absf(_car().drifts) < 2.0, "a push at the end, and straight again: %.0f km/h" % (_car().speed * 3.6))
	# Round and round without going away.
	_start(Vector3(8.5, 0, -160.0), 0.0)
	_hold([&"move_forward"])
	await _wait(0.9)
	_hold([&"move_forward", &"move_left", &"jump"])
	var low := Vector3.INF
	var high := -Vector3.INF
	await _wait(1.5)
	for i: int in 240:
		await get_tree().physics_frame
		low = low.min(_car().global_position)
		high = high.max(_car().global_position)
		if i == 60:
			await _picture("car_round")
	_check(_car().sliding > 3.0 and maxf(high.x - low.x, high.z - low.z) < 34.0, "slides round and round: %.0f x %.0f m, %.1f s" % [high.x - low.x, high.z - low.z, _car().sliding])
	_hold([])


func _ramp() -> void:
	_start(Vector3(0.0, 0, -62.0 - 14.0), 0.0)
	_car().velocity = Vector3(0, 0, -20.0)
	_hold([&"move_forward", &"run"])
	var highest: float = 0.0
	var air: float = 0.0
	var tilted: float = 0.0
	var pictured: bool = false
	var landed: int = 0
	for i: int in 200:
		await get_tree().physics_frame
		highest = maxf(highest, _car().global_position.y)
		air = maxf(air, _car().air_time)
		tilted = maxf(tilted, _car().global_basis.y.angle_to(Vector3.UP))
		if _car().air_time > 0.4 and not pictured:
			pictured = true
			await _picture("car_jump")
			await _look_from("car_jump_side", Vector3(-7.5, 0.6, -1.0))
		if pictured and _car().air_time == 0.0:
			landed += 1
			if landed > 30:
				break
	print("      stops at z %.0f, %s at the wheel" % [_car().global_position.z - _lane().global_position.z, _car().driver])
	_check(_car().driver == _player(), "still at the wheel after the leap")
	_check(highest > 2.6 and air > 0.6, "leaps: %.1f m high, %.1f s in the air" % [highest, air])
	_check(tilted < 0.8 and absf(_car().global_position.y) < 0.1 and _car().speed > 15.0, "lands on its wheels and drives on: %.0f km/h" % (_car().speed * 3.6))
	_hold([])


func _people() -> void:
	for one: Array in [["fast", 14.0, true], ["slow", 3.0, false]]:
		var man := Figure.new()
		_lane()._loose.add_child(man)
		man.position = Vector3(6.0, 0, -60.0)
		var child := Figure.new()
		child.look = FigureLook.new()
		child.look.childlike = 1.0
		_lane()._loose.add_child(child)
		child.position = Vector3(5.8, 0, -66.0)
		_start(Vector3(6.0, 0, -54.0), 0.0)
		_car().velocity = Vector3(0, 0, -float(one[1]))
		for i: int in 40 if one[2] else 110:
			_car().velocity = _car().velocity.normalized() * float(one[1])
			await get_tree().physics_frame
		_check(man.blow != null and man.blow.is_down() == one[2], "%s: somebody is %s" % [one[0], "thrown" if one[2] else "only pushed"])
		_check(child.blow == null or not child.blow.is_down(), "%s: but never a child" % one[0])
		man.queue_free()
		child.queue_free()


func _wall() -> void:
	var wall: StaticBody3D = LabParts.box(_lane(), Vector3(-8.0, 0, -60.0), Vector3(8, 3, 0.5))
	_heard.clear()
	_start(Vector3(-8.0, 0, -40.0), 0.0)
	_car().velocity = Vector3(0, 0, -20.0)
	_hold([&"move_forward"])
	await _until(func() -> bool: return &"bumped" in _heard, 3.0)
	await _wait(0.2)
	var at: Vector3 = _car().global_position - _lane().global_position
	_check(&"bumped" in _heard and at.z > -58.5 and _car().global_basis.y.y > 0.98, "a wall stops it, on its wheels: z %.1f" % at.z)
	# Along the wall it slips past.
	_start(Vector3(-8.0, 0, -50.0), -1.0)
	_hold([&"move_forward"])
	await _wait(2.0)
	_check(_car().global_position.distance_to(_lane().global_position + Vector3(-8, 0, -50)) > 8.0, "at a slant it slips along")
	_hold([])
	wall.queue_free()


func _out() -> void:
	_start(Vector3(-9.0, 0, -30.0), 0.0)
	_car().velocity = Vector3(0, 0, -12.0)
	await _wait(0.2)
	_check(_player().other_way is Driving, "through the lane beside it and back: still at the wheel")
	await _press(&"interact")
	await _wait(0.9)
	_check(_player().other_way == null and _player().global_position.distance_to(_car().global_position) < 14.0, "E while it moves: one is out")
	_check(_player().is_on_floor() and absf((_player().get_node("Body") as Node3D).global_basis.y.y - 1.0) < 0.02, "and stands upright")
	await _wait(3.0)
	_check(absf(_car().speed) < 0.3, "the car rolls to a stop by itself")
	var old: Car = _car()
	_hall.put_back(&"car")
	await _wait(0.4)
	_check(_car() != old and _car().global_position.y < 0.05, "put back: a new car")


# --- Helpers ----------------------------------------------------------------------

func _lane() -> LabLane:
	return _hall.lane(&"car")


func _car() -> Car:
	return _lane().get("car")


func _player() -> Player:
	return get_tree().get_first_node_in_group(&"player")


func _start(at: Vector3, yaw: float) -> void:
	_hold([])
	_car().put_at(_lane().global_position + at, yaw)
	_player().get_node(^"CameraRig").set("yaw", yaw)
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
	_eye.global_position = _car().global_transform * from
	_eye.look_at(_car().global_position + Vector3.UP * 0.75)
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
