extends Node
## Open tools/log_test.tscn and press F6. Fells trees in the lab with the axe
## in the hand and walks on them: up from beside, and across the gap.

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
	hall.go_to(&"felling")
	await _wait(1.0)
	_player = get_tree().get_first_node_in_group(&"player")
	_lane = hall.lane(&"felling")
	await _over_the_gap()
	await _on_the_floor()
	print("log test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _over_the_gap() -> void:
	var tree: StruckTree = _nearest(Vector3(0, 2.4, -31.2))
	var blows: int = await _fell(tree, Vector3(0, 2.4, -29.8))
	_check("a few blows fell the spruce", tree.state == StruckTree.State.LIES, "%d" % blows)
	var beyond: Vector3 = tree._point(tree._top)
	_check("it falls straight away from the axe", tree.way.dot(Vector3.FORWARD) > 0.99, str(tree.way))
	_check("it reaches over 9 m of gap", beyond.z < -43.5, "ends at %.1f" % beyond.z)
	var on: Vector3 = tree._point(lerpf(tree._split, tree._top, 0.06))
	_player.gear.sheathe()
	_put(Vector3(on.x - _lane.position.x + 1.6, 2.4, on.z), PI * 0.5)
	await _wait(0.5)
	await _walk_on(on)
	_check("from beside the stump one walks up on it", _player.is_on_floor() and _player.global_position.y > on.y + 0.1, "%.2f m over the block" % (_player.global_position.y - 2.4))
	var lowest: float = INF
	Input.action_press(&"move_forward")
	for i: int in 900:
		await get_tree().process_frame
		lowest = minf(lowest, _player.global_position.y)
		var rig: Node3D = _player.get_node(^"CameraRig")
		var goal: Vector3 = tree._point(tree._top) if _player.global_position.z > beyond.z + 1.0 else Vector3(_lane.position.x, 0, -48)
		var to: Vector3 = goal - _player.global_position
		rig.set("yaw", atan2(-to.x, -to.z))
		if _player.global_position.z < -46.0:
			break
	Input.action_release(&"move_forward")
	_check("one walks over it to the other side", _player.global_position.z < -45.5 and lowest > 2.0, "at %.1f, never lower than %.1f m" % [_player.global_position.z, lowest])


func _on_the_floor() -> void:
	var tree: StruckTree = _nearest(Vector3(0, 0, -10.0))
	await _fell(tree, Vector3(0, 0, -8.5))
	_check("the beech lies", tree.state == StruckTree.State.LIES, "")
	var on: Vector3 = tree._point(lerpf(tree._split, tree._top, 0.3))
	_player.gear.sheathe()
	_put(Vector3(on.x - _lane.position.x + 1.6, 0.05, on.z), PI * 0.5)
	await _wait(0.4)
	await _walk_on(on)
	_check("one walks up on a lying trunk and stands there", _player.is_on_floor() and _player.global_position.y > 0.3, "%.2f m high, %.2f m off its middle" % [_player.global_position.y, absf(_player.global_position.x - on.x)])


## Straight at the trunk without any other key; stops above its middle.
func _walk_on(on: Vector3) -> void:
	Input.action_press(&"move_forward")
	for i: int in 180:
		await get_tree().process_frame
		if Vector2(_player.global_position.x - on.x, _player.global_position.z - on.z).length() < 0.2:
			break
	Input.action_release(&"move_forward")
	await _wait(0.8)


func _fell(tree: StruckTree, from: Vector3) -> int:
	_put(from, 0.0)
	await _wait(0.4)
	_player.gear.choose(&"axe")
	_player.gear.draw()
	await _wait(0.5)
	var blows: int = 0
	while tree.state == StruckTree.State.STANDS and blows < 16:
		Input.action_press(&"use")
		await _wait(0.06)
		Input.action_release(&"use")
		await _wait(0.9)
		blows += 1
	for i: int in 400:
		await get_tree().process_frame
		if tree.state == StruckTree.State.LIES:
			break
	return blows


func _nearest(at: Vector3) -> StruckTree:
	var best: StruckTree = null
	for node: Node in get_tree().get_nodes_in_group(StruckTree.GROUP):
		var tree := node as StruckTree
		if best == null or tree._stand.origin.distance_to(_lane.to_global(at)) < best._stand.origin.distance_to(_lane.to_global(at)):
			best = tree
	return best


func _put(at: Vector3, turn: float) -> void:
	_player.put_at(_lane.to_global(at + Vector3.UP * 0.05), turn)


func _wait(seconds: float) -> void:
	for i: int in int(seconds * 60.0):
		await get_tree().process_frame


func _check(what: String, fine: bool, detail: String) -> void:
	_failures += 0 if fine else 1
	print("%s  %s   %s" % ["ok  " if fine else "FAIL", what, detail])
