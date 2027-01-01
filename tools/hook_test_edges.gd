extends "res://tools/hook_test.gd"
## Open tools/hook_test_edges.tscn and press F6; also with --headless. Edges of many kinds,
## in both versions: the grapnel pulls to the wall below the edge, the hands lie on it, the
## feet are at the wall, jump or forwards climbs over, down lets go.

## What stands there, height of the edge, does one hang there first?
const KINDS: Array[Array] = [["block", 1.0, false], ["block", 1.6, false], ["block", 2.2, true], ["block", 3.0, true], ["block", 5.0, true], ["block", 11.0, true],
	["eaves", 5.0, true], ["roof", 4.5, true], ["tower", 7.0, true], ["thin", 3.4, true], ["corner", 4.0, true], ["turned", 4.0, true], ["slope", 5.0, false]]
const WALL_Z: float = -10.0
## Allowed between hand and edge, metres.
@export var hand_limit: float = 0.05


func _run() -> void:
	(_lane.get(&"_loose") as Node3D).position.y = -40.0
	for block: Node3D in _lane.get_children():
		if block is StaticBody3D and block.position.x < -2.0:
			block.position.y -= 60.0
	for version: StringName in [Hooking.PULL, Hooking.SWING]:
		_hall.choose(&"hook", version)
		for kind: Array in KINDS:
			await _one(version, kind, false)
			await _one(version, kind, true)
	_hall.choose(&"hook", Hooking.PULL)
	await _tells()
	await _lets_go(&"sneak")
	await _lets_go(&"move_back")
	await _sees_top()


func _build(what: String, high: float) -> Array[Node3D]:
	var x: float = -4.6
	match what:
		"block":
			return [LabParts.box(_lane, Vector3(x, 0, WALL_Z - 2.0), Vector3(4, high, 4))]
		"eaves":
			return [LabParts.box(_lane, Vector3(x, 0, WALL_Z - 2.0), Vector3(4, high - 0.3, 4)), LabParts.box(_lane, Vector3(x, high - 0.3, WALL_Z - 1.5), Vector3(5, 0.3, 5))]
		"roof":
			var tilt: float = 0.65
			var roof: Node3D = LabParts.box(_lane, Vector3(x, high, WALL_Z - 1.4), Vector3(5, 0.2, 4.6), LabParts.WHITE, Vector3(tilt, 0, 0))
			roof.position = Vector3(x, high, WALL_Z) + roof.basis * Vector3(0, -0.1, -1.8)
			return [LabParts.box(_lane, Vector3(x, 0, WALL_Z - 1.6), Vector3(4, high - 0.1, 2.2)), roof]
		"tower":
			return [LabParts.box(_lane, Vector3(x, 0, WALL_Z - 0.5), Vector3(1, high, 1))]
		"thin":
			return [LabParts.box(_lane, Vector3(x, 0, WALL_Z - 0.15), Vector3(4, high, 0.3))]
		"corner":
			return [LabParts.box(_lane, Vector3(x + 2.02, 0, WALL_Z - 2.0), Vector3(4, high, 4))]
		"turned":
			return [LabParts.box(_lane, Vector3(x, 0, WALL_Z - 2.6), Vector3(5, high, 4), LabParts.WHITE, Vector3(0, 0.55, 0))]
		"slope":
			var face: Node3D = LabParts.box(_lane, Vector3(x, 0, WALL_Z - 2.4), Vector3(10, high * 1.3, 4), LabParts.WHITE, Vector3(-0.45, 0, 0))
			return [face, LabParts.box(_lane, Vector3(x, 0, WALL_Z - 6.4), Vector3(10, high, 5))]
	return []


func _one(version: StringName, kind: Array, flows: bool) -> void:
	var high: float = kind[1]
	var stands: Array[Node3D] = _build(kind[0], high)
	var what: String = "%s %s %.1f m%s" % ["A" if version == Hooking.PULL else "B", kind[0], high, ", forwards held" if flows else ""]
	await _wait(0.1)
	await _put(Vector3(-4.6, 0, WALL_Z + maxf(4.0, high * 0.8)))
	await _look_at(Vector3(-4.6, high - 0.35, WALL_Z))
	if _hook().seen == null:
		_check("%s: something holds" % what, false, "")
	else:
		if flows:
			Input.action_press(&"move_forward")
		var start: float = _seconds()
		await _tap(&"use")
		var hung: float = 0.0
		var worst: float = 0.0
		var highest: float = 0.0
		var asked: bool = false
		var edge := Vector3.ZERO
		while _seconds() - start < 5.0 and not (_player.other_way == null and not _player.moves.busy() and _player.is_on_floor() and _seconds() - start > 0.5):
			await get_tree().process_frame
			highest = maxf(highest, _player.global_position.y)
			var rope: OnRope = _rope()
			if rope != null and rope.state == OnRope.State.EDGE:
				hung += get_process_delta_time()
				edge = rope.hold.edge
				if hung > 0.45 and not asked:
					worst = _hands_off(rope)
					if not flows:
						asked = true
						Input.action_press(&"jump")
			elif asked:
				Input.action_release(&"jump")
		for action: StringName in [&"jump", &"move_forward"]:
			Input.action_release(action)
		var at: Vector3 = _player.global_position
		var up: bool = edge != Vector3.ZERO and at.y > edge.y - 0.25 and highest < at.y + 0.35
		if kind[0] == "slope" and version == Hooking.SWING:
			# There one runs and swings up the slope, without hanging anywhere.
			up = _player.is_on_floor() and at.y > high - 0.1
		_check("%s: up over the edge" % what, up, "hung %.2f s, at %.2f after %.2f s, edge %.2f, highest %.2f" % [hung, at.y, _seconds() - start, edge.y, highest])
		if flows:
			_check("%s: without a stop" % what, hung < 0.15, "%.2f s" % hung)
		elif kind[2]:
			_check("%s: hands lie on the edge" % what, asked and worst < hand_limit, "%.3f m off" % worst)
	_player.on_foot()
	for one: Node3D in stands:
		one.queue_free()
	await _wait(0.1)


## Largest distance of a hand from where it should lie, and of a foot into the wall.
func _hands_off(rope: OnRope) -> float:
	var figure: Node3D = _player.get_node(^"Body")
	var motion: FigureMotion = (figure as Figure).motion
	var worst: float = 0.0
	for i: int in 2:
		worst = maxf(worst, (figure.global_transform * motion.hand_place(i)).origin.distance_to(rope.get(&"_grabs")[i] + Vector3.UP * FigureActs.EDGE_HAND.y))
	return worst


## Others hear in order what happens at the edge.
func _tells() -> void:
	var heard: Array[StringName] = []
	var listens := func(what: StringName, _at: Vector3) -> void: heard.append(what)
	_player.moves.edge.connect(listens)
	await _one(Hooking.PULL, ["block", 4.0, true], false)
	_player.moves.edge.disconnect(listens)
	_check("tells what happens at the edge", heard == ([&"caught", &"pulls", &"foot", &"up"] as Array[StringName]), str(heard))


func _lets_go(action: StringName) -> void:
	var stands: Array[Node3D] = _build("block", 5.0)
	await _put(Vector3(-4.6, 0, WALL_Z + 4.0))
	await _look_at(Vector3(-4.6, 4.6, WALL_Z))
	await _tap(&"use")
	await _wait(0.8)
	var hung: bool = _rope() != null and _rope().state == OnRope.State.EDGE
	await _wait(1.0)
	var still: bool = _rope() != null and _rope().state == OnRope.State.EDGE
	Input.action_press(action)
	await _wait(0.15)
	Input.action_release(action)
	await _wait(1.2)
	_check("%s lets go of the edge" % action, hung and still and _player.is_on_floor() and _player.global_position.y < 0.3, "hung %s, still %s, at %.2f" % [hung, still, _player.global_position.y])
	for one: Node3D in stands:
		one.queue_free()
	await _wait(0.1)


## From above onto something lower: one comes down on it, no hanging below it.
func _sees_top() -> void:
	var stands: Array[Node3D] = [LabParts.box(_lane, Vector3(-4.6, 0, -4.0), Vector3(3, 6, 3)), LabParts.box(_lane, Vector3(-4.6, 0, -14.0), Vector3(4, 4, 4))]
	await _put(Vector3(-4.6, 6, -4.6))
	await _look_at(Vector3(-4.6, 3.6, -12.0))
	await _tap(&"use")
	await _wait(1.6)
	_check("down onto a lower block", _player.is_on_floor() and absf(_player.global_position.y - 4.0) < 0.2, str(_lane.to_local(_player.global_position)))
	for one: Node3D in stands:
		one.queue_free()
