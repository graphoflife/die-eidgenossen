class_name WayWorks
extends Node3D
## What people have built along lanes and paths: dry-stone walls at deep cuts,
## logs and stones along the lower edge, steps on steep pieces, benches at
## good views. Roots hang out of the banks in the forest. One mesh per cell.

@export var cell_size: float = 56.0
@export var reach: float = 95.0
## Single stones of the walls; beyond this only the wall as a whole shows.
@export var stone_reach: float = 62.0
## Walls stand where the bank is at least this high.
@export var wall_from: float = 0.85
@export var wall_height: float = 1.35
## Steps lie where a foot path is steeper than this.
@export var steps_from: float = 0.35
@export var step_rise: float = 0.21
## The lower edge is held by logs or stones where it drops this much.
@export var edge_from: float = 0.55
## Above this height there is little timber: steps and edges are of stone.
@export var stone_above: float = 185.0

## How far a wall leans back into the bank.
const LEAN: float = 0.16
const FIELD_STONE := Color(0.330, 0.315, 0.275, 1.0)
const FERN := Color(0.060, 0.150, 0.026)
const ROOT := Color(0.150, 0.088, 0.048, 0.0)

var _shape: TerrainShape = TerrainShape.shared()
var _rng := RandomNumberGenerator.new()
## One sketch per cell for wood and stone, one for the plants in the walls.
var _cells: Dictionary = {}
var _plants: Dictionary = {}
var _stones: Dictionary = {}
var _body := StaticBody3D.new()


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	_rng.seed = 1291
	add_child(_body)
	for way: GradedWay in _shape.ways:
		if way.kind != GradedWay.Kind.STREET:
			_build_edges(way)
		if way.kind != GradedWay.Kind.CART:
			_build_steps(way)
	for rest: Array in _shape.rests:
		_build_bench(rest[0], rest[1])
	for key: Vector2i in _cells:
		var instance: MeshInstance3D = BuildingParts.add_mesh(self, _cells[key])
		instance.position = _origin(key)
		instance.visibility_range_end = reach
	_cells.clear()
	for key: Vector2i in _stones:
		var stones := Node3D.new()
		stones.position = _origin(key)
		add_child(stones)
		BuildingParts.add_fine(stones, _stones[key], stone_reach)
	_stones.clear()
	for key: Vector2i in _plants:
		add_child(BuildingParts.leaf_instance((_plants[key] as MeshSketch).commit(), _origin(key), reach * 0.7))
	_plants.clear()


func _origin(key: Vector2i) -> Vector3:
	return Vector3((key.x + 0.5) * cell_size, 0.0, (key.y + 0.5) * cell_size)


## The mesh for a place; its points are relative to `origin`.
func _sketch_at(at: Vector2) -> MeshSketch:
	var key := Vector2i((at / cell_size).floor())
	if not _cells.has(key):
		_cells[key] = MeshSketch.new()
	return _cells[key]


func _local(at: Vector3) -> Vector3:
	return at - _origin(Vector2i(floori(at.x / cell_size), floori(at.z / cell_size)))


func _stick(from: Vector3, to: Vector3, thick: float, thin: float, sides: int, color: Color) -> void:
	var middle: Vector3 = _local(from)
	_sketch_at(Vector2(from.x, from.z)).stick(middle, middle + to - from, thick, thin, sides, color)


## How far the ground beside a way lies above (or below) it.
func _rise(way: GradedWay, i: int, out: Vector2, away: float) -> float:
	var at: Vector2 = way.line[i] + out * away
	return _shape.height_at(at.x, at.y) - way.heights[i]


func _build_edges(way: GradedWay) -> void:
	var foot: float = way.half + (0.30 if way.kind == GradedWay.Kind.FOOT else 1.15)
	for side: float in [-1.0, 1.0]:
		var log_until: int = 0
		var run: PackedInt32Array = []
		var tops: PackedFloat32Array = []
		for i: int in range(1, way.line.size() - 2):
			var at: Vector2 = way.line[i]
			if not run.is_empty() and run[-1] != i - 1:
				_build_wall(way, side, run, tops, foot)
				run.clear()
				tops.clear()
			if _shape.may_dig(at.x, at.y, INF) < 1.0 or _shape.is_wet(at.x, at.y, 0.9):
				continue
			var out: Vector2 = way.right_at(i) * side
			var next: Vector2 = way.right_at(i + 1) * side
			# Not across a lane that branches off here.
			var free: Vector2 = (way.line[i] + way.line[i + 1]) * 0.5 + (out + next) * 0.5 * (way.half + 0.7)
			var free_end: Vector2 = way.line[i + 1] + next * (way.half + 0.3)
			if _shape.trodden_distance(free.x, free.y) < 0.6 or _shape.trodden_distance(free_end.x, free_end.y) < 0.6:
				continue
			var up: float = minf(_rise(way, i, out, foot + 1.3), _rise(way, i + 1, next, foot + 1.3))
			# Long pieces with a wall, long pieces of bare earth.
			var walled: bool = sin(i * way.line[0].distance_to(way.line[1]) * 0.13 + side * 1.7) > -0.25
			if up > wall_from and walled and _shape.growing_height(way.heights[i]) < TerrainShape.TREE_LINE:
				run.append(i)
				tops.append(minf(up, wall_height))
			elif up > 0.5 and _shape.forest_at(at.x, at.y, way.heights[i]) > 0.3 and _rng.randf() < 0.75:
				_hang_roots(way, i, out, foot)
			if up < 0.0 and i >= log_until and -_rise(way, i, out, way.half + 1.5) > (edge_from if way.kind == GradedWay.Kind.FOOT else 0.9):
				_hold_edge(way, i, out, next)
				log_until = i + 1 + int(_rng.randf() * 2.6)
		if not run.is_empty():
			_build_wall(way, side, run, tops, foot)


## Dry-stone wall along the pieces of the way in `run`. Its ends sink away.
func _build_wall(way: GradedWay, side: float, run: PackedInt32Array, tops: PackedFloat32Array, foot: float) -> void:
	var cell: Vector2 = way.line[run[0]]
	var origin: Vector3 = _origin(Vector2i((cell / cell_size).floor()))
	var stations: Array[Transform3D] = []
	var heights := PackedFloat32Array()
	for k: int in run.size() + 1:
		var i: int = run[0] + k
		var out: Vector2 = way.right_at(i) * side
		var spot: Vector2 = way.line[i] + out * (foot - 0.08)
		var front := Vector3(-out.x, 0, -out.y)
		var up: Vector3 = (Vector3.UP - front * LEAN).normalized()
		# Seen from the way the wall runs to the right.
		stations.append(Transform3D(Basis(up.cross(front).normalized(), up, front), Vector3(spot.x, way.heights[i] - 0.05, spot.y) - origin))
		if k == 0 or k == run.size():
			heights.append(0.22)
		else:
			heights.append((tops[k - 1] + tops[k]) * 0.5)
	if run.size() == 1:
		# A single piece: full in the middle.
		stations.insert(1, stations[0].interpolate_with(stations[1], 0.5))
		heights.insert(1, tops[0])
	if (stations[1].origin - stations[0].origin).dot(stations[0].basis.x) < 0.0:
		stations.reverse()
		heights.reverse()
	var sketch: MeshSketch = _sketch_at(cell)
	sketch.begin_house(stations[0].origin.y, _rng.randf())
	var key := Vector2i((cell / cell_size).floor())
	if not _stones.has(key):
		_stones[key] = MeshSketch.new()
	var stones: MeshSketch = _stones[key]
	stones.begin_house(stations[0].origin.y, _rng.randf())
	StoneWork.dry_wall(stones, stations, heights, _rng, FIELD_STONE, sketch)
	for k: int in stations.size() - 1:
		_plant_joints(cell, stations[k], stations[k + 1], minf(heights[k], heights[k + 1]))
	for i: int in run:
		var a: Vector2 = way.line[i]
		var b: Vector2 = way.line[i + 1]
		var outward: Vector2 = way.right_at(i) * side + way.right_at(i + 1) * side
		var middle: Vector2 = (a + b) * 0.5 + outward * 0.5 * (foot + 0.3)
		var high: float = tops[i - run[0]]
		BuildingParts.add_box(_body, Vector3(middle.x, (way.heights[i] + way.heights[i + 1]) * 0.5 + high * 0.5 - 0.2, middle.y), Vector3(a.distance_to(b) + 0.2, high, 0.45), Basis(Vector3.UP, atan2(-(b - a).y, (b - a).x)))


## Small ferns that have found some earth between the stones.
func _plant_joints(cell: Vector2, a: Transform3D, b: Transform3D, high: float) -> void:
	var key := Vector2i((cell / cell_size).floor())
	if not _plants.has(key):
		_plants[key] = MeshSketch.new()
	var brush := HouseBrush.new()
	brush.green = _plants[key]
	brush.rng = _rng
	for n: int in _rng.randi_range(1, 4):
		brush.at = a.interpolate_with(b, _rng.randf())
		var root := Vector3(0, _rng.randf_range(0.2, maxf(high + 0.05, 0.3)), 0.06)
		for k: int in _rng.randi_range(3, 6):
			brush.leaves(root + Vector3(_rng.randf_range(-0.07, 0.07), 0.02, 0.03), Vector3(_rng.randf_range(-0.9, 0.9), _rng.randf_range(0.2, 0.9), 1.0), _rng.randf_range(0.16, 0.30), FERN)


## Thin dark roots that wind down the steep part of a bank, in and out of it.
func _hang_roots(way: GradedWay, i: int, out: Vector2, foot: float) -> void:
	for n: int in _rng.randi_range(2, 4):
		var at: Vector2 = way.line[i].lerp(way.line[i + 1], _rng.randf()) + out * (foot + _rng.randf_range(0.8, 1.5))
		if _shape.normal_at(at.x, at.y).y > 0.80:
			continue
		var from: Vector3 = _shape.on_ground(at, -0.03)
		var thick: float = _rng.randf_range(0.014, 0.032)
		for k: int in 7:
			at += -out * _rng.randf_range(0.05, 0.20) + out.orthogonal() * _rng.randfn(0.0, 0.10)
			var to: Vector3 = _shape.on_ground(at, _rng.randf_range(-0.02, 0.03))
			_stick(from, to, thick, thick * 0.84, 4, BuildingParts.shade(ROOT, _rng))
			from = to
			thick *= 0.84


## A log with two pegs, or a row of stones.
func _hold_edge(way: GradedWay, i: int, out: Vector2, next: Vector2) -> void:
	var a: Vector2 = way.line[i] + out * (way.half - 0.12)
	var b: Vector2 = way.line[i + 1] + next * (way.half - 0.12)
	if way.kind == GradedWay.Kind.FOOT and _shape.growing_height(way.heights[i]) < stone_above and _rng.randf() < 0.6:
		var from := Vector3(a.x, way.heights[i] + 0.02, a.y)
		var to := Vector3(b.x, way.heights[i + 1] + 0.02, b.y)
		_sketch_at(a).cut_log(_local(from), _local(from) + to - from, 0.115, BuildingParts.shade(BuildingParts.OLD_LOG, _rng), BuildingParts.CUT_WOOD)
		for part: float in [0.15, 0.85]:
			var peg: Vector3 = from.lerp(to, part) + Vector3(out.x, 0, out.y) * 0.15
			_stick(peg + Vector3.DOWN * 0.7, peg + Vector3.UP * _rng.randf_range(0.10, 0.22), 0.05, 0.045, 5, BuildingParts.shade(BuildingParts.OLD_LOG, _rng))
		return
	var count: int = maxi(int(a.distance_to(b) / 0.55), 1)
	for k: int in count:
		if _rng.randf() < 0.35:
			continue
		var spot: Vector2 = a.lerp(b, (k + 0.5) / count)
		var size := Vector3(_rng.randf_range(0.32, 0.55), _rng.randf_range(0.24, 0.40), _rng.randf_range(0.28, 0.42))
		var place := Transform3D(Basis.from_euler(Vector3(_rng.randf_range(-0.15, 0.15), atan2(-(b - a).y, (b - a).x) + _rng.randf_range(-0.25, 0.25), _rng.randf_range(-0.12, 0.12))),
				_local(Vector3(spot.x, lerpf(way.heights[i], way.heights[i + 1], (k + 0.5) / count) - size.y * 0.16, spot.y)))
		StoneWork.boulder(_sketch_at(spot), place, size, _rng, StoneWork.tone(FIELD_STONE, _rng, 0.2))


## A step for every hand's breadth of climb.
func _build_steps(way: GradedWay) -> void:
	var climbed: float = 0.0
	var steep: float = steps_from if way.kind == GradedWay.Kind.FOOT else 0.24
	for i: int in range(1, way.line.size() - 1):
		var grade: float = way.grade_at(i)
		var at: Vector2 = way.line[i]
		if absf(grade) < steep or _shape.is_wet(at.x, at.y, 1.1):
			climbed = 0.0
			continue
		var part: float = way.line[i].distance_to(way.line[i + 1])
		var walked: float = (step_rise - climbed) / absf(grade)
		while walked < part:
			_lay_step(way, i, walked / part, signf(grade))
			walked += step_rise / absf(grade) * _rng.randf_range(0.75, 1.35)
		climbed = maxf(step_rise - (walked - part) * absf(grade), 0.0)


func _lay_step(way: GradedWay, i: int, part: float, uphill: float) -> void:
	var at: Vector2 = way.line[i].lerp(way.line[i + 1], part)
	var across: Vector2 = way.right_at(i).rotated(_rng.randf_range(-0.16, 0.16))
	var along: Vector2 = -across.orthogonal() * uphill
	var half: float = way.half if way.kind == GradedWay.Kind.STREET else way.half - 0.42
	var middle: Vector3 = _shape.on_ground(at)
	var right := Vector3(across.x, 0, across.y)
	# Pieces with logs and pieces with stones take turns.
	if way.kind == GradedWay.Kind.FOOT and _shape.growing_height(way.heights[i]) < stone_above and sin(i * 0.37) > -0.4:
		var from: Vector3 = middle - right * half * _rng.randf_range(0.72, 1.12)
		var to: Vector3 = middle + right * half * _rng.randf_range(0.72, 1.12)
		_sketch_at(at).cut_log(_local(middle) + from - middle, _local(middle) + to - middle, _rng.randf_range(0.06, 0.10), BuildingParts.shade(BuildingParts.OLD_LOG, _rng), BuildingParts.CUT_WOOD)
		for end: Vector3 in [from.lerp(to, 0.12), from.lerp(to, 0.88)]:
			var peg: Vector3 = end - Vector3(along.x, 0, along.y) * 0.11
			_stick(peg + Vector3.DOWN * 0.3, peg + Vector3.UP * 0.09, 0.03, 0.028, 5, BuildingParts.shade(BuildingParts.LOG, _rng))
		return
	var reached: float = -half
	while reached < half - 0.15:
		var wide: float = minf(_rng.randf_range(0.42, 0.85), half - reached + 0.1)
		var spot: Vector2 = at + across * (reached + wide * 0.5)
		reached += wide + 0.02
		var place := Transform3D(Basis(Vector3.UP, atan2(-across.y, across.x) + _rng.randf_range(-0.08, 0.08)), _local(Vector3(spot.x, middle.y - 0.03, spot.y)))
		StoneWork.step(_sketch_at(spot), place, wide * 1.04, _rng.randf_range(0.40, 0.54), _rng.randf_range(0.10, 0.14), _rng, StoneWork.tone(FIELD_STONE, _rng, 0.16))


## Half a trunk on two stones, turned towards the view.
func _build_bench(at: Vector2, view: Vector2) -> void:
	var foot: Vector3 = _shape.on_ground(at)
	var turn := Basis(Vector3.UP, atan2(view.x, view.y))
	var sketch: MeshSketch = _sketch_at(at)
	sketch.begin_house(_local(foot).y, _rng.randf())
	var put := func(spot: Vector3, size: Vector3, tilt: Basis) -> void:
		StoneWork.boulder(sketch, Transform3D(turn * tilt, _local(foot) + turn * spot), size, _rng, StoneWork.tone(FIELD_STONE, _rng, 0.15))
	for side: float in [-0.62, 0.62]:
		put.call(Vector3(side, 0.12, 0), Vector3(0.42, 0.56, 0.46), Basis(Vector3.UP, side * 0.3))
	# The trunk was split with wedges: flat above, bark and round below.
	var wood: Color = BuildingParts.shade(BuildingParts.OLD_LOG * 0.95, _rng, 0.1)
	wood.a = 0.0
	var lie: Basis = turn * Basis(Vector3.BACK, 0.02)
	sketch.hewn(_local(foot) + turn * Vector3(0, 0.44, 0), Vector3(1.9, 0.09, 0.38), wood, lie, MeshSketch.ALL_FACES, _rng, 0.014, 0.4)
	sketch.hewn(_local(foot) + turn * Vector3(0, 0.375, 0), Vector3(1.86, 0.08, 0.27), wood * Color(0.7, 0.66, 0.6, 1.0), lie, MeshSketch.ALL_FACES, _rng, 0.014, 0.4)
	BuildingParts.add_box(_body, foot + Vector3.UP * 0.25, Vector3(1.9, 0.5, 0.42), turn)
	# A flat stone for the feet and a boulder to lean the pack on.
	StoneWork.step(sketch, Transform3D(turn * Basis(Vector3.UP, 0.12), _local(foot) + turn * Vector3(0.1, -0.03, 0.62)), 1.05, 0.52, 0.09, _rng, StoneWork.tone(FIELD_STONE, _rng, 0.1))
	put.call(Vector3(-1.35, 0.14, 0.1), Vector3(0.66, 0.6, 0.55), Basis.from_euler(Vector3(0.12, 0.5, -0.1)))
