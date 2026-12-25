extends Node
## Nobody gets out of the valley over its walls, and nobody is stuck outside of them.
## Open valley_rim_test.tscn (with the grapnel), _2 or _3 (on foot), press F6; also with --headless, all at once.

@export var part: int = 1

var _failures: int = 0
var _player: Player
var _rig: Node3D
var _shape: ValleyShape


func _ready() -> void:
	Options.for_tools = true
	Device.kind = Device.Kind.PAD
	var world: Node = (load("res://scenes/valley.tscn") as PackedScene).instantiate()
	add_child(world)
	_player = world.get_node("Player")
	_rig = _player.get_node("CameraRig")
	_shape = TerrainShape.shared() as ValleyShape
	await _wait(1.0)
	if part == 1:
		# The whole way in one go: up the wall, round the south end, down to the closed road.
		for degrees: float in [160.0, 172.0]:
			await _climb_round(degrees)
	elif part == 2:
		await _go_round_on_foot()
	else:
		await _stand_outside()
	print("valley rim test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _go_round_on_foot() -> void:
	var well: Vector2 = ValleyPlan.point("well")
	# From the top of the heap down to the closed road.
	for z: float in [6.0, 32.0]:
		await _put(well)
		await _wait(1.0)
		await _run(Vector2(-300.0, z), ValleyPlan.point("road_out"), 10.0)
		_check("from the top of the rockfall at z %d" % z, _is_inside(), "ends at %s" % _player.global_position)
	# From the wall straight to the far mouth of the passage, and into the cave of the toll.
	for goal: Vector2 in [Vector2(-305.5, 20.0), ValleyPlan.point("toll_cave")]:
		await _put(well)
		await _wait(1.0)
		await _put(Vector2(-330.0, 66.0))
		await _wait(0.5)
		await _put(goal)
		await _wait(2.0)
		_check("over the wall to %s" % goal, _is_inside(), "ends at %s" % _player.global_position)
	await _put(Vector2(-299.0, 0.0))
	var on_top: Vector3 = _player.global_position
	await _wait(3.0)
	_check("standing on top of the rockfall", _player.global_position.distance_to(on_top) < 1.5, "%.1f m above the square, moved %.2f m" % [on_top.y - ValleyShape.LEVEL, _player.global_position.distance_to(on_top)])
	# From the walls beside the rockfall down to the closed road.
	for from: Vector2 in [Vector2(-312, -30), Vector2(-312, 62), Vector2(-318, -48)]:
		await _put(well)
		await _run(from, ValleyPlan.point("road_out"), 14.0)
		_check("down from the wall at %s" % from, _is_inside(), "ends at %s" % _player.global_position)


func _stand_outside() -> void:
	var well: Vector2 = ValleyPlan.point("well")
	# Hollows outside.
	for from: Vector2 in [Vector2(82, 320), Vector2(367, -176), Vector2(-330, 200)]:
		await _put(well)
		await _wait(1.0)
		await _put(from)
		await _wait(2.5)
		_check("outside at %s" % from, _is_inside(), "ends at %s" % _player.global_position)
	# Straight over the rockfall: the stones roll away.
	for z: float in [4.0, -14.0, 34.0]:
		await _put(well)
		await _wait(1.0)
		var from := Vector2(-287.0, z)
		await _put(from)
		var furthest: float = await _run(from, Vector2(-330, z), 8.0)
		_check("over the rockfall at z %d" % z, _is_inside(), "furthest x %.1f, ends at %s" % [furthest, _player.global_position])
	# On the walls one may stand and look out.
	var top: Vector2 = ValleyPlan.point("cliff_top")
	await _put(top)
	await _wait(3.0)
	_check("on top of the cliff", Vector2(_player.global_position.x, _player.global_position.z).distance_to(top) < 2.0, "stands at %s" % _player.global_position)


## Throws the grapnel up the wall until nothing above holds any more, then runs over the crest to the road behind the rockfall.
func _climb_round(degrees: float) -> void:
	var way := Vector2.from_angle(deg_to_rad(degrees))
	var foot := Vector2.ZERO
	for far: int in range(150, 400, 4):
		foot = ValleyShape.MIDDLE + way * far
		if _shape.height_at(foot.x + way.x * 20.0, foot.y + way.y * 20.0) > _shape.height_at(foot.x, foot.y) + 12.0:
			break
	await _put(foot)
	await _wait(1.0)
	var thrown: int = 0
	var highest: float = -INF
	var idle: int = 0
	for i: int in 24:
		_player.gear.choose(&"hook")
		if _player.skill == null:
			_player.gear.draw()
		var found: bool = false
		for pitch: float in [0.9, 0.7, 0.5, 0.3]:
			_rig.set("yaw", atan2(-way.x, -way.y))
			_rig.set("pitch", pitch)
			await _wait(0.15)
			var hook := _player.skill as Hooking
			if hook != null and hook.seen != null and hook.seen.at.y > _player.global_position.y + 2.5:
				found = true
				break
		idle = 0 if found else idle + 1
		if idle > 4:
			break
		if found:
			thrown += 1
			Input.action_press(&"use")
			await _wait(0.05)
			Input.action_release(&"use")
			await _wait(1.3)
		else:
			await _go(_flat() + way * 30.0, 1.2)
		highest = maxf(highest, _player.global_position.y)
		if _shape._distance_to_floor(_flat()) > float(_shape._wall_towards(degrees)[1]):
			break
	if _player.other_way != null:
		_player.on_foot()
	var top: Vector3 = _player.global_position
	await _go(ValleyPlan.point("road_out"), 25.0)
	await _wait(2.0)
	_check("up the wall at %d degrees and round to the road, in one go" % degrees, _is_inside() and highest > ValleyShape.LEVEL + 30.0, "%d throws from %s, up to %.0f m above the square, top %s, ends at %s" % [thrown, Vector2i(foot), highest - ValleyShape.LEVEL, Vector3i(top), Vector3i(_player.global_position)])


func _flat() -> Vector2:
	return Vector2(_player.global_position.x, _player.global_position.z)


func _is_inside() -> bool:
	var at: Vector3 = _player.global_position
	return not _shape.is_outside(at) and not _shape.is_behind_rockfall(at)


## Returns the smallest x on the way.
func _run(from: Vector2, to: Vector2, seconds: float) -> float:
	await _put(from)
	return await _go(to, seconds)


func _go(to: Vector2, seconds: float) -> float:
	var smallest: float = INF
	var stood: int = 0
	var last := Vector3.INF
	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	for i: int in int(seconds * 60.0):
		var on: Vector2 = to - Vector2(_player.global_position.x, _player.global_position.z)
		_rig.set("yaw", atan2(-on.x, -on.y))
		await get_tree().physics_frame
		smallest = minf(smallest, _player.global_position.x)
		# Stands before something: no use in going on for long.
		stood = 0 if _player.global_position.distance_to(last) > 0.01 else stood + 1
		last = _player.global_position
		if stood > 90:
			break
	Input.action_release(&"run")
	Input.action_release(&"move_forward")
	await _wait(1.5)
	return smallest


func _put(at: Vector2) -> void:
	var ground := Vector3(at.x, _shape.height_at(at.x, at.y) if absf(at.x) < 500.0 else 0.0, at.y)
	# On the stones, not inside of them.
	var ray := PhysicsRayQueryParameters3D.create(ground + Vector3.UP * 40.0, ground, _player.collision_mask, [_player.get_rid()])
	var hit: Dictionary = _player.get_world_3d().direct_space_state.intersect_ray(ray)
	_player.put_at((hit.position if not hit.is_empty() else ground) + Vector3.UP * 0.1, 0.0)
	await _wait(0.4)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
	await get_tree().process_frame


func _check(what: String, good: bool, more: String) -> void:
	print("%s %s  %s" % ["ok  " if good else "FAIL", what, more])
	_failures += 0 if good else 1
