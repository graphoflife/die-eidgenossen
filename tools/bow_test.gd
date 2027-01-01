extends Node
## Open tools/bow_test.tscn and press F6. Shoots in the lane of the bow with
## all three versions: the dot on the middle must hit the middle, and a jug breaks.

## The disc the dot stays on.
var _follows: TargetDisc = null
var _failures: int = 0
var _player: Player
var _lane: LabLane


func _ready() -> void:
	Options.for_tools = true
	# Not what the player has chosen in the settings.
	Options.fight_way = &"guard"
	Options.bow_way = &"steady"
	HowTo.at_boards = false
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	get_tree().change_scene_to_file(Journey.SCENES[&"lab"])
	while get_tree().get_first_node_in_group(&"lab") == null:
		await get_tree().process_frame
	await _wait(1.0)
	var hall: LabHall = get_tree().get_first_node_in_group(&"lab")
	hall.go_to(&"bow")
	await _wait(1.0)
	_player = get_tree().get_first_node_in_group(&"player")
	_lane = hall.lane(&"bow")
	for version: StringName in BowWay.ALL:
		await _middle(version)
	await _far_and_moving()
	await _crossbow()
	await _jug()
	_lane.hall.choose(&"bow", BowWay.ALL[0])
	print("bow test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


## The disc at 10 metres and the one at 20.
func _middle(version: StringName) -> void:
	_lane.hall.choose(&"bow", version)
	for disc: Array in [[-5.6, 10.0], [-2.6, 20.0]]:
		_lane.put_back()
		await _wait(0.3)
		var goal := Vector3(disc[0], 1.35, -2.4 - disc[1])
		# One stands so that this disc is also the nearest: version B chooses by itself.
		await _shoot(goal, Vector3(disc[0], 0, goal.z + 7.5), 2.4 if version == &"strong" else 0.9, version == &"strong")
		_check("%s: the disc at %d m, in the middle" % [version, disc[1]], _lane.get(&"_points") == 4, "%d points with %d arrow" % [_lane.get(&"_points"), _lane.get(&"_shots")])


## From the line: the disc at 40 metres, and the one that moves, with the dot on
## it all the time, as a player holds it.
func _far_and_moving() -> void:
	for version: StringName in BowWay.ALL:
		_lane.hall.choose(&"bow", version)
		_lane.put_back()
		await _wait(0.3)
		if version != &"quick":
			await _shoot(Vector3(0.4, 1.35, -42.4), Vector3(0.4, 0, -2.4), 2.8 if version == &"strong" else 0.9, version == &"strong")
			_check("%s: the disc at 40 m, in the middle" % version, _lane.get(&"_points") == 4, "%d points" % _lane.get(&"_points"))
		var moving: TargetDisc = null
		for one: Node in _lane.find_children("*", "TargetDisc", true, false):
			if (one as TargetDisc).swing > 0.0:
				moving = one
		var hits: int = 0
		for i: int in 3:
			var before: int = _lane.get(&"_shots")
			_follows = moving
			await _shoot(Vector3(4.6, 1.35, -27.4), Vector3(4.6, 0, -17.0), 2.4 if version == &"strong" else 0.9 + i * 0.3, version == &"strong")
			_follows = null
			hits += int(_lane.get(&"_shots")) - before
		_check("%s: the disc that moves" % version, hits >= 2, "%d of 3 from 10 m" % hits)


func _crossbow() -> void:
	_lane.hall.choose(&"bow", &"steady")
	for disc: Array in [[-5.6, 10.0], [0.4, 40.0]]:
		_lane.put_back()
		await _wait(0.3)
		_put(Vector3(disc[0], 0, -2.4), 0.0)
		_player.gear.choose(&"crossbow")
		_player.gear.draw()
		await _wait(0.4)
		Input.action_press(&"use")
		await _wait(1.6)
		Input.action_release(&"use")
		await _wait(0.2)
		var eye: Camera3D = _player.get_node(^"CameraRig/Arm/Camera")
		for i: int in 40:
			await get_tree().process_frame
			var to: Vector3 = _lane.to_global(Vector3(disc[0], 1.35, -2.4 - disc[1])) - eye.global_position
			_player.get_node(^"CameraRig").set("yaw", atan2(-to.x, -to.z))
			_player.get_node(^"CameraRig").set("pitch", atan2(to.y, Vector2(to.x, to.z).length()))
		Input.action_press(&"use")
		await _wait(0.06)
		Input.action_release(&"use")
		await _wait(1.0)
		_check("crossbow: the disc at %d m" % disc[1], _lane.get(&"_points") == 4, "%d points" % _lane.get(&"_points"))


func _pieces() -> int:
	return get_tree().root.find_children("*", "LoosePiece", true, false).size()


func _jug() -> void:
	_lane.hall.choose(&"bow", &"steady")
	_lane.put_back()
	await _wait(0.3)
	# The crystal in the lane of the boomerang always lies there.
	var before: int = _pieces()
	await _shoot(Vector3(3.1, 2.08, -14.4), Vector3(3.4, 0, -8.0), 0.9, false)
	var shards: int = _pieces() - before
	_check("a jug breaks into shards", shards == HangingTarget.SHARDS, "%d" % shards)
	await _wait(8.0)
	shards = _pieces() - before
	_check("and the shards are gone after a while", shards == 0, "%d" % shards)


## arcs: the row of dots shows the fall, so one aims by the dots, as a player does.
func _shoot(goal: Vector3, from: Vector3, holds: float, arcs: bool) -> void:
	_put(from, 0.0)
	_player.gear.choose(&"bow")
	_player.gear.draw()
	await _wait(0.4)
	Input.action_press(&"use")
	var eye: Camera3D = _player.get_node(^"CameraRig/Arm/Camera")
	var rig: Node3D = _player.get_node(^"CameraRig")
	var world: Vector3 = _lane.to_global(goal)
	var higher: float = 0.0
	var aside: float = 0.0
	for i: int in int(holds * 60.0):
		await get_tree().process_frame
		if _follows != null:
			world = _follows.global_position
		var to: Vector3 = world + Vector3(aside, 0, 0) - eye.global_position
		rig.set("yaw", atan2(-to.x, -to.z))
		rig.set("pitch", atan2(to.y + higher, Vector2(to.x, to.z).length()))
		var skill := _player.skill as Archery
		if arcs and skill != null and not skill.hud.arc.is_empty():
			aside += clampf(world.x - skill.hud.arc[-1].x, -0.5, 0.5) * 0.12
			higher += clampf(world.y - skill.hud.arc[-1].y, -0.5, 0.5) * 0.12
	Input.action_release(&"use")
	# The slow arrow of C is under way for more than a second.
	await _wait(1.8 if arcs else 0.8)


func _put(at: Vector3, turn: float) -> void:
	_player.put_at(_lane.to_global(at + Vector3.UP * 0.05), turn)


func _wait(seconds: float) -> void:
	for i: int in int(seconds * 60.0):
		await get_tree().process_frame


func _check(what: String, fine: bool, detail: String) -> void:
	_failures += 0 if fine else 1
	print("%s  %s   %s" % ["ok  " if fine else "FAIL", what, detail])
