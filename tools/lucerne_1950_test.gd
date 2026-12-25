extends Node
## Open one of tools/lucerne_1950_*.tscn and press F6: the promenade from end to
## end, the road bridge and the chapel bridge, and that nobody walks into nothing.

@export_enum("land", "stroll_west", "stroll_east", "bridges") var part: String = "land"

const TIME_SCALE: float = 3.0

var _failures: int = 0


func _ready() -> void:
	WorldTime.use(1950)
	Season.use(&"summer")
	Weather.auto_change = false
	Engine.time_scale = TIME_SCALE
	Engine.physics_ticks_per_second = int(60 * TIME_SCALE)
	Engine.max_physics_steps_per_frame = 30
	if part == "land":
		TerrainShape.use(&"lucerne_1950")
		_test_land()
	else:
		await get_tree().process_frame
		get_tree().current_scene = null
		get_tree().change_scene_to_file(Journey.scene_of(&"lucerne_1950"))
		await get_tree().scene_changed
		await _wait(1.0)
		var last: float = QuayPlan.along_at(QuayPlan.LAST_X)
		match part:
			"stroll_west": await _follow("walks from Schwanenplatz to the great church street", _line(8.0, 455.0, 6.6))
			"stroll_east":
				await _follow("walks on to the end of the stroll", _line(445.0, last - 6.0, 6.6))
				await _follow("cannot walk past the gate", [QuayPlan.spot(last - 8.0, 12.0), QuayPlan.spot(last + 8.0, 12.0)], false)
				await _follow("cannot walk behind the houses", [QuayPlan.spot(616.0, 26.0), QuayPlan.spot(616.0, 60.0)], false)
			"bridges":
				var road: PackedVector2Array = QuayPlan.seebruecke()
				var way: Vector2 = (road[1] - road[0]).normalized()
				await _follow("crosses the road bridge to the station", [road[0] - way * 6.0, road[0].lerp(road[1], 0.5), road[1] + way * 10.0])
				var old: PackedVector2Array = QuayPlan.chapel_bridge()
				var out: Vector2 = (old[1] - old[2]).normalized()
				await _follow("crosses the chapel bridge", [old[1] + out * 11.0, old[1], old[2], old[3], old[3] + (old[3] - old[2]).normalized() * 11.0])
	print("lucerne 1950 test, %s: %d failure(s)" % [part, _failures])
	get_tree().quit(1 if _failures > 0 else 0)


## About every 20 metres a point, round the pavilion.
func _line(from: float, to: float, inland: float) -> Array:
	var points: Array = []
	var pavilion: float = QuayPlan.PLAN.data.pavilion
	var count: int = int((to - from) / 20.0)
	for i: int in count + 1:
		var along: float = lerpf(from, to, float(i) / count)
		points.append(QuayPlan.spot(along, 1.6 if absf(along - pavilion) < 26.0 else inland))
	return points


func _test_land() -> void:
	var shape: QuayShape = TerrainShape.shared()
	var last: float = QuayPlan.along_at(QuayPlan.LAST_X)
	_check("about a kilometre to stroll", last > 950.0 and last < 1500.0, "%.0f m" % last)
	var wet: int = 0
	var uneven: float = 0.0
	var dry: int = 0
	var along: float = 4.0
	while along < last:
		for inland: float in [4.0, 6.0, 12.0, 18.0, 26.0]:
			var at: Vector2 = QuayPlan.spot(along, inland)
			wet += int(shape.is_wet(at.x, at.y, 0.3))
			uneven = maxf(uneven, absf(shape.height_at(at.x, at.y) - QuayShape.QUAY))
		var out: Vector2 = QuayPlan.spot(along, -3.0)
		dry += int(shape.water_depth_at(out.x, out.y) < 0.9)
		along += 4.0
	_check("promenade and road are dry and level", wet == 0 and uneven < 0.4, "%d wet, %.2f m uneven" % [wet, uneven])
	_check("deep water at the wall", dry == 0, "%d shallow spots" % dry)
	var fronts: Array[Dictionary] = QuayPlan.fronts()
	var grounds: Array[PackedVector2Array] = []
	for house: Dictionary in fronts + shape.back_rows:
		grounds.append(PackedVector2Array(LucernePlan.corners(house.at, (house.size as Vector2) - Vector2(0.4, 0.4), house.facing)))
	var shared: int = 0
	for i: int in grounds.size():
		for k: int in range(i + 1, grounds.size()):
			if grounds[i][0].distance_squared_to(grounds[k][0]) < 14400.0 and not Geometry2D.intersect_polygons(grounds[i], grounds[k]).is_empty():
				shared += 1
	_check("no house stands in another", shared == 0, "%d of %d houses" % [shared, grounds.size()])
	var blocked: int = 0
	for i: int in int(last / 4.0):
		for ground: PackedVector2Array in grounds:
			blocked += int(Geometry2D.is_point_in_polygon(QuayPlan.spot(i * 4.0, 18.0), ground))
	_check("no house stands on the road", blocked == 0, str(blocked))
	for tree: Array in shape.planted_trees():
		blocked += int(shape.is_wet((tree[1] as Vector2).x, (tree[1] as Vector2).y, 0.3))
	_check("two rows of chestnuts on dry ground", shape.planted_trees().size() > 180 and blocked == 0, "%d trees" % shape.planted_trees().size())


func _follow(what: String, points: Array, should_arrive: bool = true) -> void:
	var player: Player = get_tree().get_first_node_in_group(&"player")
	player.global_position = Vector3(points[0].x, QuayShape.QUAY + 0.6, points[0].y)
	player.velocity = Vector3.ZERO
	await _wait(0.5)
	var rig: Node3D = player.get_node("CameraRig")
	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	var arrived: bool = true
	var lowest: float = INF
	for i: int in range(1, points.size()):
		var left: float = _flat(player).distance_to(points[i]) / 5.0 * 2.0 + 3.0
		while _flat(player).distance_to(points[i]) > 1.3 and left > 0.0:
			var way: Vector2 = points[i] - _flat(player)
			rig.set(&"yaw", atan2(-way.x, -way.y))
			lowest = minf(lowest, player.global_position.y)
			left -= get_physics_process_delta_time()
			await get_tree().physics_frame
		if left <= 0.0:
			arrived = false
			break
	Input.action_release(&"move_forward")
	Input.action_release(&"run")
	_check(what, arrived == should_arrive and lowest > 0.9, "at %s, lowest %.1f m above the water" % [_flat(player).round(), lowest])


func _flat(player: Node3D) -> Vector2:
	return Vector2(player.global_position.x, player.global_position.z)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _check(what: String, good: bool, detail: String) -> void:
	print("%s  %s (%s)" % ["ok  " if good else "FAIL", what, detail])
	_failures += int(not good)
