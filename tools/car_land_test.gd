extends Node
## Open tools/car_land_test.tscn and press F6, works headless. The car on real
## land: along the road of the valley, over the meadow, into the lake, and called
## with the whistle. With a window it takes pictures into .godot/car_land/.

const FOLDER: String = "res://.godot/car_land/"
const KEYS: Array[StringName] = [&"move_forward", &"move_back", &"move_left", &"move_right", &"run", &"jump", &"whistle"]

var _failures: int = 0
var _player: Player
var _shape: ValleyShape
var _car: Car
var _has_window: bool = DisplayServer.get_name() != "headless"


func _ready() -> void:
	Options.for_tools = true
	HowTo.at_boards = false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FOLDER))
	var world: Node = (load("res://scenes/valley.tscn") as PackedScene).instantiate()
	add_child(world)
	_player = world.get_node("Player")
	_shape = TerrainShape.shared() as ValleyShape
	await _wait(1.0)
	await _first_call()
	await _road("road", 26.0)
	if not _has_window:
		# Pictures are slow: with a window only what is worth a look.
		await _road("east_road", 14.0)
	await _meadow()
	await _calls()
	if not _has_window:
		await _lake()
		await _forbidden()
	print("car land test: %d failure(s)" % _failures)
	get_tree().quit(_failures)


## Nobody has a car yet: one whistle brings the horse, two bring the car.
func _first_call() -> void:
	var own := OwnCar.of(_player)
	_player.put_at(_shape.on_ground(Vector2(-60, 6), 0.1), 0.4)
	await _wait(0.5)
	await _whistle()
	_check(OwnHorse.of(_player).horse != null and OwnHorse.of(_player).horse.is_coming() and own.car == null, "one whistle: the horse")
	await _wait(0.2)
	await _whistle()
	_check(is_instance_valid(own.car) and own.is_coming() and not OwnHorse.of(_player).horse.is_coming(), "two whistles: the car instead")
	_car = own.car
	if _car == null:
		get_tree().quit(1)
		return
	await _arrives("the first time")


## Along the drawn line, as a hand with two keys would.
func _road(id: String, longest: float) -> void:
	var line: PackedVector2Array = ValleyPlan.line(id)
	for way: GradedWay in _shape.ways:
		if way.line[-1].distance_to(line[-1]) < 0.1:
			line = way.line
	if id == "road":
		# From the rock in the west to the well.
		while line.size() > 2 and line[0].x < -225.0:
			line.remove_at(0)
	_sit(line[0], line[2] - line[0])
	await _wait(0.8)
	var next: int = 1
	var seconds: float = 0.0
	var top: float = 0.0
	var deepest: float = 0.0
	var over: float = 0.0
	var flown: float = 0.0
	var shown: bool = false
	while next < line.size() and seconds < longest:
		var here := Vector2(_car.global_position.x, _car.global_position.z)
		if here.distance_to(line[next]) < 6.0:
			next += 1
			continue
		_steer_to(line[next])
		await get_tree().physics_frame
		seconds += 1.0 / 60.0
		top = maxf(top, _car.speed)
		var high: float = _car.global_position.y - _shape.height_at(here.x, here.y)
		deepest = maxf(deepest, -high)
		over = maxf(over, high)
		flown = maxf(flown, _car.air_time)
		if not shown and next > line.size() / 2:
			shown = true
			await _picture(id)
	_hold([])
	_check(next == line.size(), "along %s: %d of %d points in %.1f s, up to %.0f km/h" % [id, next, line.size(), seconds, top * 3.6])
	_check(deepest < 0.35 and over < 1.6, "on %s it stays on the ground: %.2f m in it, %.2f m over it, %.1f s in the air" % [id, deepest, over, flown])


func _meadow() -> void:
	_sit(Vector2(-120, 60), Vector2(1, 0.3))
	await _wait(0.6)
	_hold([&"move_forward", &"run"])
	var from: Vector3 = _car.global_position
	await _wait(2.0)
	await _picture("meadow")
	var far: float = _car.global_position.distance_to(from)
	_check(far > 14.0, "over the meadow: %.0f m in 2 s" % far)
	_hold([])


## On foot, and the whistle brings it.
func _calls() -> void:
	for spot: Vector2 in [Vector2(-60, 6), Vector2(-150, 30), Vector2(60, 30)] if not _has_window else [Vector2(-150, 30)]:
		_player.on_foot()
		_player.put_at(_shape.on_ground(spot, 0.1), 0.4)
		_car.put_at(_shape.on_ground(Vector2(-215, 26), 0.05), 0.0)
		await _wait(1.0)
		await _whistle()
		await _arrives("at %s" % spot)
	await _picture("stands")
	OwnHorse.of(_player).call_it()
	OwnHorse.of(_player).mount()
	_check(not OwnCar.of(_player).is_next, "after riding, the horse hears the whistle again")
	_player.on_foot()


func _arrives(where: String) -> void:
	var seconds: float = 0.0
	var fell: bool = false
	var shown: bool = false
	while OwnCar.of(_player).is_coming() and seconds < 20.0:
		await get_tree().physics_frame
		seconds += 1.0 / 60.0
		fell = fell or _player.life.is_down()
		var off: Vector3 = _car.global_position - _player.global_position
		if off.length() < 13.0 and not shown:
			shown = true
			_player.get_node(^"CameraRig").set("yaw", atan2(-off.x, -off.z) - 0.25)
			_player.get_node(^"CameraRig").call("snap")
			if _has_window:
				await _wait(0.1)
			await _picture("comes_%d" % int(_player.global_position.x))
	var far: float = _car.global_position.distance_to(_player.global_position)
	_check(far < 8.0 and seconds < 14.0, "called %s: stands %.1f m away after %.1f s, at %s" % [where, far, seconds, _car.global_position.round()])
	_check(not fell, "and runs nobody over")


func _lake() -> void:
	var lake: Vector2 = Vector2.INF
	for x: int in range(-300, 301, 10):
		for z: int in range(-300, 301, 10):
			if lake == Vector2.INF and _shape.water_level_at(x, z) - _shape.height_at(x, z) > 2.5:
				lake = Vector2(x, z)
	if lake == Vector2.INF:
		_check(false, "found no lake")
		return
	_player.go_by(Driving.new(_car))
	await _wait(0.6)
	_car.put_at(Vector3(lake.x, _shape.height_at(lake.x, lake.y) + 0.1, lake.y), 0.0)
	await _wait(1.0)
	_check(not _player.other_way is Driving, "in the lake one leaves the car")
	await _wait(2.0)
	var under: float = _shape.water_level_at(lake.x, lake.y) - _player.global_position.y
	_check(under < 2.0, "and floats up: %.1f m under the surface" % under)
	_player.put_at(_shape.on_ground(Vector2(-60, 6), 0.1), 0.4)
	await _wait(0.4)
	_check(OwnCar.of(_player).call_it() and not _car.in_water(), "the whistle brings the car out of the lake")


## A quest may say no.
func _forbidden() -> void:
	OwnCar.of(_player).stop()
	OwnCar.of(_player).allowed = false
	await _wait(1.0)
	await _whistle()
	await _wait(0.1)
	await _whistle()
	_check(not OwnCar.of(_player).is_coming(), "where a quest forbids cars, none comes")


# --- Helpers ----------------------------------------------------------------------

func _whistle() -> void:
	_hold([&"whistle"])
	await _wait(0.1)
	_hold([])


func _sit(at: Vector2, way: Vector2) -> void:
	_player.on_foot()
	var yaw: float = atan2(-way.x, -way.y)
	_car.put_at(_shape.on_ground(at, 0.05), yaw)
	_player.put_at(_car.global_position + _car.global_basis * Vector3(-1.6, 0.1, 0.3), yaw)
	_player.go_by(Driving.new(_car))


func _steer_to(goal: Vector2) -> void:
	var to: Vector2 = goal - Vector2(_car.global_position.x, _car.global_position.z)
	var off: float = angle_difference(_car.heading(), atan2(-to.x, -to.y))
	var keys: Array[StringName] = []
	if _car.speed < lerpf(20.0, 7.0, clampf(absf(off) / 0.7, 0.0, 1.0)):
		keys.append(&"move_forward")
	if absf(off) > 0.06:
		keys.append(&"move_left" if off > 0.0 else &"move_right")
	_hold(keys)


func _hold(keys: Array[StringName]) -> void:
	for key: StringName in KEYS:
		if key in keys:
			Input.action_press(key)
		else:
			Input.action_release(key)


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
