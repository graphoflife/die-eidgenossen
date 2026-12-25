extends Node
## Open tools/swing_test.tscn and press F6. Swings in the ring of the lab: wins
## with two throws, loses by doing nothing, and always gets free again.

var _failures: int = 0
var _player: Player
var _lane: LabLane


func _ready() -> void:
	Options.for_tools = true
	HowTo.at_boards = false
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	get_tree().change_scene_to_file(Journey.SCENES[&"lab"])
	while get_tree().get_first_node_in_group(&"lab") == null:
		await get_tree().process_frame
	await _wait(1.0)
	var hall: LabHall = get_tree().get_first_node_in_group(&"lab")
	hall.go_to(&"swinging")
	await _wait(1.0)
	_player = get_tree().get_first_node_in_group(&"player")
	_lane = hall.lane(&"swinging")
	await _win()
	await _lose()
	await _strength()
	await _put_back_while_held()
	print("swing test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _win() -> void:
	var bout: Wrestling = await _walk_up()
	_check("walking up to him is enough to grip", bout != null, "")
	if bout == null:
		return
	var ended: Array[bool] = []
	bout.bout_over.connect(func(won: bool) -> void: ended.append(won))
	var seconds: float = 0.0
	while ended.is_empty() and seconds < 60.0:
		if bout.state == Wrestling.State.HOLD:
			Input.action_press(&"move_right")
			if bout.other.totters():
				Input.action_press(&"use")
				await _wait(0.06)
				Input.action_release(&"use")
		await _wait(0.05)
		seconds += 0.05
	Input.action_release(&"move_right")
	await _wait(0.5)
	_check("two throws win", ended == [true] and _lane.get(&"_won") == 1, "after about %.0f s" % seconds)
	_check("and both are free and stand", _is_free(), "")
	var from: Vector3 = _player.global_position
	Input.action_press(&"move_back")
	await _wait(1.6)
	Input.action_release(&"move_back")
	_check("one walks away", _player.global_position.distance_to(from) > 2.0, "%.1f m" % _player.global_position.distance_to(from))


func _lose() -> void:
	var bout: Wrestling = await _walk_up()
	if bout == null:
		_check("he grips again", false, "")
		return
	bout.other.patience = 2.0
	for i: int in 1500:
		await get_tree().process_frame
		if _player.skill == null:
			break
	_check("who does nothing loses", _lane.get(&"_lost") == 1, "")
	await _wait(0.4)
	_check("and is free again", _is_free(), "")


## The other version: quick presses alone, no stick, no moment to wait for.
func _strength() -> void:
	var before: StringName = _lane.chosen()
	_lane.choose_version(Wrestling.WAYS[1])
	var bout: Wrestling = await _walk_up()
	if bout == null:
		_check("he grips in the version with strength", false, "")
		_lane.choose_version(before)
		return
	var ended: Array[bool] = []
	bout.bout_over.connect(func(won: bool) -> void: ended.append(won))
	var presses: int = 0
	for i: int in 400:
		if not ended.is_empty():
			break
		if bout.state == Wrestling.State.HOLD:
			Input.action_press(&"use")
			presses += 1
			await _wait(0.06)
			Input.action_release(&"use")
		await _wait(0.12)
	_check("quick presses alone win", ended == [true], "%d presses for two throws" % presses)
	await _wait(0.5)
	_check("and both are free after strength", _is_free(), "")
	_lane.choose_version(before)


func _put_back_while_held() -> void:
	var gripped: bool = await _walk_up() != null
	_lane.hall.put_back(&"swinging")
	await _wait(0.6)
	_check("putting the lane back lets go", gripped and _player.skill == null and not _player.rooted and _player.get_node(^"Body").global_basis.y.y > 0.93, "gripped %s, free %s" % [gripped, _player.skill == null])


func _walk_up() -> Wrestling:
	_put(Vector3(0, 0, -5.0), 0.0)
	await _wait(0.5)
	var he: Wrestler = _lane.get(&"_wrestler")
	Input.action_press(&"move_forward")
	for i: int in 400:
		await get_tree().process_frame
		var to: Vector3 = he.global_position - _player.global_position
		_player.get_node(^"CameraRig").set("yaw", atan2(-to.x, -to.z))
		if _player.skill is Wrestling:
			break
	Input.action_release(&"move_forward")
	return _player.skill as Wrestling


func _is_free() -> bool:
	var body: Node3D = _player.get_node(^"Body")
	var he: Wrestler = _lane.get(&"_wrestler")
	return _player.skill == null and not he.busy and body.global_basis.y.y > 0.93 and he.global_basis.y.y > 0.93


func _put(at: Vector3, turn: float) -> void:
	_player.put_at(_lane.to_global(at + Vector3.UP * 0.05), turn)


func _wait(seconds: float) -> void:
	for i: int in int(seconds * 60.0):
		await get_tree().process_frame


func _check(what: String, fine: bool, detail: String) -> void:
	_failures += 0 if fine else 1
	print("%s  %s   %s" % ["ok  " if fine else "FAIL", what, detail])
