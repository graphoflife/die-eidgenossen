extends "res://tools/mountain_test.gd"
## Open tools/entlebuch_1478_test_valley.tscn, _pass_up, _pass_top or _life and
## press F6. Walks the whole path through both regions of 1478, checks rivers,
## bridges, benches and hamlet, and that
## the path goes on exactly where the next square begins. Snow and cold: mountain_test.

enum Part { VALLEY, PASS_UP, LIFE, PASS_TOP }

@export var part: Part = Part.VALLEY
## A runner needs at most so many seconds for each metre.
@export var seconds_per_metre: float = 0.75
## Buildings whose foundation follows the slope; all others need level ground.
@export var on_a_slope: Array[StringName] = []


func _run() -> void:
	_ways = Ways.shared()
	_body = _player.get_node("Survival")
	await _wait(1.0)
	_check("stands on the ground", _player.is_on_floor() and absf(_above_ground()) < 0.3, "%.2f m above" % _above_ground())
	var last: int = _ways.trail.size() - 1
	# The outer 36 metres belong to the next square.
	match part:
		Part.VALLEY:
			_test_path_grade()
			_test_nothing_in_the_way()
			_test_rivers()
			_test_houses()
			_test_joins()
			await _test_bridge()
			await _run_path("the path leads from the hamlet out of the valley", _ways.trail, 0, last - 18)
		Part.PASS_UP:
			_test_rivers()
			_test_houses()
			await _run_path("the path leads up to the shelter", _ways.trail, 18, _ways.nearest_index(_ways.trail, _ways.shelter))
		Part.PASS_TOP:
			var top: int = _ways.nearest_index(_ways.trail, Pass1478Shape.TOP)
			await _run_path("the path leads from the shelter to the pass", _ways.trail, _ways.nearest_index(_ways.trail, _ways.shelter), top)
			Weather.jump_to(&"clear")
			await _run_path("and down on the other side", _ways.trail, top, last - 18)
		Part.LIFE:
			await _test_lives_here("hamlet", Vector2(-203, 70), 9.0, [&"sparrows", &"hens"])
			await _test_lives_here("yards", Vector2(-196, 100), 10.0, [&"cows"])
			await _test_lives_here("river", Vector2(-312, 88), 10.0, [&"trout", &"wagtail"])
			await _test_bell()


func _test_lives_here(where: String, at: Vector2, hour: float, wanted: Array[StringName]) -> void:
	DayClock.set_hours(hour)
	await _place(at, 0.0)
	var life: SmallLife = get_node("Main/World/SmallLife")
	var missing: Array[StringName] = []
	for i: int in 24:
		missing = wanted.filter(func(id: StringName) -> bool: return not life.kinds.has(id) or life.kinds[id].animals.is_empty())
		if missing.is_empty():
			break
		await _wait(1.0)
	_check("animals live here: " + where, missing.is_empty(), "missing %s" % [missing])


func _test_bell() -> void:
	var folk: Node = get_node("Main/World/Folk")
	_check("people live here", folk.get_child_count() >= 8, "%d" % folk.get_child_count())
	_check("the chapel has a bell", TerrainShape.shared().bell_position() != Vector3.INF, "")


func _run_path(what: String, line: PackedVector2Array, from: int, to: int) -> void:
	await _place(line[from], 0.0)
	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	var goal: int = from + 1
	var wait: float = 0.0
	var stuck_at: float = 0.0
	while goal < to and wait - stuck_at < seconds_per_metre * GradedWay.STEP * 8.0:
		_body.stamina = 1.0
		var here := Vector2(_player.global_position.x, _player.global_position.z)
		if here.distance_to(line[goal]) < 1.6:
			goal += 1
			stuck_at = wait
			continue
		var way: Vector2 = line[goal] - here
		_rig.set("yaw", atan2(-way.x, -way.y))
		await _wait(0.05)
		wait += 0.05
	Input.action_release(&"move_forward")
	Input.action_release(&"run")
	_check(what, goal == to, "%d of %d metres in %.0f s, last at %.0v" % [(goal - from) * GradedWay.STEP, (to - from) * GradedWay.STEP, wait, line[goal - 1]])


func _test_bridge() -> void:
	var shape: TerrainShape = TerrainShape.shared()
	_check("a bridge crosses the Rotbach", _ways.bridges.size() == 1, "%d" % _ways.bridges.size())
	var road: PackedVector2Array = shape.ways[0].line
	var at: int = _ways.nearest_index(road, _ways.bridges[0][0])
	await _run_path("the bridge can be crossed", road, at - 10, at + 10)
	await _place(road[at], 0.0)
	_player.global_position.y = float(_ways.bridges[0][2]) + 0.5
	await _wait(0.6)
	_check("one stands on it above the water", _player.global_position.y > shape.water_level_at(road[at].x, road[at].y) + 0.6, "%.2f m" % (_player.global_position.y - shape.water_level_at(road[at].x, road[at].y)))


func _test_rivers() -> void:
	var shape: TrueShape = TerrainShape.shared()
	var dry: int = 0
	var seen: int = 0
	var uphill: int = 0
	for river: Rivers in shape.shores.rivers:
		for i: int in river.points.size() - 1:
			var at: Vector2 = shape.from_swiss(river.points[i])
			if maxf(absf(at.x), absf(at.y)) < TerrainShape.HALF - TrueShape.RIM - 5.0:
				seen += 1
				dry += int(shape.water_depth_at(at.x, at.y) < 0.12)
				uphill += int(river.levels[i] < river.levels[i + 1])
	_check("the rivers run downhill in their beds", seen > 20 and dry == 0 and uphill == 0, "%d points, %d dry, %d uphill" % [seen, dry, uphill])


func _test_houses() -> void:
	var shape: TerrainShape = TerrainShape.shared()
	var bad := PackedStringArray()
	for id: StringName in shape.hamlet.sites:
		var at: Vector2 = shape.hamlet.sites[id].at
		var on_a_way: bool = shape.ways.any(func(way: GradedWay) -> bool: return way.half > 1.0 and Array(way.line).any(func(p: Vector2) -> bool: return shape.hamlet.building_distance(p.x, p.y) <= 0.0 and p.distance_to(at) < 3.0))
		if shape.is_wet(at.x, at.y, 1.0) or (shape.normal_at(at.x, at.y).y < 0.99 and id not in on_a_slope) or on_a_way:
			bad.append(id)
	_check("houses stand dry, level and beside the ways", bad.is_empty(), ", ".join(bad))
	_test_seats()


func _test_seats() -> void:
	_check("there are benches", TerrainShape.shared().rests.size() >= 2, "%d" % TerrainShape.shared().rests.size())


## Open land next to the valley must carry the path on at the same place and height.
func _test_joins() -> void:
	var valley: TrueShape = TerrainShape.shared()
	var end: Vector2 = _ways.trail[-1]
	var there: Vector2 = valley.to_swiss(end.x, end.y)
	var before: Vector2 = OpenShape.middle
	OpenShape.middle = ((there + Vector2(300, 0)) / OpenShape.GRID).round() * OpenShape.GRID
	var open := OpenShape.new()
	open._build()
	OpenShape.middle = before
	var again: Vector2 = open.from_swiss(there)
	var trail: PackedVector2Array = open.trails.trail
	var away: float = open.trails.distance_to(trail, again) if not trail.is_empty() else INF
	_check("the path goes on in the open land", away < 1.0, "%.2f m beside" % away)
	_check("at the same height", absf(open.height_at(again.x, again.y) - valley.height_at(end.x, end.y)) < 1.0, "%.2f and %.2f" % [open.height_at(again.x, again.y), valley.height_at(end.x, end.y)])
	_check("with bridges over the Rotbach", not open.trails.bridges.is_empty(), "%d" % open.trails.bridges.size())
