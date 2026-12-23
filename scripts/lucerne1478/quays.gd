extends Node3D
## Walls of stone where the town meets the water: along the Reuss and the lake,
## and both sides of the brook of Kriens.

@export var piece: float = 4.0
@export var thick: float = 0.7
@export var over_street: float = 0.12
@export var reach: float = 620.0
## Every so many metres stones of another kind: a pillar, rings for boats, steps.
@export var bridge_side: float = 3.8
@export var bridge_room: float = 0.7
@export var pillar_gap: float = 13.0

const PART: float = 160.0              ## the walls are cut into meshes of about this length

var _shape: Lucerne1478Shape = TerrainShape.shared()
var _bridges: Array[PackedVector2Array] = []
var _rng := RandomNumberGenerator.new()
var _body := StaticBody3D.new()


func _ready() -> void:
	_rng.seed = 1190
	add_child(_body)
	for called: String in Plan1478.PLAN.data.bridges:
		_bridges.append(Plan1478.bridge(called))
	for bank: String in ["right_bank", "left_bank"]:
		_line(Plan1478.line(bank), 0.0)
	var brook: PackedVector2Array = Plan1478.points(Plan1478.PLAN.data.brook[1])
	var half: float = float(Plan1478.PLAN.data.brook[0]) + 0.25
	for side: float in [-1.0, 1.0]:
		var edge := PackedVector2Array()
		var course: PackedVector2Array = GradedWay.even_steps(brook, 4.0)
		for i: int in course.size():
			var along: Vector2 = (course[mini(i + 1, course.size() - 1)] - course[maxi(i - 1, 0)]).normalized()
			edge.append(course[i] + along.orthogonal() * side * half)
		_line(edge, 1.0)


## A wall along a line, only within the town. `low` = 1: a mere edge of stone.
func _line(line: PackedVector2Array, low: float) -> void:
	var course: PackedVector2Array = GradedWay.even_steps(line, piece, true)
	var sketch := MeshSketch.new()
	var walked: float = 0.0
	var origin := Vector3.INF
	for i: int in course.size() - 1:
		var a: Vector2 = course[i]
		var b: Vector2 = course[i + 1]
		var middle: Vector2 = (a + b) * 0.5
		if maxf(absf(middle.x), absf(middle.y)) > TerrainShape.HALF or _shape.town_distance(middle.x, middle.y) > 5.5 or a.distance_to(b) < 0.05:
			continue
		if low > 0.0 and _shape.lake_distance(middle.x, middle.y) < 1.0:
			continue
		var along: Vector2 = (b - a).normalized()
		var land: Vector2 = along.orthogonal()
		if _wetness(middle + land * 1.6) > _wetness(middle - land * 1.6):
			land = -land
		var street: float = _shape.height_at(middle.x + land.x * 2.6, middle.y + land.y * 2.6)
		var top: float = street + over_street
		var bottom: float = _shape.height_at(middle.x - land.x * 1.4, middle.y - land.y * 1.4) - 0.6
		if top - bottom < 0.5:
			continue
		if origin == Vector3.INF:
			origin = Vector3(middle.x, 0.0, middle.y)
		var under_bridge: bool = _is_under_bridge(middle)
		if under_bridge:
			top -= bridge_room
		var turn := Basis(Vector3.UP, atan2(-along.y, along.x))
		var spot: Vector2 = middle + land * thick * 0.5
		var long: float = a.distance_to(b)
		_courses(sketch, Vector3(spot.x, 0, spot.y) - origin, bottom, top, long + 0.12, turn)
		sketch.box(Vector3(spot.x, top + 0.05, spot.y) - origin, Vector3(long + 0.1, 0.16, thick + 0.18), BuildingParts.shade(TownParts.STONE * 1.2, _rng, 0.1), turn)
		BuildingParts.add_box(_body, Vector3(spot.x, (top + bottom) * 0.5 + 0.06, spot.y), Vector3(long + 0.1, top - bottom + 0.12, thick + 0.1), turn)
		if under_bridge:
			continue
		# The street behind joins without a gap.
		var behind: Vector2 = middle + land * (thick + 1.0)
		sketch.box(Vector3(behind.x, street - 0.06, behind.y) - origin, Vector3(long + 0.4, 0.14, 2.2), BuildingParts.shade(TownParts.STONE * 0.95, _rng, 0.08), turn)
		BuildingParts.add_box(_body, Vector3(behind.x, street - 0.1, behind.y), Vector3(long + 0.4, 0.24, 2.2), turn)
		walked += long
		if low == 0.0 and fmod(walked, pillar_gap) < long:
			var foot: Vector2 = middle - land * 0.18
			sketch.box(Vector3(foot.x, (top + bottom) * 0.5 - 0.1, foot.y) - origin, Vector3(0.9, top - bottom - 0.2, 0.6), BuildingParts.shade(TownParts.STONE * 0.9, _rng, 0.1), turn)
		if walked > PART:
			_finish(sketch, origin)
			sketch = MeshSketch.new()
			origin = Vector3.INF
			walked = 0.0
	if origin != Vector3.INF:
		_finish(sketch, origin)


## Bridges come ashore over the wall.
func _is_under_bridge(at: Vector2) -> bool:
	for bridge: PackedVector2Array in _bridges:
		for i: int in bridge.size() - 1:
			if at.distance_to(Geometry2D.get_closest_point_to_segment(at, bridge[i], bridge[i + 1])) < bridge_side:
				return true
	return false


func _wetness(at: Vector2) -> float:
	return minf(_shape.lake_distance(at.x, at.y), _shape.shores.river_at(at.x, at.y).x) * -1.0


## Rows of stone, the lowest dark and green from the water.
func _courses(sketch: MeshSketch, at: Vector3, bottom: float, top: float, long: float, turn: Basis) -> void:
	var y: float = top
	while y > maxf(bottom, -0.7):
		var high: float = minf(_rng.randf_range(0.34, 0.52), y - bottom)
		var color: Color = BuildingParts.shade(TownParts.STONE, _rng, 0.12)
		if y < 0.55:
			color = color.lerp(Color(0.20, 0.23, 0.13, color.a), 0.55)
		sketch.box(at + Vector3.UP * (y - high * 0.5), Vector3(long, high, thick + _rng.randf_range(-0.05, 0.05)), color, turn)
		y -= high
	if y > bottom:
		sketch.box(at + Vector3.UP * (y + bottom) * 0.5, Vector3(long, y - bottom, thick), TownParts.STONE * Color(0.55, 0.6, 0.5, 1.0), turn)


func _finish(sketch: MeshSketch, origin: Vector3) -> void:
	var wall: MeshInstance3D = BuildingParts.add_mesh(self, sketch)
	wall.position = origin
	wall.visibility_range_end = reach
