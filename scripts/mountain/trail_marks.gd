extends Node3D
## What stands along the path to the pass: footbridge, wayside crosses, poles
## that show the way in snow, and the shelter.

## Where crosses stand, as a share of the whole path. One more marks the top.
@export var cross_places: Array[float] = [0.03, 0.30, 0.55, 0.80]
@export var pole_gap: float = 17.0
## Poles stand only up here, where snow hides the path.
@export var poles_from_height: float = 170.0
## Where the tall cross stands; INF = at the end of the path.
@export var summit_cross := Vector2.INF
@export var has_summit: bool = true
@export var bridge_length: float = 8.0
@export var bridge_width: float = 1.7
@export var cart_bridge_width: float = 2.9
@export var ramp_length: float = 2.2

var _ways: Ways = Ways.shared()
var _shape: TerrainShape = TerrainShape.shared()
var _rng := RandomNumberGenerator.new()
var _sketch := MeshSketch.new()
var _body := StaticBody3D.new()


func _ready() -> void:
	_rng.seed = 12
	add_child(_body)
	var count: int = _ways.trail.size()
	if count > 0:
		for place: float in cross_places:
			_build_cross(int(place * count), 2.5)
		if has_summit:
			_build_cross(count - 3 if summit_cross == Vector2.INF else _ways.nearest_index(_ways.trail, summit_cross), 3.2)
		_build_poles()
	for bridge: Array in _ways.bridges:
		bridge_length = bridge[4]
		var rails: Array[float] = [1.0]
		if bridge[3] > 2.0:
			rails.append(-1.0)
		_build_bridge(bridge[0], bridge[1], bridge[2], bridge[3], rails)
	# On the big map the bridges are known already, with their lengths.
	for crossing: Vector2 in _ways.crossings if _shape is not TrueShape else PackedVector2Array():
		_build_bridge(crossing, _direction(_ways.nearest_index(_ways.trail, crossing)), _ways.trail_height_near(crossing), bridge_width, [1.0])
	for crossing: Array in _ways.lane_crossings:
		_build_bridge(crossing[0], crossing[1], crossing[2], cart_bridge_width, [-1.0, 1.0])
	if not _sketch.is_empty():
		BuildingParts.add_mesh(self, _sketch)
	_place_shelter()


func _direction(index: int) -> Vector2:
	var last: int = _ways.trail.size() - 1
	return (_ways.trail[mini(index + 2, last)] - _ways.trail[maxi(index - 2, 0)]).normalized()


func _beside(index: int, side: float) -> Vector3:
	var along: Vector2 = _direction(index)
	var at: Vector2 = _ways.trail[index] + Vector2(-along.y, along.x) * side
	return Vector3(at.x, _shape.height_at(at.x, at.y), at.y)


## Weathered cross on a heap of stones, with a small roof.
func _build_cross(index: int, high: float) -> void:
	var foot: Vector3 = _beside(index, 2.1)
	var along: Vector2 = _direction(index)
	# It looks at whoever comes up.
	var turn := Basis(Vector3.UP, atan2(-along.x, -along.y))
	var wood: Color = BuildingParts.OLD_LOG
	_sketch.box(foot + Vector3.UP * (high * 0.5 - 0.2), Vector3(0.14, high + 0.4, 0.11), wood, turn)
	_sketch.box(foot + Vector3.UP * high * 0.74, Vector3(high * 0.52, 0.13, 0.10), wood, turn)
	for side: float in [-1.0, 1.0]:
		_sketch.box(foot + Vector3.UP * (high + 0.10) + turn * Vector3(side * 0.17, 0, 0), Vector3(0.42, 0.035, 0.30), BuildingParts.shade(BuildingParts.SHINGLE, _rng),
				turn * Basis(Vector3.BACK, -side * 0.6))
	for i: int in 14:
		var out: Vector3 = Vector3(_rng.randf_range(0.1, 0.5), 0, 0).rotated(Vector3.UP, _rng.randf() * TAU)
		_sketch.box(foot + out + Vector3.UP * (0.24 - out.length() * 0.4), Vector3(0.3, 0.2, 0.24) * _rng.randf_range(0.7, 1.2), BuildingParts.shade(BuildingParts.STONE, _rng), Basis(Vector3.UP, _rng.randf() * TAU))
	BuildingParts.add_box(_body, foot + Vector3.UP * high * 0.5, Vector3(0.4, high, 0.4))


func _build_poles() -> void:
	var way: float = 0.0
	var side: float = 1.0
	for i: int in range(1, _ways.trail.size()):
		way += _ways.trail[i].distance_to(_ways.trail[i - 1])
		if way < pole_gap or _shape.growing_height(_ways.trail_heights[i]) < poles_from_height or _near_bench(_ways.trail[i]):
			continue
		way = 0.0
		side = -side
		var foot: Vector3 = _beside(i, side * 1.35)
		var top: Vector3 = foot + Vector3(_rng.randf_range(-0.12, 0.12), _rng.randf_range(1.7, 2.1), _rng.randf_range(-0.12, 0.12))
		_sketch.stick(foot + Vector3.DOWN * 0.4, top, 0.055, 0.04, 6, BuildingParts.shade(BuildingParts.LOG * 0.8, _rng))
		# A wisp of straw makes it stand out against white.
		for k: int in 5:
			var turn: float = _rng.randf() * TAU
			_sketch.stick(top + Vector3.DOWN * 0.15, top + Vector3(cos(turn) * 0.13, 0.12, sin(turn) * 0.13), 0.02, 0.01, 4, Color(0.30, 0.22, 0.09, 0.0))


## Nothing stands in the view from a bench.
func _near_bench(at: Vector2) -> bool:
	return _shape.rests.any(func(rest: Array) -> bool: return at.distance_to(rest[0]) < 5.0)


## Trunks over the brook, with boards, rails and a ramp at each end.
func _build_bridge(crossing: Vector2, along: Vector2, level: float, wide: float, rails: Array[float]) -> void:
	var a: Vector3 = _bridge_end(crossing - along * bridge_length * 0.5, level)
	var b: Vector3 = _bridge_end(crossing + along * bridge_length * 0.5, level)
	var turn: Basis = Basis.looking_at(b - a)
	for side: float in [-0.3, 0.0, 0.3]:
		_sketch.stick(a + turn * Vector3(side * wide, -0.17, 0.3), b + turn * Vector3(side * wide, -0.17, -0.3), 0.15, 0.13, 7, BuildingParts.LOG)
	_lay_deck(a, b, wide)
	for end: Array in [[a, -along], [b, along]]:
		var out: Vector2 = Vector2(end[0].x, end[0].z) + end[1] * ramp_length
		var foot := Vector3(out.x, _shape.height_at(out.x, out.y) - 0.12, out.y)
		if end[0] == a:
			_lay_deck(foot, a, wide)
		else:
			_lay_deck(b, foot, wide)
	for side: float in rails:
		var edge: Vector3 = turn * Vector3(side * wide * 0.5, 0, 0)
		for i: int in 4:
			var foot: Vector3 = a.lerp(b, i / 3.0) + edge
			_sketch.stick(foot + Vector3.DOWN * 0.3, foot + Vector3.UP * 0.95, 0.05, 0.045, 6, BuildingParts.OLD_LOG)
		var rail: Vector3 = edge + Vector3.UP * 0.9
		_sketch.stick(a + rail, b + rail, 0.045, 0.04, 6, BuildingParts.OLD_LOG)


func _bridge_end(at: Vector2, level: float) -> Vector3:
	return Vector3(at.x, maxf(_shape.height_at(at.x, at.y) + 0.05, level), at.y)


## Cross boards from a to b that can be walked on.
func _lay_deck(a: Vector3, b: Vector3, wide: float) -> void:
	var turn: Basis = Basis.looking_at(b - a)
	var long: float = a.distance_to(b)
	var boards: int = int(long / 0.24)
	for i: int in boards:
		_sketch.box(a.lerp(b, (i + 0.5) / boards) + turn * Vector3(_rng.randf_range(-0.05, 0.05), 0, 0), Vector3(wide, 0.06, 0.225), BuildingParts.shade(BuildingParts.OLD_LOG, _rng, 0.3), turn)
	BuildingParts.add_box(_body, (a + b) * 0.5 + turn * Vector3(0, -0.12, 0), Vector3(wide, 0.3, long), turn)


func _place_shelter() -> void:
	var at: Vector2 = _ways.shelter
	if at == Vector2.INF:
		return
	var near: Vector2 = _ways.trail[_ways.nearest_index(_ways.trail, at)] - at
	var shelter := Shelter.new()
	shelter.name = "Shelter"
	shelter.position = Vector3(at.x, _shape.height_at(at.x, at.y), at.y)
	# The door looks towards the path, in a step of 90 degrees.
	shelter.rotation.y = roundf(atan2(near.x, near.y) / (PI * 0.5)) * PI * 0.5
	add_child(shelter)
