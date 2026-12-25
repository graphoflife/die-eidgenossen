extends Node3D
## Quay wall with its railing, gravel promenade, kerbs, road and pavement, cut
## into pieces along the water. The same for every year of the promenade.

@export var piece: float = 3.0
@export var pieces_per_mesh: int = 40
@export var rail_height: float = 1.02
@export var rail_reach: float = 220.0
## Metres between two posts of the railing.
@export var post_gap: float = 3.0
## Openings of the railing at the landing stages: middle and half width.
@export var gaps: Array[Vector2] = [Vector2(170, 4), Vector2(560, 4)]

const THICK: float = 0.7

var _body := StaticBody3D.new()


func _ready() -> void:
	add_child(_body)
	var steps: int = int(QuayPlan.along_at(TerrainShape.HALF - 2.0) / piece)
	for first: int in range(0, steps, pieces_per_mesh):
		_stretch(first, mini(first + pieces_per_mesh, steps))
	_wall(GradedWay.even_steps(QuayPlan.river_bank(), 4.0, true), 1.0)
	_wall(GradedWay.even_steps(QuayPlan.south_bank(), 4.0, true), -1.0)
	_squares()


func _stretch(first: int, last: int) -> void:
	var ground := MeshSketch.new()
	var rail := MeshSketch.new()
	var middle: Vector2 = QuayPlan.spot((first + last) * 0.5 * piece, 0.0)
	var origin := Vector3(middle.x, 0.0, middle.y)
	var top: float = QuayShape.QUAY
	for i: int in range(first, last):
		var a: float = i * piece
		var b: float = a + piece
		_strip(ground, origin, a, b, QuayPlan.GRAVEL, top + 0.05, ModernParts.GRAVEL)
		_strip(ground, origin, a, b, QuayPlan.ROAD, top + 0.04, ModernParts.ASPHALT)
		_strip(ground, origin, a, b, QuayPlan.PAVEMENT + Vector2(0.15, 0.5), top + 0.15, ModernParts.SLABS)
		var turn := Basis(Vector3.UP, QuayPlan.turn(a + piece * 0.5))
		BuildingParts.add_box(_body, _at(a + piece * 0.5, QuayPlan.GRAVEL.y * 0.5, top - 0.15), Vector3(piece + 0.3, 0.4, QuayPlan.GRAVEL.y), turn)
		for kerb: float in [QuayPlan.GRAVEL.y + 0.1, QuayPlan.PAVEMENT.x + 0.1]:
			ground.box(_at(a + piece * 0.5, kerb, top + 0.02) - origin, Vector3(piece + 0.04, 0.28, 0.22), ModernParts.GRANITE, turn)
		_wall_piece(ground, origin, QuayPlan.spot(a, 0.0), QuayPlan.spot(b, 0.0), QuayPlan.inward(a + piece * 0.5))
		if gaps.any(func(gap: Vector2) -> bool: return absf(a + piece * 0.5 - gap.x) < gap.y):
			continue
		_railing(rail, origin, a, b)
	ModernParts.add_mesh(self, ground, origin)
	ModernParts.add_mesh(self, rail, origin, rail_reach)


func _at(along: float, inland: float, up: float) -> Vector3:
	var spot: Vector2 = QuayPlan.spot(along, inland)
	return Vector3(spot.x, up, spot.y)


func _strip(sketch: MeshSketch, origin: Vector3, a: float, b: float, inland: Vector2, up: float, color: Color) -> void:
	sketch.quad(_at(a, inland.x, up) - origin, _at(a, inland.y, up) - origin, _at(b, inland.y, up) - origin, _at(b, inland.x, up) - origin, color)


func _railing(rail: MeshSketch, origin: Vector3, a: float, b: float) -> void:
	const IN: float = 0.35
	var foot: float = QuayShape.QUAY + 0.1
	var from: Vector3 = _at(a, IN, foot) - origin
	var to: Vector3 = _at(b, IN, foot) - origin
	rail.stick(from, from + Vector3.UP * rail_height, 0.045, 0.035, 6, ModernParts.IRON)
	rail.stick(from + Vector3.UP * rail_height, from + Vector3.UP * (rail_height + 0.10), 0.06, 0.02, 6, ModernParts.IRON)
	for high: float in [0.16, 0.56, 0.98]:
		rail.stick(from + Vector3.UP * high, to + Vector3.UP * high, 0.026, 0.026, 5, ModernParts.IRON)
	for k: int in range(1, 12):
		var at: Vector3 = from.lerp(to, k / 12.0)
		rail.stick(at + Vector3.UP * 0.16, at + Vector3.UP * 0.98, 0.010, 0.010, 3, ModernParts.IRON)
	var turn := Basis(Vector3.UP, QuayPlan.turn((a + b) * 0.5))
	BuildingParts.add_box(_body, (from + to) * 0.5 + origin + Vector3.UP * 0.55, Vector3(from.distance_to(to) + 0.05, 1.2, 0.10), turn)


func _wall_piece(sketch: MeshSketch, origin: Vector3, a: Vector2, b: Vector2, inland: Vector2) -> void:
	var along: Vector2 = (b - a).normalized()
	var turn := Basis(Vector3.UP, atan2(-along.y, along.x))
	var spot: Vector2 = (a + b) * 0.5 + inland * THICK * 0.5
	var top: float = QuayShape.QUAY
	var bottom: float = -QuayShape.WALL_FOOT - 1.0
	var long: float = a.distance_to(b) + 0.06
	var row: float = top
	while row > -0.7:
		sketch.box(Vector3(spot.x, row - 0.3, spot.y) - origin, Vector3(long, 0.58, THICK), ModernParts.STONE * (Color(0.72, 0.78, 0.66) if row < 0.7 else Color.WHITE), turn)
		row -= 0.6
	sketch.box(Vector3(spot.x, (row + bottom) * 0.5, spot.y) - origin, Vector3(long, row - bottom, THICK), ModernParts.STONE * Color(0.5, 0.56, 0.45), turn)
	sketch.box(Vector3(spot.x, top + 0.04, spot.y) - origin, Vector3(long, 0.20, THICK + 0.2), ModernParts.GRANITE * Color(1.35, 1.35, 1.3), turn)
	BuildingParts.add_box(_body, Vector3(spot.x, (top + bottom) * 0.5 + 0.07, spot.y), Vector3(long, top - bottom + 0.14, THICK + 0.1), turn)


## The other banks: wall and a strip of slabs. `side` = where the land lies.
func _wall(line: PackedVector2Array, side: float) -> void:
	var sketch := MeshSketch.new()
	var origin := Vector3.INF
	for i: int in line.size() - 1:
		var middle: Vector2 = (line[i] + line[i + 1]) * 0.5
		if maxf(absf(middle.x), absf(middle.y)) > TerrainShape.HALF - 1.0:
			continue
		if origin == Vector3.INF:
			origin = Vector3(middle.x, 0, middle.y)
		var along: Vector2 = (line[i + 1] - line[i]).normalized()
		var inland := Vector2(along.y, -along.x) * side
		_wall_piece(sketch, origin, line[i], line[i + 1], inland)
		var behind: Vector2 = middle + inland * 5.0
		BuildingParts.add_box(_body, Vector3(behind.x, QuayShape.QUAY - 0.15, behind.y), Vector3(line[i].distance_to(line[i + 1]) + 0.6, 0.4, 9.4), Basis(Vector3.UP, atan2(-along.y, along.x)))
		var a: Vector2 = line[i] + inland * THICK
		var b: Vector2 = line[i + 1] + inland * THICK
		var up := Vector3.UP * (QuayShape.QUAY + 0.05) - origin
		var corners: Array[Vector2] = [a, a + inland * 9.0, b + inland * 9.0, b]
		if side < 0.0:
			corners.reverse()
		sketch.quad(Vector3(corners[0].x, 0, corners[0].y) + up, Vector3(corners[1].x, 0, corners[1].y) + up, Vector3(corners[2].x, 0, corners[2].y) + up, Vector3(corners[3].x, 0, corners[3].y) + up, ModernParts.SLABS)
	ModernParts.add_mesh(self, sketch, origin if origin != Vector3.INF else Vector3.ZERO)


func _squares() -> void:
	var sketch := MeshSketch.new()
	var ups: Array[Vector3] = [Vector3.UP, Vector3.UP, Vector3.UP]
	var tint: Array[Color] = [ModernParts.ASPHALT, ModernParts.ASPHALT, ModernParts.ASPHALT]
	for one: Array in QuayPlan.PLAN.data.squares:
		var outline: PackedVector2Array = QuayPlan.points(one)
		var corners: PackedInt32Array = Geometry2D.triangulate_polygon(outline)
		for i: int in range(0, corners.size(), 3):
			var p: Array[Vector3] = []
			for k: int in 3:
				var at: Vector2 = outline[corners[i + k]]
				p.append(Vector3(at.x, QuayShape.QUAY + 0.06, at.y))
			# Clockwise seen from above.
			if (p[2] - p[0]).cross(p[1] - p[0]).y < 0.0:
				p.reverse()
			sketch.triangle(p[0], p[1], p[2], ups, tint)
	ModernParts.add_mesh(self, sketch)
