class_name CheckWalks
extends RefCounted
## A robot walks every street on three lines and tries to get away from random places.

const SIDES: Array[float] = [-0.55, 0.0, 0.55]
const PATIENCE: int = 24               ## strides without getting on
const FREE: float = 1.6                ## metres one must get away

var _check: Node
var _shape: TerrainShape
var _robot := CheckRobot.new()


func _init(check: Node) -> void:
	_check = check
	_shape = check.shape()
	_check.world().add_child(_robot)


func streets() -> void:
	var walked: float = 0.0
	for street: Array in Plan1478.streets() + Plan1478.streets(true):
		for side: float in SIDES:
			var middle: PackedVector2Array = GradedWay.round_off(street[2])
			walked += _follow(street[0], KitLine.beside(middle, side * float(street[1])), middle)
	for called: String in Plan1478.PLAN.data.bridges:
		walked += _follow(called, Plan1478.bridge(called), Plan1478.bridge(called))
	print("walked %.0f m" % walked)


## `middle`: where one turns to when a corner or the foot of a gate stands in the way.
func _follow(called: String, line: PackedVector2Array, middle: PackedVector2Array) -> float:
	var course: PackedVector2Array = GradedWay.even_steps(line, 1.0)
	var long: float = 0.0
	var i: int = 0
	var stands: bool = false
	while i < course.size():
		if maxf(absf(course[i].x), absf(course[i].y)) > TerrainShape.HALF - 20.0:
			i += 1
			continue
		if not stands:
			# Never begin in the water under a bridge.
			stands = not (_floor(course[i]).y < _shape.water_level_at(course[i].x, course[i].y) + 0.05) and _robot.put(_floor(course[i]))
			i += 1
			continue
		if _reach(course[i]):
			long += 1.0
			i += 1
			continue
		var by: String = "%s, held by %s" % [called, VisibleCopy.owner_of(_robot.held_by as Node)]
		_check.found().add("bumps on the way", by, _robot.global_position)
		# Around it on either side, as a person would.
		var ahead: Vector2 = course[mini(i + 2, course.size() - 1)]
		var way: Vector2 = (ahead - _robot.flat()).normalized()
		var from: Transform3D = _robot.global_transform
		var around: bool = false
		for turn: float in [1.0, -1.0]:
			_robot.global_transform = from
			_reach(_robot.flat() + way.orthogonal() * turn * 1.4 - way * 0.3)
			if _reach(ahead):
				around = true
				break
		if not around:
			_robot.global_transform = from
			var free: PackedVector2Array = GradedWay.even_steps(middle, 1.0)
			var spot: int = 0
			for k: int in free.size():
				if free[k].distance_to(_robot.flat()) < free[spot].distance_to(_robot.flat()):
					spot = k
			var forward: int = 1 if free[mini(spot + 1, free.size() - 1)].distance_to(ahead) <= free[spot].distance_to(ahead) else -1
			# Back a little, then along the middle.
			for k: int in range(-3, 6):
				around = _reach(free[clampi(spot + forward * k, 0, free.size() - 1)])
			if around:
				i += 3
		if not around:
			_check.found().add("stuck", by, from.origin)
			stands = false
		i = mini(i + 3, course.size())
	return long


func _reach(goal: Vector2) -> bool:
	var best: float = INF
	var waits: int = 0
	while waits < PATIENCE:
		var left: Vector2 = goal - _robot.flat()
		if left.length() < 0.45:
			return true
		if left.length() < best - 0.02:
			best = left.length()
			waits = 0
		else:
			waits += 1
		_robot.stride(left.normalized())
	return false


## On bridges the floor lies above the land.
func _floor(at: Vector2) -> Vector3:
	var foot: Vector3 = _shape.on_ground(at)
	var hit: Dictionary = _check.ray(foot + Vector3.UP * 2.0, foot, false)
	return hit.position if not hit.is_empty() else foot


## Can one get away from everywhere?
func traps() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 77
	var tried: int = 0
	while tried < _check.starts:
		var at := Vector2(dice.randf_range(-450, 130), dice.randf_range(-260, 330))
		if _shape.town_distance(at.x, at.y) > 2.0 or _check.is_wet(at) or not _robot.put(_shape.on_ground(at)):
			continue
		tried += 1
		var from: Transform3D = _robot.global_transform
		var away: float = 0.0
		for i: int in 8:
			_robot.global_transform = from
			for k: int in 40:
				_robot.stride(Vector2.from_angle(i * TAU / 8.0))
			away = maxf(away, Vector2(_robot.position.x - from.origin.x, _robot.position.z - from.origin.z).length())
			if away > FREE:
				break
		if away <= FREE:
			_check.found().add("trap", "town", from.origin, FREE - away)
	print("%d places tried" % tried)
