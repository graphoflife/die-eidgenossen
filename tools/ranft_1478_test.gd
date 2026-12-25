extends "res://tools/entlebuch_1478_test.gd"
## Open tools/ranft_1478_test_down.tscn, _east, _road or _place and press F6. Runs every
## way of Flueeli and the Ranft, goes into chapel and cell, looks at the houses,
## the signs, the animals and at what must not stand here yet.

enum Walk { DOWN, EAST, ROAD, PLACE }

@export var walk: Walk = Walk.DOWN

var _shape: TerrainShape


func _run() -> void:
	_shape = TerrainShape.shared()
	_body = _player.get_node("Survival")
	await _wait(1.0)
	_check("stands on the ground", _player.is_on_floor() and absf(_above_ground()) < 0.3, "%.2f m above" % _above_ground())
	match walk:
		Walk.DOWN:
			await _run_lane("from the family house down to the chapel", RanftPlan.DOWN)
			await _run_lane("from the chapel to the footbridge", RanftPlan.TO_BRIDGE)
			await _run_line("over the footbridge", _bridge_line(RanftPlan.BRIDGE))
			await _run_lane("up the stream", RanftPlan.UPSTREAM)
			await _run_line("over the upper bridge", _bridge_line(RanftPlan.UPPER_BRIDGE))
			await _run_lane("to Brother Ulrich", RanftPlan.TO_MOESLI)
		Walk.EAST:
			await _run_lane("from the footbridge up towards Kerns", RanftPlan.TO_KERNS, 40.0)
		Walk.ROAD:
			await _run_lane("the road over the Flueeli", RanftPlan.ROAD, 40.0)
			await _run_lane("to the family house", RanftPlan.TO_FAMILY)
			await _run_lane("up to the rock", RanftPlan.TO_ROCK)
		Walk.PLACE:
			_test_rivers()
			_test_houses()
			_test_times()
			await _test_rooms()
			await _test_people()
			await _test_lives_here("Flueeli", Vector2(-172, -254), 9.0, [&"sparrows", &"hens"])
			await _test_lives_here("pasture", Vector2(-300, -190), 10.0, [&"cows"])
			_test_no_farm_life()
			await _test_lives_here("stream", Vector2(52, 24), 10.0, [&"trout"])


## margin: the last metres before the border belong to the next square.
func _run_lane(what: String, points: Array[Vector2], margin: float = 0.0) -> void:
	for way: GradedWay in _shape.ways:
		if way.line[0].distance_to(points[0]) < 1.0 and way.line[-1].distance_to(points[-1]) < 1.0:
			await _run_line(what, way.line, margin)
			return
	_check(what, false, "no such way")


func _run_line(what: String, line: PackedVector2Array, margin: float = 0.0) -> void:
	var inside := func(p: Vector2) -> bool: return maxf(absf(p.x), absf(p.y)) < TerrainShape.HALF - margin
	var from: int = 0
	var to: int = line.size() - 1
	while not inside.call(line[from]):
		from += 1
	while not inside.call(line[to]):
		to -= 1
	await _run_path(what, line, from, to)


func _bridge_line(ends: Array[Vector2]) -> PackedVector2Array:
	var along: Vector2 = (ends[1] - ends[0]).normalized()
	var from: Vector2 = ends[0] - along * 2.0
	var line := PackedVector2Array()
	for i: int in ceili((ends[0].distance_to(ends[1]) + 4.0) / GradedWay.STEP) + 1:
		line.append(from + along * i * GradedWay.STEP)
	return line


## Straight ahead from one spot at a height; true if the end is reached.
func _step_through(from: Vector3, to: Vector3) -> bool:
	_player.global_position = from
	_player.velocity = Vector3.ZERO
	await _wait(0.4)
	Input.action_press(&"move_forward")
	var waited: float = 0.0
	var way := Vector2.INF
	while waited < 9.0:
		way = Vector2(to.x - _player.global_position.x, to.z - _player.global_position.z)
		if way.length() < 0.45:
			break
		_rig.set("yaw", atan2(-way.x, -way.y))
		await _wait(0.05)
		waited += 0.05
	Input.action_release(&"move_forward")
	return way.length() < 0.45 and absf(_player.global_position.y - to.y) < 0.5


func _test_rooms() -> void:
	var chapel: Node3D = get_node("Main/World/Things/Chapel")
	var cell: RanftCell = get_node("Main/World/Things/Cell")
	var floor_up := Vector3.UP * RanftChapel.BASE
	var inside: bool = await _step_through(chapel.to_global(Vector3(0, 0.5, 5.4)), chapel.to_global(Vector3(0, 0, 0.6) + floor_up))
	_check("one can walk into the chapel", inside, "at %.1v" % chapel.to_local(_player.global_position))
	var foot: Vector3 = cell.stairs_foot()
	var up: bool = await _step_through(foot + Vector3(-0.7, 0.4, 0), cell.landing())
	_check("the stairs lead up to the cell", up, "at %.1v" % cell.to_local(_player.global_position))
	inside = await _step_through(cell.landing() + Vector3.UP * 0.1, cell.to_global(Vector3(RanftCell.DOOR_AT, cell.floor_height, 0.2)))
	_check("one can walk into the cell", inside, "at %.1v" % cell.to_local(_player.global_position))
	var door: PackedVector3Array = cell.lower_door()
	inside = await _step_through(door[0], door[1])
	_check("one can walk into the lower room", inside, "at %.1v" % cell.to_local(_player.global_position))


## No benches here, but logs.
func _test_seats() -> void:
	var seats: int = get_node("Main/World/Things").find_children("*", "RestSeat", true, false).size()
	_check("there are logs to sit on", seats >= 3, "%d" % seats)


## Nobody keeps hens or cattle at the chapel, the cell or the Moesli.
func _test_no_farm_life() -> void:
	var found := PackedStringArray()
	for middle: Vector2 in [Vector2(-24, -10), RanftPlan.MOESLI.at]:
		for x: int in range(-24, 25, 2):
			for z: int in range(-24, 25, 2):
				var at := Vector2(middle.x + x, middle.y + z)
				for place: StringName in [&"near_houses", &"yard", &"pasture"]:
					if (LifeCast.PLACES[place] as Callable).call(at.x, at.y, _shape.height_at(at.x, at.y)) and not found.has(place):
						found.append(place)
	_check("no farm animals at the cell", found.is_empty(), ", ".join(found))


func _test_people() -> void:
	Weather.jump_to(&"clear")
	DayClock.set_hours(15.0)
	await _place(Vector2(-150, -238), 0.0)
	await _wait(1.0)
	var folk: Node = get_node("Main/World/Folk")
	_check("people live here", folk.get_child_count() >= 8, "%d" % folk.get_child_count())
	for who: String in ["Sacristan", "Dorothea", "Youngest"]:
		var one: Node3D = get_node("Main/World/QuietFolk/" + who)
		_check("%s stands on the ground" % who, absf(one.global_position.y - _shape.height_at(one.global_position.x, one.global_position.z)) < 0.05 and _shape.building_distance(one.global_position.x, one.global_position.z) > 0.2, "at %.1v" % one.global_position)
	var hermit: Hermit = get_node("Main/World/QuietFolk/Hermit")
	_check("on a clear afternoon Niklaus sits in the sun", hermit.visible, "")
	Weather.jump_to(&"rain")
	await _wait(1.0)
	_check("in the rain he does not", not hermit.visible, "")
	Weather.jump_to(&"clear")
	var room := 0
	for x: int in range(-29, -23):
		for z: int in range(-18, -2):
			room += int(_shape.normal_at(x, z).y > 0.95 and _shape.building_distance(x, z) > 0.4)
	_check("a dozen people find room in the yard", room >= 24, "%d square metres" % room)


## What came later must not be here, and every way out must lead somewhere.
func _test_times() -> void:
	var empty: bool = _shape.building_distance(RanftPlan.EMPTY_MEADOW.x, RanftPlan.EMPTY_MEADOW.y) > 25.0 and _shape.building_distance(RanftPlan.ROCK.x, RanftPlan.ROCK.y) > 25.0
	_check("no lower chapel and none on the rock", empty, "")
	_check("no bell", _shape.bell_position() == Vector3.INF, "")
	var signs: Node = get_node("Main/World/Signs")
	_check("two signposts lead away", signs.get_child_count() == 2, "%d" % signs.get_child_count())
	for post: Node in signs.get_children():
		var goal: StringName = post.get(&"leads_to")
		_check("the way to %s exists" % goal, ResourceLoader.exists(Regions.find(goal).get("scene", "")), "")
