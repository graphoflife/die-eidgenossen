extends SiteBuilder
## What people have built along the ridge: steps, chains, railings, signs, a
## summit cross with a table, benches, the hut on Furggeli, the inn on the
## Fronalpstock and the tops of the two chairlifts. That they exist is
## documented; form and exact spot are guessed.

## Wooden steps where the path climbs more than this.
@export var steps_from: float = 0.27
@export var step_rise: float = 0.19
## A chain runs where the land falls this much within 7 metres beside the path.
@export var chain_drop: float = 5.6
@export var chain_shortest: float = 10.0
@export var post_gap: float = 3.2
## A red and white mark about every so many metres.
@export var mark_gap: float = 170.0

const FALL_REACH: float = 7.0
## [Swiss-like spot on the map, looks towards]; both in metres of the square.
const BENCHES: Array[Array] = [[Vector2(1414, 512), 250.0], [Vector2(96, 368), 205.0], [Vector2(-438, 22), 200.0], [Vector2(-1426, -655), 300.0]]
## Free ground between the edge of the path and a bench, metres.
const BENCH_CLEAR: float = 1.1
## Quarter metres a bench may be moved away from the path.
const BENCH_STEPS: int = 24
const TABLE := Vector2(1404, 492)
const CROSS := Vector2(1436, 508)

var _way: GradedWay


func _ready() -> void:
	_way = _shape.ways[0]
	_build_steps()
	for side: float in [-1.0, 1.0]:
		_build_chains(side)
	_build_marks()
	_build_signs()
	for bench: Array in BENCHES:
		_build_bench(_beside(bench[0], deg_to_rad(bench[1])), deg_to_rad(bench[1]))
	TodayProps.picnic_table(at(TABLE), _shape.on_ground(TABLE), 0.6)
	TodayProps.summit_cross(at(CROSS), _shape.on_ground(CROSS), 0.5)
	RidgeHouses.new(self).build()
	show_all()


## Moves a bench away from the path until none of its corners stands in the way.
func _beside(spot: Vector2, turn: float) -> Vector2:
	# Straight out to the side: the spot may lie between two points of the line.
	var i: int = _nearest(spot)
	var out: Vector2 = _way.right_at(i)
	if out.dot(spot - _way.line[i]) < 0.0:
		out = -out
	for step: int in BENCH_STEPS:
		if _is_free_of_path(spot, turn):
			break
		spot += out * 0.25
	return spot


func _is_free_of_path(spot: Vector2, turn: float) -> bool:
	var along := Vector2(cos(turn), sin(turn)) * TodayProps.BENCH_WIDE * 0.5
	for side: float in [-1.0, 0.0, 1.0]:
		var end: Vector2 = spot + along * side
		var i: int = clampi(_nearest(end), 1, _way.line.size() - 2)
		var there: Vector2 = Geometry2D.get_closest_point_to_segment(end, _way.line[i - 1], _way.line[i])
		var beyond: Vector2 = Geometry2D.get_closest_point_to_segment(end, _way.line[i], _way.line[i + 1])
		if minf(there.distance_to(end), beyond.distance_to(end)) < _way.half + BENCH_CLEAR:
			return false
	return true


func _nearest(spot: Vector2) -> int:
	var best: int = 0
	for i: int in _way.line.size():
		if _way.line[i].distance_squared_to(spot) < _way.line[best].distance_squared_to(spot):
			best = i
	return best


func _build_bench(spot: Vector2, turn: float) -> void:
	var foot: Vector3 = _shape.on_ground(spot)
	var out := Vector2(sin(turn), -cos(turn))
	TodayProps.bench(at(spot), foot, out)
	add_child(RestSeat.new(foot, Vector3(out.x, 0, out.y), TodayProps.BENCH_WIDE, TodayProps.BENCH_HIGH + 0.005))


func _build_steps() -> void:
	var climbed: float = 0.0
	for i: int in range(1, _way.line.size() - 1):
		var grade: float = _way.grade_at(i)
		if absf(grade) < steps_from:
			climbed = 0.0
			continue
		var part: float = _way.line[i].distance_to(_way.line[i + 1])
		climbed += part * absf(grade)
		while climbed > step_rise:
			climbed -= step_rise
			var spot: Vector2 = _way.line[i].lerp(_way.line[i + 1], 1.0 - climbed / (part * absf(grade)))
			var right: Vector2 = _way.right_at(i)
			TodayProps.step(at(spot), _shape.on_ground(spot), Vector3(right.x, 0, right.y), signf(grade), _way.half * 1.5)


## How far the land falls beside a point of the path, metres.
func fall_beside(i: int, side: float) -> float:
	var out: Vector2 = _way.line[i] + _way.right_at(i) * side * FALL_REACH
	return _way.heights[i] - _shape.height_at(out.x, out.y)


func _build_chains(side: float) -> void:
	var line := PackedVector2Array()
	for i: int in range(1, _way.line.size()):
		var deep: bool = i < _way.line.size() - 1 and fall_beside(i, side) > (chain_drop if line.is_empty() else chain_drop - 0.8) and fall_beside(i, side) >= fall_beside(i, -side)
		if deep:
			line.append(_way.line[i] + _way.right_at(i) * side * (_way.half + 0.12))
		elif not line.is_empty():
			if line.size() * GradedWay.STEP >= chain_shortest:
				TodayProps.chain_fence(at, line, post_gap)
			line = PackedVector2Array()


func _build_marks() -> void:
	var every: int = int(mark_gap / GradedWay.STEP)
	for i: int in range(20, _way.line.size() - 5, every):
		var spot: Vector2 = _way.line[i] - _way.right_at(i) * (_way.half + 0.45)
		var foot: Vector3 = _shape.on_ground(spot)
		var site: SiteSketch = at(spot)
		var along: Vector2 = _way.right_at(i).orthogonal()
		var turn := Basis(Vector3.UP, atan2(along.x, along.y))
		site.base.stick(foot - Vector3.UP * 0.3 - site.origin, foot + Vector3.UP * 0.95 - site.origin, 0.05, 0.045, 6, site.shade(TodayProps.GREY_WOOD, 0.2), true)
		for face: float in [0.0, PI]:
			TodayProps.mountain_mark(site, foot + Vector3.UP * 0.80 + turn * Basis(Vector3.UP, face) * Vector3(0, 0, 0.055), turn * Basis(Vector3.UP, face))


func _build_signs() -> void:
	var signs: Array[Array] = [
		[Vector2(1408, 512), "Klingenstock 1935 m", [["Fronalpstock", 270.0], ["Stoos", 330.0]]],
		[Vector2(-432, 28), "Huser Stock 1904 m", [["Fronalpstock", 275.0], ["Klingenstock", 100.0]]],
		[Vector2(-972, -86), "Furggeli 1732 m", [["Fronalpstock", 290.0], ["Klingenstock", 100.0], ["Stoos", 30.0]]],
		[Vector2(-1428, -642), "Fronalpstock 1922 m", [["Klingenstock", 160.0], ["Stoos", 60.0]]]]
	for one: Array in signs:
		var spot: Vector2 = _beside(one[0], 1.7)
		var arms: Array[Array] = []
		arms.assign(one[2])
		TodayProps.hiking_sign(self, at(spot), spot, one[1], arms)
