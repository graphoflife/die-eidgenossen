extends Node
## Open tools/bomb_test.tscn and press F6. Bombs in their lane: thrown, laid down,
## one after the other, against rock, people, trees and loose things; children are never hit.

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
	_hall.go_to(&"bomb")
	await _wait(1.0)
	_player = get_tree().get_first_node_in_group(&"player")
	_rig = _player.get_node(^"CameraRig")
	_lane = _hall.lane(&"bomb")
	_errors.take()
	_hall.choose(&"bomb", Bomb.FUSE)
	await _throws()
	await _wall()
	await _child()
	await _chain()
	await _tree()
	await _own_foot()
	_hall.choose(&"bomb", Bomb.LANDS)
	await _lands()
	_hall.choose(&"bomb", Bomb.FUSE)
	await _by_hand()
	var errors: Array = _errors.take()
	_check("no errors", errors.is_empty(), "%s" % [errors.slice(0, 3)])
	print("bomb test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _throws() -> void:
	await _put(Vector3(-4.4, 0, -5.0))
	_check("a bomb in the hand", _bombing() != null and _bombing().has_bomb(), "")
	await _look_at(Vector3(-4.4, 0.2, -12.3))
	var last: Array[Bomb] = []
	_bombing().thrown.connect(func(bomb: Bomb) -> void: last.append(bomb))
	Input.action_press(&"use")
	await _wait(0.4)
	_check("the arc shows", _bombing().get(&"_arc").visible, "")
	Input.action_release(&"use")
	await _wait(0.1)
	_check("thrown and lit", last.size() == 1 and last[0].is_lit(), "")
	await _wait(0.6)
	_check("the next one is there", _bombing().has_bomb(), "")
	await _wait(1.0)
	var people: Array[Figure] = _people()
	_check("nobody lies before it bursts", people.all(func(one: Figure) -> bool: return not one.blow.is_down()), "")
	await _wait(1.0)
	var down: int = people.filter(func(one: Figure) -> bool: return one.blow.is_down()).size()
	_check("throws people", down >= 2, "%d of %d lie" % [down, people.size()])
	await _wait(1.2)
	var heights: Array = people.map(func(one: Figure) -> float: return one.blow.held().origin.y)
	_check("they come down on the ground", heights.all(func(high: float) -> bool: return absf(high) < 0.05), "%s" % [heights])
	await _put(Vector3(4.6, 0, -6.0))
	await _look_at(Vector3(4.6, 0.1, -12.6))
	await _throw()
	await _wait(3.2)
	_check("throws the boxes about", int(str(_lane.numbers()[0][1])) >= 8, str(_lane.numbers()[0][1]))


func _wall() -> void:
	await _put(Vector3(0, 0, -30.2))
	var wall: RockWall = _lane.get(&"_wall")
	await _tap(&"aim")
	await _wait(0.2)
	await _put(Vector3(0, 0, -20.0))
	await _wait(3.0)
	_check("one bomb opens more than one layer", wall.stages_done >= 2, "%d of %d" % [wall.stages_done, wall.stages])


func _child() -> void:
	var child: Figure = Figure.new()
	child.look = FigureLook.new()
	child.look.childlike = 1.0
	child.position = Vector3(0, 0, -14.0)
	_lane.get(&"_loose").add_child(child)
	await _wait(0.3)
	child.wake()
	Blast.at(_lane, child.global_position + Vector3(0.6, 0.2, 0.0), null)
	await _wait(0.1)
	_check("a child is not hit", child.blow.life == FigureBlow.LIFE and not child.blow.is_down(), "")
	await _wait(1.0)
	_check("and stands", not child.blow.is_down(), "")
	child.queue_free()


func _chain() -> void:
	_lane.put_back()
	await _wait(0.4)
	await _put(Vector3(0, 0, -12.0))
	var row: Array[Node] = _lane.find_children("*", "Bomb", true, false)
	var before: int = row.size()
	(row[0] as Bomb).light(0.1)
	await _wait(1.6)
	var left: int = _lane.find_children("*", "Bomb", true, false).size()
	_check("they light each other", before == 5 and left == 0, "%d, then %d" % [before, left])


func _tree() -> void:
	_lane.put_back()
	await _wait(0.4)
	Blast.at(_lane, _lane.to_global(Vector3(-5.4, 0.2, -21.0)), null)
	await _wait(0.3)
	var trees: Array[Node] = _lane.find_children("*", "StruckTree", true, false)
	_check("fells trees", trees.any(func(tree: StruckTree) -> bool: return not tree.still_stands()), "")
	await _wait(2.5)


func _own_foot() -> void:
	await _put(Vector3(0, 0, -9.0))
	_player.life.left = 5.0
	await _wait(1.5)
	var from: Vector3 = _player.global_position
	await _tap(&"aim")
	var highest: float = 0.0
	for i: int in 200:
		await get_tree().process_frame
		highest = maxf(highest, _player.global_position.y)
	_check("the own bomb throws, but does not kill", _player.life.left > 1.0 and _player.global_position.distance_to(from) > 0.8, "hearts %.1f, %.1f m away, %.1f m high" % [_player.life.left, _player.global_position.distance_to(from), highest])
	await _wait(1.0)


func _lands() -> void:
	_lane.put_back()
	await _wait(0.4)
	await _put(Vector3(-4.4, 0, -4.5))
	await _look_at(Vector3(-4.4, 0.9, -13.0))
	await _throw()
	await _wait(1.0)
	_check("B bursts where it lands", _people().any(func(one: Figure) -> bool: return one.blow.is_down()), "")
	await _wait(1.0)


## Without the bag: taken from the ground, thrown like any other thing.
func _by_hand() -> void:
	_lane.put_back()
	_player.put_away()
	await _wait(0.4)
	await _put(Vector3(2.6, 0, -21.2), false)
	await _tap(&"interact")
	await _wait(0.5)
	var bomb := _player.hands.things[1] as Bomb
	_check("taken from the ground, unlit", bomb != null and not bomb.is_lit(), "")
	if bomb == null:
		return
	await _put(Vector3(0, 0, -10.0), false)
	await _look_at(Vector3(0, 0.1, -20.0))
	Input.action_press(&"use")
	await _wait(0.5)
	Input.action_release(&"use")
	await _wait(0.1)
	_check("thrown, it burns", is_instance_valid(bomb) and bomb.is_lit(), "")
	await _wait(2.6)
	_check("and is gone", not is_instance_valid(bomb), "")


# --- Helpers --------------------------------------------------------------------

func _bombing() -> Bombing:
	return _player.skill as Bombing


func _people() -> Array[Figure]:
	var all: Array[Figure] = []
	for one: Node in (_lane.get(&"_loose") as Node).get_children():
		if one is Figure:
			all.append(one)
	return all


func _put(at: Vector3, with_bombs: bool = true) -> void:
	_player.put_at(_lane.to_global(at) + Vector3.UP * 0.05, 0.0)
	await _wait(0.2)
	if with_bombs and _bombing() == null:
		_player.gear.choose(&"bomb")
		_player.gear.draw()
	await _wait(0.4)


func _look_at(at: Vector3) -> void:
	var goal: Vector3 = _lane.to_global(at)
	var eye: Camera3D = _rig.get_node(^"Arm/Camera")
	for i: int in 30:
		var to: Vector3 = (goal - eye.global_position).normalized()
		var now: Vector3 = -eye.global_basis.z
		_rig.set("yaw", float(_rig.get("yaw")) + angle_difference(atan2(-now.x, -now.z), atan2(-to.x, -to.z)))
		_rig.set("pitch", float(_rig.get("pitch")) + (asin(to.y) - asin(now.y)))
		await get_tree().process_frame


func _throw() -> void:
	Input.action_press(&"use")
	await _wait(0.3)
	Input.action_release(&"use")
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
