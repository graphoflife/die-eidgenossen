extends Node
## Open tools/plank_test.tscn and press F6. The plank in its lane: across both
## gaps, and freely as a ramp and from block to block, and taken up again.

var _failures: int = 0
var _player: Player
var _lane: LabLane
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
	var hall: LabHall = get_tree().get_first_node_in_group(&"lab")
	hall.go_to(&"plank")
	await _wait(1.0)
	_player = get_tree().get_first_node_in_group(&"player")
	_rig = _player.get_node(^"CameraRig")
	_lane = hall.lane(&"plank")
	hall.choose(&"plank", Plank.GAPS)
	await _gaps()
	hall.choose(&"plank", Plank.FREE)
	_lane.put_back()
	await _wait(0.3)
	await _free()
	hall.choose(&"plank", Plank.GAPS)
	print("plank test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _gaps() -> void:
	await _take(Vector3(-3.6, 0, -5.0), Plank.LONG)
	await _walk(Vector3(-3.6, 1.6, -20.3))
	_check("carried up the ramp", _player.global_position.y > 1.4 and _in_hand() != null, "")
	await _tap(&"interact")
	await _wait(1.0)
	_check("laid across the wide gap", _in_hand() == null and _lane.get(&"_laid") == 1, "")
	await _walk(Vector3(-3.6, 1.6, -31.0))
	_check("one walks across", _player.global_position.y > 1.4, "%.1f m" % _player.global_position.y)
	await _take(Vector3(-4.2, 0, -8.2), 4.8)
	await _walk(Vector3(-3.6, 1.6, -20.6))
	await _walk(Vector3(-3.6, 1.6, -32.3))
	_check("with the second plank over the first", _player.global_position.y > 1.4 and _in_hand() != null, "")
	await _tap(&"interact")
	await _wait(1.0)
	await _walk(Vector3(-3.6, 1.6, -40.0))
	_check("the short one closes the narrow gap", _lane.get(&"_laid") == 2 and _player.global_position.y > 1.4, "%s laid" % _lane.get(&"_laid"))


func _free() -> void:
	await _take(Vector3(4.1, 0, -6.4), Plank.LONG)
	await _walk(Vector3(4.4, 0, -8.6))
	await _wait(0.3)
	var shade: MeshInstance3D = _in_hand().get(&"_shade")
	_check("a shade shows where it will lie", shade != null and shade.is_visible_in_tree() and shade.global_position.distance_to(_player.global_position) < 5.0, "%s" % [shade.global_transform if shade != null else "none"])
	await _tap(&"interact")
	await _wait(0.9)
	_check("lies as a ramp against 1.8 m", _laid() != null, "")
	await _walk(Vector3(4.4, 1.8, -17.6))
	_check("one walks up", _player.global_position.y > 1.6, "%.2f m" % _player.global_position.y)
	await _walk(Vector3(4.4, 1.8, -15.5))
	await _tap(&"interact")
	await _wait(0.5)
	_check("taken up again from above", _in_hand() != null and _laid() == null, "")
	await _walk(Vector3(4.4, 1.8, -19.6))
	await _tap(&"interact")
	await _wait(0.9)
	await _walk(Vector3(4.4, 1.8, -28.0))
	_check("from block to block", _player.global_position.y > 1.6 and _laid() != null, "%.2f m at z %.1f" % [_player.global_position.y, _player.global_position.z])
	await _take(Vector3(-3.6, 0, -5.0), Plank.LONG)
	await _walk(Vector3(4.4, 0, -36.8), true)
	_check("too steep right before the high block", PlankSpot.find(_player, Vector3.FORWARD, 4.0) == null, "")
	await _walk(Vector3(4.4, 0, -34.4), true)
	await _tap(&"interact")
	await _wait(0.9)
	await _walk(Vector3(4.4, 3.4, -43.5))
	_check("up to 3.4 m", _player.global_position.y > 3.2, "%.2f m" % _player.global_position.y)


# --- Helpers --------------------------------------------------------------------

func _in_hand() -> Plank:
	return (_player.hands.things[0] if _player.hands.things[0] != null else _player.hands.things[1]) as Plank


func _laid() -> LaidPlank:
	var all: Array[Node] = get_tree().root.find_children("*", "LaidPlank", true, false)
	return null if all.is_empty() or all[-1].is_queued_for_deletion() else all[-1] as LaidPlank


func _take(at: Vector3, long: float) -> void:
	_player.put_at(_lane.to_global(at) + Vector3.UP * 0.05, 0.0)
	await _wait(0.4)
	await _tap(&"interact")
	await _wait(0.5)
	_check("takes the plank of %.1f m" % long, _in_hand() != null and is_equal_approx(_in_hand().long, long), "")


## Straight there; put: without walking.
func _walk(to: Vector3, put: bool = false) -> void:
	var goal: Vector3 = _lane.to_global(to)
	if put:
		_player.put_at(goal + Vector3.UP * 0.05, 0.0)
		await _wait(0.4)
		return
	Input.action_press(&"move_forward")
	for i: int in 500:
		var off: Vector3 = (goal - _player.global_position) * Vector3(1, 0, 1)
		if off.length() < 0.2:
			break
		_rig.set("yaw", atan2(-off.x, -off.z))
		await get_tree().process_frame
	Input.action_release(&"move_forward")
	await _wait(0.4)
	if goal.z < _player.global_position.z + 1.0:
		_rig.set("yaw", 0.0)
	await _wait(0.1)


func _tap(action: StringName) -> void:
	Input.action_press(action)
	await _wait(0.06)
	Input.action_release(action)
	await get_tree().process_frame


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
	await get_tree().process_frame


func _check(what: String, good: bool, more: String) -> void:
	print("%s %s  %s" % ["ok  " if good else "FAIL", what, more])
	_failures += 0 if good else 1
