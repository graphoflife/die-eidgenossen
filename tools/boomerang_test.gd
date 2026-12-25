extends Node
## Open tools/boomerang_test.tscn and press F6. The boomerang in its lane: one
## goal, several marked ones, small things brought back, walls, children, steering.

var _failures: int = 0
var _player: Player
var _lane: LabLane
var _hall: LabHall
var _rig: Node3D
var _errors := ErrorCount.new()


func _ready() -> void:
	OS.add_logger(_errors)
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
	_hall.go_to(&"boomerang")
	await _wait(1.0)
	_player = get_tree().get_first_node_in_group(&"player")
	_rig = _player.get_node(^"CameraRig")
	_lane = _hall.lane(&"boomerang")
	_errors.take()
	_hall.choose(&"boomerang", Boomeranging.MARKS)
	await _one()
	await _several()
	await _brings()
	await _wall()
	await _people()
	await _child()
	await _puts_away()
	_hall.choose(&"boomerang", Boomeranging.STEERS)
	await _steers()
	_hall.choose(&"boomerang", Boomeranging.MARKS)
	var errors: Array = _errors.take()
	_check("no errors", errors.is_empty(), "%s" % [errors.slice(0, 3)])
	print("boomerang test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _straw() -> Array[StrawMan]:
	return _lane.get(&"_straw")


func _back(most: float) -> float:
	var seconds: float = 0.0
	while _skill() != null and _skill().is_out() and seconds < most:
		await _wait(0.05)
		seconds += 0.05
	return seconds


func _one() -> void:
	await _put(Vector3(-3.6, 0, -5.0))
	await _look_at(Vector3(-3.6, 1.2, -11.7))
	await _tap(&"use")
	_check("it flies", _skill().is_out(), "")
	var took: float = await _back(4.0)
	_check("a tap meets the one in the middle and it comes back", _straw()[2].hits >= 1 and not _skill().is_out(), "%d hits, back after %.2f s" % [_straw()[2].hits, took])


func _several() -> void:
	_lane.put_back()
	await _wait(0.3)
	Input.action_press(&"use")
	await _wait(0.25)
	for one: StrawMan in _straw():
		await _look_at(_lane.to_local(one.global_position) + Vector3.UP * 1.2, 14)
	_check("marks five goals", _skill().marked() == 5, str(_skill().marked()))
	Input.action_release(&"use")
	await _wait(0.05)
	var took: float = await _back(6.0)
	_check("and meets them all", _straw().all(func(one: StrawMan) -> bool: return one.hits >= 1), "%s, back after %.2f s" % [_straw().map(func(one: StrawMan) -> int: return one.hits), took])
	_check("the marks are gone", _skill().marked() == 0, "")


func _brings() -> void:
	Pockets.forget()
	await _put(Vector3(4.6, 0, -4.6))
	await _look_at(Vector3(4.6, 3.35, -11.8))
	await _tap(&"use")
	await _back(4.0)
	await _wait(0.1)
	_check("brings a stone into the free hand", _player.hands.things[0] is Throwable, "")
	_check("and the crystal into the pocket", Pockets.number(&"crystal") == 1, "%s brought" % [_lane.numbers()[1][1]])
	if _player.hands.things[0] != null:
		_player.hands.hand_over(0).queue_free()


func _wall() -> void:
	await _put(Vector3(-6.0, 0, -13.2))
	await _look_at(Vector3(-6.0, 1.2, -15.6))
	await _tap(&"use")
	var took: float = await _back(3.0)
	_check("a wall sends it home", took < 1.5 and not _skill().is_out(), "%.2f s" % took)


func _people() -> void:
	await _put(Vector3(4.2, 0, -14.4))
	await _look_at(Vector3(4.2, 1.2, -19.6))
	var man: Figure
	for one: Node in (_lane.get(&"_loose") as Node).get_children():
		if one is Figure and absf((one as Figure).position.x - 4.2) < 0.1:
			man = one
	await _tap(&"use")
	await _back(4.0)
	_check("people feel it, without blood", man.blow.life < FigureBlow.LIFE and not man.blow.state == FigureBlow.State.DEAD, "life %.1f" % man.blow.life)


func _child() -> void:
	var child: Figure = Figure.new()
	child.look = FigureLook.new()
	child.look.childlike = 1.0
	child.position = Vector3(0, 0, -9.0)
	_lane.get(&"_loose").add_child(child)
	await _put(Vector3(0, 0, -4.5))
	child.wake()
	await _look_at(Vector3(0, 0.8, -9.0))
	await _tap(&"use")
	await _back(4.0)
	_check("a child is not hit", child.blow.life == FigureBlow.LIFE and not child.blow.is_down(), "")
	child.queue_free()


func _puts_away() -> void:
	await _look_at(Vector3(0, 2.5, -20.0))
	await _tap(&"use")
	await _wait(0.2)
	_player.put_away()
	await _wait(0.3)
	_check("put away in flight: nothing is left", get_tree().root.find_children("*", "Boomerang", true, false).is_empty(), "")


## Over the wall and down onto the disc behind it.
func _steers() -> void:
	_lane.put_back()
	await _put(Vector3(-6.0, 0, -10.0))
	await _look_at(Vector3(-6.0, 4.4, -15.6))
	var met: Array[Object] = []
	_skill().thrown.connect(func(it: Boomerang) -> void: it.struck.connect(func(thing: Object, _of: StringName) -> void: met.append(thing)))
	Input.action_press(&"use")
	await _wait(0.1)
	_check("B flies while it is held", _skill().is_out(), "")
	for i: int in 60:
		var it: Boomerang = _skill().get(&"_flying") if _skill().is_out() else null
		if it == null or it.state != Boomerang.State.STEERED:
			break
		if _lane.to_local(it.global_position).z < -13.5:
			await _look_at(Vector3(-5.0, 3.6, -24.0), 1)
		else:
			await get_tree().process_frame
	Input.action_release(&"use")
	await _back(5.0)
	_check("steered over the wall onto the disc", met.any(func(thing: Object) -> bool: return thing is TargetDisc), "%s" % [met])
	_check("and back in the hand", not _skill().is_out(), "")


# --- Helpers --------------------------------------------------------------------

func _skill() -> Boomeranging:
	return _player.skill as Boomeranging


func _put(at: Vector3) -> void:
	_player.put_at(_lane.to_global(at) + Vector3.UP * 0.05, 0.0)
	await _wait(0.2)
	if _skill() == null:
		_player.gear.choose(&"boomerang")
		_player.gear.draw()
	await _wait(0.4)


func _look_at(at: Vector3, pictures: int = 30) -> void:
	var goal: Vector3 = _lane.to_global(at)
	var eye: Camera3D = _rig.get_node(^"Arm/Camera")
	for i: int in pictures:
		var to: Vector3 = (goal - eye.global_position).normalized()
		var now: Vector3 = -eye.global_basis.z
		_rig.set("yaw", float(_rig.get("yaw")) + angle_difference(atan2(-now.x, -now.z), atan2(-to.x, -to.z)))
		_rig.set("pitch", float(_rig.get("pitch")) + (asin(to.y) - asin(now.y)))
		await get_tree().process_frame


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
