extends "res://tools/stations_test.gd"
## Open tools/leave_test.tscn and press F6. In the middle of every exercise the
## player is put somewhere else, as the map does it. Afterwards nothing of it may
## be left: body, legs, camera, hands and time are as usual, and he can walk.

## Which part of the exercises, of three; the single moves are number 3.
@export var part: int = 0

const GOAL := Vector2(0.0, 8.5)

var _rig: Node3D
var _figure: Figure


func _ready() -> void:
	var world: Node = (load("res://scenes/dev_world.tscn") as PackedScene).instantiate()
	add_child(world)
	_player = world.get_node("Player")
	_rig = _player.get_node("CameraRig")
	_figure = _player.get_node("Body")
	_ground = world.get_node("World/PracticeGround")
	await _wait(1.0)
	var all: Array = PracticeList.EXERCISES.filter(func(one: Array) -> bool: return one[3] == "F")
	for i: int in all.size():
		if i * 3 / all.size() == part:
			await _leave(all[i][0], _start_station.bind(all[i]))
	if part == 3:
		await _leave_moves()
	print("leave test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _leave_moves() -> void:
	await _leave(&"roll", _start_roll)
	await _leave(&"water", _start_water)
	await _leave(&"diving", _start_diving)
	await _leave(&"rowing boat", _start_boat)
	await _leave(&"ladder, one hand full", _start_ladder)
	await _leave(&"both hands full", _start_hands)
	_check("what the hands hold comes along", _player.hands.free_hands() == 0 and _player.hands.things[0].global_position.distance_to(_player.global_position) < 2.0, "")


func _leave(what: StringName, start: Callable) -> void:
	var begun: bool = await start.call()
	_player.put_at(TerrainShape.shared().on_ground(GOAL, 0.05), 0.0)
	await _wait(0.9)
	var wrong: Array[String] = _left_over()
	var from: Vector3 = _player.global_position
	if Vector2(from.x, from.z).distance_to(GOAL) > 0.6:
		wrong.append("is %.1f m away" % Vector2(from.x, from.z).distance_to(GOAL))
	Input.action_press(&"move_back")
	await _wait(1.0)
	Input.action_release(&"move_back")
	var far: float = _player.global_position.distance_to(from)
	if far < 1.0 or far > 4.0:
		wrong.append("walks %.1f m in a second" % far)
	_check("put elsewhere from: %s" % what, begun and wrong.is_empty(), ", ".join(wrong) if begun else "it never began")


func _left_over() -> Array[String]:
	var motion: FigureMotion = _figure.motion
	var shape := _player.get_node("Shape") as CollisionShape3D
	var states: Dictionary = {
		"tool in hand": _player.skill == null, "other way": _player.other_way == null, "move": not _player.moves.busy(),
		"rooted": not _player.rooted, "slow": _player.speed_limit == INF, "turned": is_nan(_player.facing), "led": _player.led == Vector3.ZERO,
		"no legs": _player.is_physics_processing(), "no collision": not shape.disabled, "small": is_equal_approx((shape.shape as CapsuleShape3D).height, 1.78),
		"floats": _player.is_on_floor(), "steps silent": (_player.get_node("Footsteps") as Node).is_physics_processing(),
		"pose": motion.act == &"", "sits": not motion.sitting, "in the water": motion.water < 0.05, "in the air": not motion.airborne,
		"body moved": _figure.position.length() < 0.06, "body tilted": Vector2(_figure.rotation.x, _figure.rotation.z).length() < 0.02,
		"camera far": is_zero_approx(_rig.get("extra_distance")), "camera low": is_zero_approx(_rig.get("lower")) and is_zero_approx(_rig.get("sunk")),
		"camera wide": is_zero_approx(_rig.get("rush")), "camera aims": is_zero_approx(_rig.get("aim")), "camera framed": _rig.get("frame") == null,
		"camera dives": _rig.get("ceiling") == INF, "camera rolls": absf(_rig.get("roll")) < 0.02,
		"time": is_equal_approx(Engine.time_scale, 1.0), "effort": is_nan((_player.get_node("Survival") as Survival).effort),
	}
	if _player.hands.free_hands() == 2:
		states["hands closed"] = motion.grip_weight == Vector2.ZERO
	var wrong: Array[String] = []
	for name_of: String in states:
		if not states[name_of]:
			wrong.append(name_of)
	return wrong


# --- Beginnings -------------------------------------------------------------------------

func _start_station(one: Array) -> bool:
	if one[1] == &"snow":
		Season.use(&"winter")
	elif Season.current == &"winter":
		Season.use(&"summer")
	if _ground.guide.on_arrival.has(one[1]):
		_ground.guide.on_arrival[one[1]].call()
	await _stand(_spot_of(one[0]))
	await _tap(&"interact")
	await _wait(0.5)
	# Some are over quickly: a cup is empty after three gulps.
	var begun: bool = _player.skill != null or _player.other_way != null
	Input.action_press(&"move_forward")
	Input.action_press(&"use")
	await _wait(0.8)
	Input.action_release(&"move_forward")
	Input.action_release(&"use")
	return begun


func _start_roll() -> bool:
	_player.moves.roll(Vector3.FORWARD, 4.0)
	await _wait(0.25)
	return _player.moves.busy()


func _start_water() -> bool:
	_player.global_position = Vector3(DevShape.POND.x, DevShape.POND_LEVEL - 1.0, DevShape.POND.y)
	await _wait(1.2)
	return _player.other_way is Swimmer or _player.moves.kind == Moves.Kind.SWIM


func _start_diving() -> bool:
	_player.global_position = Vector3(LakeBay.MIDDLE.x, LakeBay.LEVEL - 1.0, LakeBay.MIDDLE.y)
	await _wait(1.0)
	Input.action_press(&"sneak")
	await _wait(1.4)
	Input.action_release(&"sneak")
	return _player.other_way != null and _player.other_way.in_water()


func _start_boat() -> bool:
	var boat: RowingBoat = get_tree().get_nodes_in_group(&"boats").filter(func(one: Node) -> bool: return one is RowingBoat)[0]
	boat.call("_board")
	Input.action_press(&"move_forward")
	await _wait(1.0)
	Input.action_release(&"move_forward")
	return not _player.is_physics_processing()


func _start_ladder() -> bool:
	var yard: HandsYard = get_tree().root.find_children("*", "HandsYard", true, false)[0]
	yard.begin_again()
	yard.passed = true
	_player.hands.take(yard.lantern)
	_player.go_by(OnLadder.new(yard.ladder, 0.0))
	Input.action_press(&"move_forward")
	await _wait(1.2)
	Input.action_release(&"move_forward")
	return _player.other_way is OnLadder


func _start_hands() -> bool:
	var yard: HandsYard = get_tree().root.find_children("*", "HandsYard", true, false)[0]
	yard.begin_again()
	yard.passed = true
	_player.hands.take(yard.jug)
	_player.hands.take(yard.lantern)
	await _wait(0.5)
	return _player.hands.free_hands() == 0
