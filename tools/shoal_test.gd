extends Node
## The hall under the water in the valley: the crack lets the sun in, the fish stay in the water,
## turn around a visitor and go with a fast swimmer. Open shoal_test.tscn, press F6; also with --headless.

var _failures: int = 0
var _player: Player
var _hall: ValleyHall
var _outside: int = 0


func _ready() -> void:
	Options.for_tools = true
	DayClock.running = false
	DayClock.set_hours(12.0)
	var world: Node = (load("res://scenes/valley.tscn") as PackedScene).instantiate()
	add_child(world)
	_player = world.get_node("Player")
	_hall = world.get_node("World/Hall")
	var rig: Node3D = _player.get_node("CameraRig")
	await _wait(1.0)
	var hall: Vector2 = ValleyPlan.point("hall")
	var surface: float = ValleyShape.LEVEL + ValleyShape.LAKE_LEVEL
	_player.put_at(Vector3(hall.x + 0.5, surface - 2.5, hall.y + 0.3))
	await _watch(5.0)
	_check("sunlight at noon", _hall.light > 0.2, "%.2f" % _hall.light)
	var near: int = 0
	for place: Vector3 in _hall.shoal._places:
		near += 1 if place.distance_to(_player.global_position) < 5.0 else 0
	_check("the shoal turns around the visitor", near > _hall.shoal.count * 0.7, "%d of %d within 5 m" % [near, _hall.shoal.count])
	# Back through the narrow passage, as fast as one can.
	var goal: Vector2 = ValleyPlan.point("outlet")
	var most: float = 0.0
	var went_along: float = 0.0
	Input.action_press(&"sneak")
	await _watch(1.0)
	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	for i: int in 60 * 9:
		var on: Vector2 = goal - Vector2(_player.global_position.x, _player.global_position.z)
		rig.set(&"yaw", atan2(-on.x, -on.y))
		_press(&"sneak", _player.global_position.y > surface - 4.0)
		await get_tree().physics_frame
		_count()
		if _hall.shoal.follows:
			went_along += 1.0 / 60.0
			most = maxf(most, _hall.shoal._middle.distance_to(_hall.shoal.home))
	for action: StringName in [&"move_forward", &"run", &"sneak"]:
		Input.action_release(action)
	_check("it goes with a fast swimmer", went_along > 0.8 and most > 5.0, "%.1f s, %.1f m from home" % [went_along, most])
	_check("no fish in the rock or in the air", _outside == 0, "%d times" % _outside)
	_player.put_at(TerrainShape.shared().on_ground(ValleyPlan.point("jetty")))
	DayClock.set_hours(23.0)
	_player.put_at(Vector3(hall.x, surface - 2.0, hall.y))
	await _watch(4.0)
	_check("dark at night", _hall.light < 0.05, "%.2f" % _hall.light)
	print("shoal test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _press(action: StringName, down: bool) -> void:
	if down:
		Input.action_press(action)
	else:
		Input.action_release(action)


func _watch(seconds: float) -> void:
	for i: int in int(seconds * 60.0):
		await get_tree().physics_frame
		_count()


## A little into the rock is hidden by its bulges.
func _count() -> void:
	var shoal: SilverShoal = _hall.shoal
	for i: int in range(0, shoal.count, 7):
		var at: Vector3 = shoal._places[i]
		var here: Vector4 = shoal.way.at(Vector2(at.x, at.z))
		# Before the opening lies the open lake.
		var is_in_rock: bool = here.x > here.w + 0.6 or at.y < ValleyShape.LEVEL + here.y - 0.2 or at.y > ValleyShape.LEVEL + here.z
		if (Vector2(at.x, at.z) - Vector2(175.5, 168.0)).dot(ValleyPlan.point("hall") - ValleyPlan.point("outlet")) < 80.0:
			is_in_rock = at.y < TerrainShape.shared().height_at(at.x, at.z)
		if at.y > shoal.surface or is_in_rock:
			_outside += 1
			if _outside < 4:
				print("     fish at %s, passage %s" % [at, here])


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _check(what: String, good: bool, more: String) -> void:
	print("%s %s  %s" % ["ok  " if good else "FAIL", what, more])
	_failures += 0 if good else 1
