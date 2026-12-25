extends Node
## Open tools/hands_test.tscn or hands_test_way.tscn and press F6. Checks the rules
## of the two hands in the test world.

## "rules" = what each hand can and cannot do, "way" = the wall, the gate, the ladder, the fight.
@export var part: StringName = &"rules"

const TIME_SCALE: float = 2.0

var _player: Player
var _hands: TwoHands
var _rig: Node3D
var _yard: HandsYard
var _failures: int = 0


func _ready() -> void:
	# These checks are about the careful version; tools/lab_test.gd throws.
	Options.play_ways = {"carrying": "careful"}
	var world: Node = (load("res://scenes/dev_world.tscn") as PackedScene).instantiate()
	add_child(world)
	_player = world.get_node("Player")
	_hands = _player.hands
	_rig = _player.get_node("CameraRig")
	_yard = world.find_children("*", "HandsYard", true, false)[0]
	Engine.time_scale = TIME_SCALE
	Engine.physics_ticks_per_second = int(60 * TIME_SCALE)
	Engine.max_physics_steps_per_frame = 30
	await _wait(1.0)
	if part == &"rules":
		await _rules()
		await _things()
	else:
		await _low_wall()
		await _gate()
		await _ladder()
		await _fight()
		await _goal()
	print("hands test %s: %d failure(s)" % [part, _failures])
	get_tree().quit(1 if _failures > 0 else 0)


func _rules() -> void:
	await _begin(Vector2(-0.4, 7.0))
	await _tap(&"interact")
	_check("E takes the nearest thing into the right hand", _hands.things[1] == _yard.jug and _hands.is_free(0), "%s" % [_hands.things])
	await _wait(0.6)
	var fist: Vector3 = _hands.hand_in_world(1)
	var handle: Vector3 = (_yard.jug.global_transform * _yard.jug.grip()).origin
	_check("the fist is at the handle", fist.distance_to(handle) < 0.06, "%.3f m apart" % fist.distance_to(handle))
	await _tap(&"interact")
	_check("the second thing goes into the left hand", _hands.things[0] == _yard.lantern, "%s" % [_hands.things])
	await _wait(0.6)
	await _tap(&"interact")
	_check("two hands hold two things", _yard.hen.state == Carried.State.STANDS and _hands.free_hands() == 0, "")

	# Put down with a tap: right button = left hand.
	await _place(Vector2(0.0, 7.05), 0.0)
	await _tap(&"aim")
	await _wait(0.9)
	_check("a tap puts it down, on the table", _yard.lantern.state == Carried.State.STANDS and _yard.lantern.lit and absf(_yard.to_local(_yard.lantern.global_position).y - 0.775) < 0.03 and _hands.is_free(0) and _hands.things[1] == _yard.jug, "%.2f m high, lit %s" % [_yard.to_local(_yard.lantern.global_position).y, _yard.lantern.lit])

	# Both buttons: to the other hand.
	await _press(&"use")
	await _wait(0.1)
	await _press(&"aim")
	await _wait(0.1)
	Input.action_release(&"use")
	Input.action_release(&"aim")
	await _wait(0.7)
	_check("both buttons change the hand", _hands.things[0] == _yard.jug and _hands.is_free(1), "%s" % [_hands.things])

	await _measure()

	# The same with a controller: each trigger is the hand on its side.
	await _trigger(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	var lifts: bool = _hands.opening(1) >= 0.0 and Input.is_action_pressed(&"use") and not Input.is_action_pressed(&"aim")
	await _trigger(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await _wait(0.1)
	# Whoever changes hands with the trigger down keeps the thing.
	await _trigger(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_hands.change_hands()
	await _trigger(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await _wait(0.5)
	_check("changing hands with the trigger down puts nothing down", _hands.things[1] == _yard.jug and _player.skill == null, "%s" % [_hands.things])
	await _trigger(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _wait(0.1)
	await _trigger(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await _wait(0.8)
	_check("controller: a pull of the right trigger puts down what the right hand holds", lifts and _hands.is_free(1) and _yard.jug.state == Carried.State.STANDS, "")
	_hands.take(_yard.jug, 0)
	await _wait(0.4)

	# A skill that wants both hands, and the way back.
	var fishing := Fishing.new()
	_player.take_up(fishing)
	await _wait(0.4)
	_check("work for both hands: the jug is set aside, whole", _hands.free_hands() == 2 and _yard.jug.state == Carried.State.STANDS and _player.skill == fishing, "")
	_player.put_away()
	await _wait(0.4)
	_check("and the hands are free afterwards", _player.get_node("Body").motion.grip_weight == Vector2.ZERO, "")

	# F with things and no tool.
	_hands.take(_yard.jug)
	_hands.take(_yard.lantern)
	await _wait(0.5)
	await _tap(&"put_away")
	await _wait(0.9)
	_check("F puts both down", _hands.free_hands() == 2 and _yard.jug.state == Carried.State.STANDS and _yard.lantern.lit and not _player.rooted, "")

	# Rolling keeps them, water does not.
	_hands.take(_yard.lantern)
	await _place(Vector2(5, 9), 0.0)
	await _tap(&"roll")
	await _wait(1.0)
	_check("a roll keeps the thing in the fist", _hands.things[1] == _yard.lantern and _yard.lantern.global_position.distance_to(_player.global_position) < 1.6, "%.1f m" % _yard.lantern.global_position.distance_to(_player.global_position))
	_player.global_position = Vector3(DevShape.POND.x, DevShape.POND_LEVEL - 1.0, DevShape.POND.y)
	await _wait(1.6)
	_check("who swims needs both hands", _hands.free_hands() == 2 and _yard.lantern.state == Carried.State.GONE, "")


func _things() -> void:
	await _begin(Vector2(5.0, 9.0))
	_hands.take(_yard.jug)
	_hands.take(_yard.lantern)
	await _wait(0.5)
	await _press(&"aim")
	await _wait(0.7)
	Input.action_release(&"aim")
	await _wait(0.8)
	_check("holding the button drops it; the lantern goes out", _yard.lantern.state == Carried.State.STANDS and not _yard.lantern.lit and _hands.is_free(0), "")
	await _press(&"use")
	await _wait(0.7)
	Input.action_release(&"use")
	await _wait(0.8)
	_check("the jug breaks", _yard.jug.state == Carried.State.GONE and get_tree().get_nodes_in_group(&"shards").size() == 1, "")

	var hen: LiveHen = _yard.hen
	_hands.take(hen)
	await _wait(3.0)
	_check("a hen bears standing still", hen.state == Carried.State.HELD, "unrest %.2f" % hen.unrest)
	await _place(Vector2(-6, 9), -PI * 0.5)
	Input.action_press(&"move_forward")
	await _wait(2.5)
	var walked: bool = hen.state == Carried.State.HELD
	Input.action_press(&"run")
	var ran: float = await _until(func() -> bool: return hen.state != Carried.State.HELD, 6.0)
	_release()
	_check("walking yes, running no", walked and hen.state != Carried.State.HELD, "gone after %.1f s of running" % ran)
	await _wait(1.6)
	# She runs from somebody who walks up to her, but can be caught.
	var far: float = 0.0
	var caught: float = 0.0
	var seen: Vector3 = hen.global_position
	while caught < 40.0 and hen.state != Carried.State.HELD:
		var way: Vector3 = (hen.global_position - _player.global_position) * Vector3(1, 0, 1)
		far = maxf(far, hen.global_position.distance_to(seen))
		_rig.set("yaw", atan2(-way.x, -way.z))
		Input.action_press(&"move_forward")
		Input.action_press(&"run")
		if way.length() < 1.1:
			await _tap(&"interact")
		await get_tree().physics_frame
		caught += get_physics_process_delta_time()
	_release()
	_check("she runs, and can be caught", hen.state == Carried.State.HELD and far > 2.5 and caught > 1.0, "after %.0f s, she got %.0f m away" % [caught, far])
	_check("she never goes through the ground", hen.global_position.y > DevShape.LEVEL - 0.3, "")
	_yard.begin_again()
	await _wait(0.6)
	_check("everything stands again", _hands.free_hands() == 2 and _yard.hen.dozes and _yard.lantern.lit and get_tree().get_nodes_in_group(&"shards").is_empty(), "")


func _low_wall() -> void:
	await _begin(Vector2(5.3, 1.3))
	_hands.take(_yard.jug)
	await _wait(0.4)
	await _vault()
	_check("one full hand: the low wall is too much", _local().z > 0.0, "z %.1f" % _local().z)
	await _place(Vector2(5.3, 0.85), 0.0)
	await _tap(&"use")
	await _wait(0.9)
	_check("but the jug can stand on it", _yard.jug.state == Carried.State.STANDS and absf(_yard.to_local(_yard.jug.global_position).y - HandsYard.LOW) < 0.03, "%.2f m high" % _yard.to_local(_yard.jug.global_position).y)
	await _place(Vector2(4.6, 1.3), 0.0)
	await _vault()
	_check("and free hands bring him over", _local().z < -0.3, "z %.1f" % _local().z)
	await _place(Vector2(5.2, -0.85), PI)
	await _tap(&"interact")
	await _wait(0.5)
	_check("from there he takes it again", _hands.things[1] == _yard.jug, "")


func _gate() -> void:
	await _begin(Vector2(0.05, 1.0))
	_yard.passed = true
	_hands.take(_yard.jug)
	_hands.take(_yard.lantern)
	await _wait(0.4)
	await _tap(&"interact")
	await _wait(0.8)
	_check("two full hands open no gate", not _yard.gate.is_open(), "")
	_hands.put_down(0)
	await _wait(0.8)
	await _place(Vector2(0.05, 1.0), 0.0)
	_yard.lantern.stand_at(Transform3D(Basis.IDENTITY, _yard.to_global(Vector3(3, 0, 5))))
	await _tap(&"interact")
	await _wait(0.8)
	_check("one free hand does", _yard.gate.is_open(), "")
	Input.action_press(&"move_forward")
	await _wait(1.3)
	_release()
	_check("and he walks through with the jug", _local().z < -0.8 and _hands.things[1] == _yard.jug, "z %.1f" % _local().z)
	await _wait(4.5)
	_check("behind him it falls shut", not _yard.gate.is_open(), "")


func _ladder() -> void:
	await _begin(Vector2(-7.0, 0.95))
	_yard.passed = true
	_hands.take(_yard.lantern)
	_hands.take(_yard.jug)
	await _wait(0.4)
	await _tap(&"interact")
	await _wait(0.3)
	_check("two full hands: no ladder", _player.other_way == null, "")
	var times: Array[float] = []
	for full: int in [1, 0]:
		await _place(Vector2(-7.0, 0.95), 0.0)
		while 2 - _hands.free_hands() > full:
			_hands.drop(0 if not _hands.is_free(0) else 1)
			await _wait(0.6)
			await _place(Vector2(-7.0, 0.95), 0.0)
		for one: Carried in [_yard.jug, _yard.lantern]:
			if one.state == Carried.State.STANDS:
				one.global_position = _yard.to_global(Vector3(3, 0, 6))
		await _tap(&"interact")
		await get_tree().physics_frame
		var climbs: bool = _player.other_way is OnLadder
		Input.action_press(&"move_forward")
		times.append(await _until(func() -> bool: return _player.other_way == null, 14.0))
		_release()
		await _wait(0.3)
		_check("up the ladder with %d full hand(s)" % full, climbs and absf(_player.global_position.y - _yard.position.y - HandsYard.PLATFORM) < 0.25 and _local().z < -0.3, "%.1f s, %.2f m up" % [times[-1], _player.global_position.y - _yard.position.y])
		if full == 1:
			_check("the thing came along", _hands.free_hands() == 1, "")
	_check("one-handed takes longer", times[0] > times[1] * 1.5, "%.1f and %.1f s" % [times[0], times[1]])
	await _place_high(Vector2(-6.4, -1.05), HandsYard.PLATFORM)
	_rig.set("yaw", -PI * 0.5)
	Input.action_press(&"move_forward")
	await _wait(2.6)
	_release()
	_check("down the stairs behind", _player.global_position.y - _yard.position.y < 0.3 and _local().z < -0.3, "%.2f m" % (_player.global_position.y - _yard.position.y))


func _fight() -> void:
	await _begin(Vector2(1.6, -2.0))
	_hands.take(_yard.jug)
	var began: float = await _until(func() -> bool: return _player.skill is Fencing, 6.0)
	_check("the guard asks first, then fences", _player.skill is Fencing and began > 1.5, "after %.1f s" % began)
	var fight := _player.skill as Fencing
	if fight == null:
		return
	await _wait(0.3)
	_check("the jug has gone to the left hand", _hands.things[0] == _yard.jug and _hands.is_free(1), "")
	await _press(&"aim")
	await _wait(0.12)
	_check("a full left hand cannot guard", not fight.play.parrying and _hands.things[0] == _yard.jug, "")
	Input.action_release(&"aim")
	await _wait(0.1)
	_hands.jolt()
	await _wait(0.1)
	var once: bool = _hands.things[0] == _yard.jug
	_hands.jolt()
	await _wait(0.1)
	_check("the jug bears one blow, not two", once and _hands.is_free(0), "")
	_hands.take(_yard.lantern, 0)
	await _wait(0.4)
	_player.velocity = Vector3.ZERO
	await _press(&"aim")
	var guards: float = await _until(func() -> bool: return fight.play.parrying, 3.0)
	Input.action_release(&"aim")
	_check("holding the button: the lantern falls, and he can guard", fight.play.parrying or _hands.is_free(0) and guards < 2.9, "after %.2f s" % guards)
	fight.bout._end(true)
	await _until(func() -> bool: return _player.skill == null, 8.0)
	_check("after the fight the gate stands open", _yard.gate.propped, "")


func _goal() -> void:
	await _begin(Vector2(1.0, -5.0))
	_yard.passed = true
	for thing: Carried in [_yard.jug, _yard.lantern, _yard.hen]:
		_hands.take(thing)
		await _wait(0.4)
		await _place(Vector2(1.0 + (0.5 if thing == _yard.hen else -0.5 if thing == _yard.jug else 0.0), -5.45), 0.0)
		await _tap(&"use")
		await _wait(0.8)
	_check("all three on the table: there is an egg", is_instance_valid(_yard.egg) and _yard.egg.can_be_taken(), "%s" % [_yard.all_there()])
	if is_instance_valid(_yard.egg):
		_hands.take(_yard.egg)
		await _wait(0.4)
		_hands.drop(1)
		await _wait(0.8)
		_check("and eggs break", _yard.egg.state == Carried.State.GONE, "")


# --- Helpers ----------------------------------------------------------------------------

func _local() -> Vector3:
	return _yard.to_local(_player.global_position)


func _begin(at: Vector2) -> void:
	_release()
	_player.put_away()
	_player.on_foot()
	_yard.begin_again()
	await _place(at, 0.0)


func _place(at: Vector2, yaw: float) -> void:
	await _place_high(at, 0.0, yaw)


func _place_high(at: Vector2, high: float, yaw: float = 0.0) -> void:
	_release()
	_player.on_foot()
	_player.moves.stop()
	_player.velocity = Vector3.ZERO
	_player.global_position = _yard.to_global(Vector3(at.x, high + 0.06, at.y))
	(_player.get_node("Body") as Node3D).rotation.y = yaw
	_rig.set("yaw", yaw)
	_rig.call("snap")
	await _wait(0.4)


func _vault() -> void:
	Input.action_press(&"move_forward")
	await _wait(0.25)
	await _tap(&"jump")
	await _wait(1.0)
	_release()
	await _wait(0.5)


func _trigger(axis: JoyAxis, value: float) -> void:
	await get_tree().physics_frame
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	Input.parse_input_event(event)
	# The event counts from the next frame on, and the signal comes before the nodes.
	for i: int in 3:
		await get_tree().process_frame


## Frames from the button to the first thing one sees move.
func _measure() -> void:
	_yard.begin_again()
	await _wait(0.5)
	await _place(Vector2(0, 7.1), 0.0)
	await _wait(0.6)
	var found: Array[int] = []
	for step: StringName in [&"interact", &"use"]:
		var thing: Carried = _hands.things[1] if step == &"use" else null
		var at: Vector3 = Vector3.ZERO if thing == null else thing.global_position
		await get_tree().process_frame
		Input.action_press(step)
		var frames: int = 0
		while frames < 30:
			await get_tree().process_frame
			frames += 1
			if thing == null and _hands.things[1] != null:
				thing = _hands.things[1]
				at = thing.global_position
			elif thing != null and thing.global_position.distance_to(at) > 0.004:
				break
		found.append(frames)
		Input.action_release(step)
		await _wait(0.8)
	_check("hand and thing move at once after the button", found.max() <= 4, "taking %d frames, lifting to put down %d frames" % found)
	_yard.begin_again()
	await _place(Vector2(5.0, 9.0), 0.0)
	_hands.take(_yard.jug, 0)
	await _wait(0.4)


## Timers end after the nodes have looked at the keys of this frame.
func _press(action: StringName) -> void:
	await get_tree().physics_frame
	Input.action_press(action)


func _tap(action: StringName) -> void:
	await get_tree().physics_frame
	Input.action_press(action)
	await get_tree().physics_frame
	await get_tree().process_frame
	await get_tree().physics_frame
	Input.action_release(action)
	await get_tree().physics_frame
	await get_tree().process_frame


func _release() -> void:
	for action: StringName in [&"move_forward", &"move_back", &"move_left", &"move_right", &"run", &"jump", &"sneak", &"use", &"aim", &"interact"]:
		Input.action_release(action)


## Returns how long it took.
func _until(done: Callable, seconds: float) -> float:
	var passed: float = 0.0
	while passed < seconds and not done.call():
		await get_tree().physics_frame
		passed += get_physics_process_delta_time()
	return passed


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _check(what: String, good: bool, details: String) -> void:
	if not good:
		_failures += 1
	print("%s  %s   %s" % ["ok  " if good else "FAIL", what, details])
