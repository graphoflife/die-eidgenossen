extends Node3D
## Walls of stone where the town meets the water: along the Reuss and the lake,
## and both sides of the brook of Kriens. Made of the building kit, see
## docs/BUILDING_KIT.md; here stands only where and how high.

@export var piece: float = 1.6
@export var over_street: float = 0.12
## Nowhere lower than this over the water.
@export var over_water: float = 0.55
@export var bridge_side: float = 3.8
@export var bridge_room: float = 0.7
## Stairs down to the water every so many metres.
@export var stairs_gap: float = 62.0

const PART: int = 40                   ## so many pieces share a mesh
const STREET_FROM: float = 2.9         ## behind the wall, where the street is measured
const OUTSIDE: float = 5.5             ## metres from the town where the walls end

var _shape: Lucerne1478Shape = TerrainShape.shared()
var _bridges: Array[PackedVector2Array] = []


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	for called: String in Plan1478.PLAN.data.bridges:
		_bridges.append(Plan1478.bridge(called))
	for bank: String in ["right_bank", "left_bank"]:
		_build(Plan1478.line(bank), false)
	var brook: Array = Plan1478.PLAN.data.brook
	for side: float in [-1.0, 1.0]:
		_build(KitLine.beside(Plan1478.points(brook[1]), side * (float(brook[0]) + 0.2)), true)


func _build(course: PackedVector2Array, brook: bool) -> void:
	var line := KitLine.new(course, piece, false)
	if _lies_left(line):
		course.reverse()
		line = KitLine.new(course, piece, false)
	var wall := KitWall.new()
	wall.line = line
	wall.paving = 1.0 if brook else 2.4
	wall.thick = 0.5 if brook else 0.75
	wall.pillar_gap = 0.0 if brook else 13.0
	var count: int = line.size()
	var water := PackedFloat32Array()
	var back: float = wall.thick + wall.paving
	for i: int in count:
		var out: Vector3 = line.at(i, -0.6)
		water.append(_shape.water_level_at(out.x, out.z))
	line.level_over(func(i: int) -> float:
		var street: Vector3 = line.at(i, back)
		return maxf(_shape.height_at(street.x, street.z) + over_street, water[i] + over_water) if _is_town(line.points[i]) else -INF)
	line.even_out(5.0, 0.12)
	wall.wet_to = water[count >> 1] + 0.45 if brook else 0.45
	wall.prepare()
	for i: int in count:
		var out: Vector3 = line.at(i, -1.2)
		var street: Vector3 = line.at(i, back)
		wall.foot.append(minf(_shape.height_at(out.x, out.z), water[i]) - 0.6)
		wall.behind.append(_shape.height_at(street.x, street.z) + 0.012)
	for i: int in count - 1:
		var middle: Vector2 = (line.points[i] + line.points[i + 1]) * 0.5
		wall.left_out.append(int(not _is_town(middle) or (brook and _shape.lake_distance(middle.x, middle.y) < 0.4)))
		wall.lowered.append(bridge_room if not brook and _is_under_bridge(middle) else 0.0)
	for from: int in range(0, count - 1, PART):
		var to: int = mini(from + PART, count - 1)
		var middle: Vector2 = line.points[(from + to) >> 1]
		var part := KitPiece.new(Vector3(middle.x, 0.0, middle.y))
		wall.draw(part, from, to)
		if not brook:
			_add_stairs(wall, part, from, to)
		if not part.is_empty():
			for node: Node3D in part.nodes():
				add_child(node)


## Only where the wall runs straight and free water lies in front.
func _add_stairs(wall: KitWall, part: KitPiece, from: int, to: int) -> void:
	for i: int in range(from, to - 4):
		if floorf(wall.line.walked[i] / stairs_gap) == floorf(wall.line.walked[i + 1] / stairs_gap):
			continue
		var free: bool = true
		for k: int in range(maxi(i - 2, 0), i + 5):
			free = free and wall.is_built(k) and wall.lowered[k] == 0.0 and wall.line.way_at(i).dot(wall.line.way_at(k)) > 0.995
			var out: Vector3 = wall.line.at(k, -2.0)
			free = free and _shape.height_at(out.x, out.z) < -0.7
		if free:
			wall.stairs(part, i, -0.9)


func _is_town(at: Vector2) -> bool:
	return maxf(absf(at.x), absf(at.y)) < TerrainShape.HALF and _shape.town_distance(at.x, at.y) < OUTSIDE


func _lies_left(line: KitLine) -> bool:
	var votes: int = 0
	for i: int in range(0, line.size(), 3):
		var right: Vector3 = line.at(i, 2.0)
		var left: Vector3 = line.at(i, -2.0)
		votes += 1 if _dryness(right) < _dryness(left) else -1
	return votes > 0


func _dryness(at: Vector3) -> float:
	return minf(_shape.lake_distance(at.x, at.z), _shape.shores.river_at(at.x, at.z).x)


## Bridges come ashore over the wall.
func _is_under_bridge(at: Vector2) -> bool:
	for bridge: PackedVector2Array in _bridges:
		for i: int in bridge.size() - 1:
			if at.distance_to(Geometry2D.get_closest_point_to_segment(at, bridge[i], bridge[i + 1])) < bridge_side:
				return true
	return false
