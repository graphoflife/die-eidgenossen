extends Node
## Open tools/hook_test.tscn and press F6. The grapnel in its lane: up to a
## block, up a tree, a throw that misses, and across the gap in both versions.

var _failures: int = 0
var _player: Player
var _lane: LabLane
var _hall: LabHall
var _eye: Camera3D
var _rig: Node3D


func _ready() -> void:
	Options.for_tools = true
	HowTo.at_boards = false
	Device.kind = Device.Kind.PAD
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	get_tree().change_scene_to_file(Journey.SCENES[&"lab"])
	while get_tree().get_first_node_in_group(&"lab") == null:
		await get_tree().process_frame
	await _wait(1.0)
	_hall = get_tree().get_first_node_in_group(&"lab")
	_hall.go_to(&"hook")
	await _wait(1.0)
	_player = get_tree().get_first_node_in_group(&"player")
	_rig = _player.get_node(^"CameraRig")
	_eye = _player.get_node(^"CameraRig/Arm/Camera")
	_lane = _hall.lane(&"hook")
	await _run()
	print("%s: %d failure(s)" % [name, _failures])
	get_tree().quit(1 if _failures > 0 else 0)


func _run() -> void:
	_hall.choose(&"hook", Hooking.PULL)
	await _onto(Vector3(-4.6, 0, -4.5), Vector3(-4.6, 3.6, -10.0), 4.0, "the edge of 4 m")
	await _onto(Vector3(-4.6, 0, -4.5), Vector3(-4.6, 2.2, -10.0), 4.0, "the wall below the edge")
	await _onto(Vector3(-4.6, 4, -12.0), Vector3(-4.6, 7.8, -18.0), 8.0, "from there to 8 m")
	await _onto(Vector3(0, 0, -15.0), Vector3(0, 3.7, -26.0), 4.0, "the block before the gap")
	await _misses()
	await _hangs_on_tree()
	await _onto(Vector3(0, 4, -32.6), Vector3(0, 13.2, -45.0), 13.4, "the beam")
	_hall.choose(&"hook", Hooking.SWING)
	await _across()
	await _reach_edge()
	await _puts_away()
	_hall.choose(&"hook", Hooking.PULL)


func _hook() -> Hooking:
	return _player.skill as Hooking


func _rope() -> OnRope:
	return _player.other_way as OnRope


func _onto(from: Vector3, goal: Vector3, high: float, what: String) -> void:
	await _put(from)
	await _look_at(goal)
	_check("%s: the ring is there" % what, _hook().seen != null, "")
	var start: float = _seconds()
	await _tap(&"use")
	var hung: bool = false
	while _seconds() - start < 3.0 and not (_player.other_way == null and _player.is_on_floor() and _player.global_position.y > high - 0.3):
		await get_tree().physics_frame
		if not hung and _rope() != null and _rope().state == OnRope.State.EDGE:
			hung = true
			Input.action_press(&"jump")
		elif hung:
			Input.action_release(&"jump")
	Input.action_release(&"jump")
	var took: float = _seconds() - start
	_check("%s: stands on top" % what, hung and absf(_player.global_position.y - high) < 0.3 and took < 1.9, "%.2f m after %.2f s" % [_player.global_position.y, took])
	_check("%s: the grapnel is still in the hand" % what, _hook() != null, "")


func _misses() -> void:
	await _put(Vector3(0, 0, -5.0))
	await _look_at(Vector3(0.5, 0, -16.0))
	_check("the floor does not hold", _hook().seen == null, str(_hook().seen.at if _hook().seen != null else ""))
	var at: Vector3 = _player.global_position
	await _tap(&"use")
	await _wait(0.45)
	_check("a miss costs nothing", _player.other_way == null and _player.global_position.distance_to(at) < 0.1 and _hook().state == Hooking.State.READY, "")


func _hangs_on_tree() -> void:
	await _put(Vector3(4.8, 0, -5.0))
	await _look_at(Vector3(4.8, 7.0, -14.0))
	await _tap(&"use")
	await _wait(1.0)
	_check("hangs on the tree", _rope() != null and _rope().state == OnRope.State.HANG and _player.global_position.y > 3.5, "%.1f m" % _player.global_position.y)
	await _tap(&"jump")
	await _wait(0.3)
	_check("jumps off", _rope() == null or _rope().state == OnRope.State.FLY, "")
	await _wait(1.5)
	_check("lands on the feet", _player.other_way == null and _player.is_on_floor() and _hook() != null, "")


## Holds the button through every swing, lets go when it goes up again.
func _across() -> void:
	await _put(Vector3(0, 4, -31.0))
	var fastest: float = 0.0
	var lowest: float = INF
	Input.action_press(&"move_forward")
	for i: int in 3:
		await _look_at(Vector3(0, 13.1, [-45.0, -58.0, -71.0][i]), 4 if i > 0 else 12)
		Input.action_press(&"use")
		var start: float = _seconds()
		while _seconds() - start < 4.0:
			await get_tree().physics_frame
			fastest = maxf(fastest, _player.velocity.length())
			lowest = minf(lowest, _player.global_position.y)
			var beam: float = _lane.to_global(Vector3(0, 0, [-45.0, -58.0, -71.0][i])).z
			if _rope() != null and _rope().state == OnRope.State.SWING and _player.global_position.z < beam - 2.5 and _player.velocity.y > (1.0 if i < 2 else 4.0):
				break
		Input.action_release(&"use")
		await get_tree().process_frame
	# Steers down onto the last block, as a player would.
	for i: int in 180:
		await get_tree().physics_frame
		if _player.is_on_floor():
			break
		var z: float = _lane.to_local(_player.global_position).z
		for action: StringName in [&"move_forward", &"move_back"]:
			if (z > -86.0) == (action == &"move_forward"):
				Input.action_press(action)
			else:
				Input.action_release(action)
	Input.action_release(&"move_forward")
	Input.action_release(&"move_back")
	await _wait(0.4)
	_check("swings from beam to beam across the gap", _lane.to_local(_player.global_position).z < -81.0 and _player.global_position.y > 3.5, "%s, up to %.1f m/s, lowest %.1f m" % [_lane.to_local(_player.global_position), fastest, lowest])


## With B a low edge simply pulls one up.
func _reach_edge() -> void:
	await _onto(Vector3(-4.6, 0, -4.5), Vector3(-4.6, 3.6, -10.0), 4.0, "B, an edge")


func _puts_away() -> void:
	await _put(Vector3(0, 4, -31.0))
	await _look_at(Vector3(0, 13.1, -45.0))
	await _tap(&"use")
	await _wait(0.7)
	_check("a tap keeps swinging", _rope() != null and _rope().state == OnRope.State.SWING, "")
	await _tap(&"put_away")
	await _wait(0.2)
	_check("put away on the rope: free again", _player.other_way == null and _player.skill == null, "")
	await _wait(1.5)
	_check("and on the floor", _player.is_on_floor(), "")


# --- Helpers --------------------------------------------------------------------

func _put(at: Vector3) -> void:
	_player.put_at(_lane.to_global(at) + Vector3.UP * 0.05, 0.0)
	_player.gear.choose(&"hook")
	_player.gear.draw()
	await _wait(0.3)


func _look_at(goal: Vector3, pictures: int = 12) -> void:
	for i: int in pictures:
		await get_tree().process_frame
		var to: Vector3 = _lane.to_global(goal) - _eye.global_position
		_rig.set("yaw", atan2(-to.x, -to.z))
		_rig.set("pitch", atan2(to.y, Vector2(to.x, to.z).length()))
	await _wait(0.06)


func _tap(action: StringName) -> void:
	Input.action_press(action)
	await get_tree().physics_frame
	await get_tree().process_frame
	await get_tree().process_frame
	Input.action_release(action)
	await get_tree().process_frame


func _seconds() -> float:
	return Engine.get_physics_frames() / 60.0


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
	await get_tree().process_frame


func _check(what: String, good: bool, more: String) -> void:
	print("%s %s  %s" % ["ok  " if good else "FAIL", what, more])
	_failures += 0 if good else 1
