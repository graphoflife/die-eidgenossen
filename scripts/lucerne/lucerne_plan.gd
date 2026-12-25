class_name LucernePlan
extends RefCounted
## Where everything in Lucerne stands. Only data and distances. The streets
## follow the old town loosely; the houses along them are laid out by rule.
## x = east, y of Vector2 = south.

static var KAPELLBRUECKE: PackedVector2Array = PackedVector2Array([Vector2(45, 67), Vector2(37, 24), Vector2(12, -20), Vector2(-3, -64)])
static var HOFBRUECKE: PackedVector2Array = PackedVector2Array([Vector2(97, -113), Vector2(150, -148), Vector2(206, -171)])
static var SPREUERBRUECKE: PackedVector2Array = PackedVector2Array([Vector2(-268, 23), Vector2(-258, -4), Vector2(-250, -35)])
static var REUSSBRUECKE: PackedVector2Array = PackedVector2Array([Vector2(-142, 28), Vector2(-139, -45)])
const WATER_TOWER := Vector2(49, 14)
const HOFKIRCHE := Vector2(250, -191)
const FRANCISCANS := Vector2(-104, 103)
const PETERSKAPELLE := Vector2(22, -96)
## Mills in the river: x, z, turn.
const MILLS: Array[Vector3] = [Vector3(-272, -8, 0.32), Vector3(-263, -24, 0.32), Vector3(-279, 8, 0.32)]
## Houses with their back in the water: from x to x beside the river street.
const WATERSIDE: Array[Vector2] = [Vector2(-131, -98), Vector2(-87, -65), Vector2(-48, -27)]
const LANDING := Vector2(63, 80)

## Half width and course of each street.
const STREETS: Array[Array] = [
	[3.2, [Vector2(-292, -50), Vector2(-200, -52), Vector2(-120, -59), Vector2(-40, -73), Vector2(40, -81), Vector2(74, -86)]],
	[3.0, [Vector2(-296, -84), Vector2(-200, -90), Vector2(-120, -97), Vector2(-30, -111), Vector2(72, -112), Vector2(99, -114)]],
	[2.6, [Vector2(-268, -122), Vector2(-180, -130), Vector2(-90, -142), Vector2(20, -148), Vector2(64, -146)]],
	[2.2, [Vector2(-235, -50), Vector2(-235, -126)]], [2.2, [Vector2(-150, -56), Vector2(-148, -134)]],
	[2.2, [Vector2(-72, -67), Vector2(-76, -144)]], [2.2, [Vector2(8, -78), Vector2(10, -148)]],
	[1.6, [Vector2(-110, -139), Vector2(-108, -200)]],
	[2.4, [Vector2(-3, -66), Vector2(-3, -78)]], [2.4, [Vector2(-139, -47), Vector2(-138, -58)]], [2.4, [Vector2(-250, -37), Vector2(-248, -51)]],
	[3.0, [Vector2(-262, 38), Vector2(-180, 37), Vector2(-100, 43), Vector2(-30, 65), Vector2(20, 83), Vector2(62, 86)]],
	[2.8, [Vector2(-240, 68), Vector2(-160, 70), Vector2(-70, 82), Vector2(0, 106), Vector2(44, 110)]],
	[3.0, [Vector2(-142, 30), Vector2(-150, 38), Vector2(-170, 44), Vector2(-170, 126)]],
	[2.2, [Vector2(-60, 56), Vector2(-62, 84)]], [2.2, [Vector2(45, 69), Vector2(45, 110)]], [2.2, [Vector2(-268, 25), Vector2(-262, 38)]],
]
## Middle x, z and radius of each square.
const SQUARES: Array[Vector3] = [Vector3(-112, -95, 14), Vector3(-34, -78, 10), Vector3(14, -84, 10), Vector3(-104, 82, 9), Vector3(58, 82, 10), Vector3(214, -176, 11)]
static var ROADS: Array[PackedVector2Array] = [
	PackedVector2Array([Vector2(-170, 124), Vector2(-185, 165), Vector2(-240, 212), Vector2(-320, 244), Vector2(-390, 258), Vector2(-450, 262), Vector2(-508, 272)]),
	PackedVector2Array([Vector2(214, -172), Vector2(250, -160), Vector2(290, -166), Vector2(330, -186), Vector2(366, -196), Vector2(402, -186), Vector2(438, -198),
		Vector2(474, -222), Vector2(508, -256)]),
	PackedVector2Array([Vector2(-300, -48), Vector2(-350, -80), Vector2(-400, -98), Vector2(-450, -112), Vector2(-508, -140)]),
]
static var NORTH_WALL: PackedVector2Array = PackedVector2Array([Vector2(-300, -40), Vector2(-306, -112), Vector2(-282, -196), Vector2(-190, -228), Vector2(-80, -232), Vector2(20, -220), Vector2(76, -182), Vector2(90, -122), Vector2(88, -100)])
static var SOUTH_WALL: PackedVector2Array = PackedVector2Array([Vector2(-276, 28), Vector2(-272, 62), Vector2(-250, 100), Vector2(-170, 126), Vector2(-60, 130), Vector2(10, 134), Vector2(62, 126), Vector2(78, 98)])
static var NORTH_QUARTER: PackedVector2Array = PackedVector2Array([Vector2(-300, -36), Vector2(-306, -112), Vector2(-282, -196), Vector2(-190, -228), Vector2(-80, -232), Vector2(20, -220), Vector2(76, -182), Vector2(90, -122), Vector2(76, -66), Vector2(20, -61), Vector2(-60, -48), Vector2(-120, -41), Vector2(-260, -32)])
static var SOUTH_QUARTER: PackedVector2Array = PackedVector2Array([Vector2(-276, 22), Vector2(-272, 62), Vector2(-250, 100), Vector2(-170, 126), Vector2(-60, 130), Vector2(10, 134), Vector2(62, 126), Vector2(78, 98), Vector2(66, 66), Vector2(20, 61), Vector2(-60, 44), Vector2(-120, 25)])

## Places where people work, eat or sleep, so that sounds, people and quests
## can find them.
enum Site { TAVERN, HOSTEL, HOSPITAL, WAREHOUSE, MILL, SAW_MILL, BAKEHOUSE, BUTCHERS, FISH_TANKS, WINE_PRESS, CIDER_PRESS, TANNERS, DYERS, SMITHY, COOPER,
	WAGON_MAKER, ROPE_WALK, BOAT_BUILDER, MASON, BRICK_KILN, LIME_KILN, BLEACHING, TIMBER_YARD, HERB_GARDEN, POND, HARBOUR }
## Name, kind, x and z, direction of its front in degrees (0 = south, 90 =
## east). The names are invented. Taverns, the cooper and the hospital use the
## nearest house of the town; trade_sites.gd draws what belongs to a place.
const SITES: Array[Array] = [
	["Tavern on the market", Site.TAVERN, Vector2(-112, -78), 0.0], ["Tavern at the chapel bridge", Site.TAVERN, Vector2(40, 92), 0.0], ["Tavern at the lower bridge", Site.TAVERN, Vector2(-180, 44), 0.0],
	["Hostel at the south gate", Site.HOSTEL, Vector2(-184, 141), 80.0], ["Hospital by the friars", Site.HOSPITAL, Vector2(-84, 90), 0.0], ["Warehouse at the landing", Site.WAREHOUSE, Vector2(55.5, 71.5), 178.0],
	["Harbour", Site.HARBOUR, Vector2(64, 62), 180.0], ["Upper mill", Site.MILL, Vector2(-263, -24), 0.0], ["Middle mill", Site.MILL, Vector2(-272, -8), 0.0], ["Saw mill", Site.SAW_MILL, Vector2(-279, 8), 0.0],
	["Bakehouse", Site.BAKEHOUSE, Vector2(-117, -117.5), 180.0], ["Butchers' hall", Site.BUTCHERS, Vector2(-158, 29.8), 180.0], ["Fish tanks", Site.FISH_TANKS, Vector2(28, -60), 0.0],
	["Wine press", Site.WINE_PRESS, Vector2(-344, -145), 100.0], ["Cider press", Site.CIDER_PRESS, Vector2(-172, 183), -60.0],
	["Tanners' yard", Site.TANNERS, Vector2(-190, 28), 180.0], ["Dyers' yard", Site.DYERS, Vector2(-226, 27.5), 180.0], ["Smithy at the south gate", Site.SMITHY, Vector2(-161, 146), -80.0],
	["Cooper", Site.COOPER, Vector2(-60, -62), 0.0], ["Wagon maker", Site.WAGON_MAKER, Vector2(-283, -113), 95.0], ["Rope walk", Site.ROPE_WALK, Vector2(-118, 134.0), 90.0],
	["Boat builder", Site.BOAT_BUILDER, Vector2(-37, -56.5), 0.0], ["Masons' lodge", Site.MASON, Vector2(220, -160), 200.0],
	["Brick kiln", Site.BRICK_KILN, Vector2(-330, 16), 20.0], ["Lime kiln", Site.LIME_KILN, Vector2(-325, -178), -90.0], ["Bleaching meadow", Site.BLEACHING, Vector2(-180, -158), 0.0],
	["Timber yard", Site.TIMBER_YARD, Vector2(-146, 105), 0.0], ["Friars' herb garden", Site.HERB_GARDEN, Vector2(-55, 114), 0.0], ["Horse pond", Site.POND, Vector2(-284, -143), 0.0],
]

enum Side { COVERED, OPEN, SHOWN }

static var _houses: Array[Dictionary] = []
## Parts of a place may be built on several cores at once.
static var _lock := Mutex.new()


## Metres to the nearest quarter of the town or the great church.
static func distance_to_town(at: Vector2) -> float:
	var nearest: float = maxf(at.distance_to(HOFKIRCHE) - 34.0, 0.0)
	if at.x < -360.0 or at.x > 140.0 or at.y < -300.0 or at.y > 200.0:
		return minf(nearest, 60.0)
	for quarter: PackedVector2Array in [NORTH_QUARTER, SOUTH_QUARTER]:
		if Geometry2D.is_point_in_polygon(at, quarter):
			return 0.0
		for i: int in quarter.size():
			nearest = minf(nearest, at.distance_to(Geometry2D.get_closest_point_to_segment(at, quarter[i], quarter[(i + 1) % quarter.size()])))
	return nearest


## Bare, trodden ground between the houses, green towards the wall.
static func yard_distance(x: float, z: float) -> float:
	var at := Vector2(x, z)
	if x < -310.0 or x > 100.0 or z < -240.0 or z > 140.0:
		return 100.0
	if not Geometry2D.is_point_in_polygon(at, NORTH_QUARTER) and not Geometry2D.is_point_in_polygon(at, SOUTH_QUARTER):
		return 100.0
	return 0.55 + 4.0 * smoothstep(-150.0, -175.0, z)


## The house of the town that stands nearest to a place.
static func house_near(at: Vector2) -> Dictionary:
	var best: Dictionary = houses()[0]
	for house: Dictionary in houses():
		if at.distance_squared_to(house.at) < at.distance_squared_to(best.at):
			best = house
	return best


## Every house: at, size (width along the street, depth), facing in radians
## (0 = the front looks south), floors, seed, arcade (the ground floor is open
## towards a square), sides (what lies in front of each side, see Side).
static func houses() -> Array[Dictionary]:
	_lock.lock()
	if _houses.is_empty():
		_lay_out()
		_lay_out_waterside()
		_find_sides()
	var found: Array[Dictionary] = _houses
	_lock.unlock()
	return found


static func corners(at: Vector2, size: Vector2, facing: float) -> PackedVector2Array:
	var across := Vector2(cos(facing), -sin(facing)) * size.x * 0.5
	var out := Vector2(sin(facing), cos(facing)) * size.y * 0.5
	return [at - across - out, at + across - out, at + across + out, at - across + out]


## Walks along both sides of every street and puts house beside house.
static func _lay_out() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1386
	for street: Array in STREETS:
		if street[0] < 2.0:
			continue
		var line := PackedVector2Array(street[1])
		for i: int in line.size() - 1:
			var along: Vector2 = (line[i + 1] - line[i]).normalized()
			var long: float = line[i].distance_to(line[i + 1])
			for side: float in [-1.0, 1.0]:
				var out: Vector2 = Vector2(-along.y, along.x) * side
				var walked: float = rng.randf_range(0.0, 2.0)
				while walked < long:
					# Narrow gabled houses, ordinary ones, and now and then a broad one.
					var dice: float = rng.randf()
					var size := Vector2(rng.randf_range(4.7, 5.8) if dice < 0.34 else (rng.randf_range(5.8, 7.9) if dice < 0.80 else rng.randf_range(8.4, 10.6)), rng.randf_range(8.5, 11.8))
					# No street front is quite straight.
					var back: float = rng.randf_range(0.0, 0.55)
					var at: Vector2 = line[i] + along * (walked + size.x * 0.5) + out * (float(street[0]) + 0.6 + back + size.y * 0.5)
					var facing: float = atan2(-out.x, -out.y)
					if _fits(at, size, facing):
						_houses.append({at = at, size = size, facing = facing, floors = (rng.randi_range(3, 4) if street[0] > 2.5 else rng.randi_range(2, 3)) - (1 if size.x > 8.0 and rng.randf() < 0.7 else 0), seed = rng.randi()})
						walked += size.x + (0.05 if rng.randf() < 0.8 else rng.randf_range(1.2, 3.0))
					else:
						walked += 1.5


## The river side of the lower street, where the old houses stand on stone feet
## in the water. They get `water` = true.
static func _lay_out_waterside() -> void:
	var shape: LucerneShape = TerrainShape.shared()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1398
	var street := PackedVector2Array(STREETS[11][1])
	for row: Vector2 in WATERSIDE:
		var x: float = row.x
		while x < row.y - 4.6:
			var wide: float = minf(rng.randf_range(5.0, 7.6), row.y - x)
			var middle := Vector2(x + wide * 0.5, GroundsPlan.line_z(street, x + wide * 0.5))
			var ahead := Vector2(middle.x + 1.0, GroundsPlan.line_z(street, middle.x + 1.0))
			var out: Vector2 = -(ahead - middle).normalized().orthogonal()
			if out.y > 0.0:
				out = -out
			var front: Vector2 = middle + out * (float(STREETS[11][0]) + 0.6 + rng.randf_range(0.0, 0.5))
			var deep: float = clampf(shape.lake_distance(front.x, front.y) + rng.randf_range(1.6, 2.6), 8.5, 13.0)
			var at: Vector2 = front + out * deep * 0.5
			var ground: PackedVector2Array = corners(at, Vector2(wide, deep), atan2(-out.x, -out.y))
			if not _houses.any(func(other: Dictionary) -> bool: return at.distance_to(other.at) < 18.0 and not Geometry2D.intersect_polygons(ground, corners(other.at, other.size, other.facing)).is_empty()):
				_houses.append({at = at, size = Vector2(wide, deep), facing = atan2(-out.x, -out.y), floors = rng.randi_range(2, 4), seed = rng.randi(), water = true})
			x += wide * absf(out.y) + (0.12 if rng.randf() < 0.75 else rng.randf_range(1.4, 2.6))


## What lies in front of the four sides, in the order front, back, left, right.
static func _find_sides() -> void:
	for house: Dictionary in _houses:
		# On a square the best side looks at the square, whatever street it stands on.
		if _on_square(_beside(house, 1, 2.0)) and not _on_square(_beside(house, 0, 2.0)):
			house.facing = wrapf(house.facing + PI, -PI, PI)
		var sides: Array[int] = [Side.OPEN, Side.OPEN, Side.OPEN, Side.OPEN]
		for i: int in 4:
			var near: Vector2 = _beside(house, i, 0.9)
			if _houses.any(func(other: Dictionary) -> bool: return other != house and near.distance_squared_to(other.at) < 81.0 and Geometry2D.is_point_in_polygon(near, corners(other.at, other.size, other.facing))):
				sides[i] = Side.COVERED
			elif i == 0 or _on_square(_beside(house, i, 2.0)) or _on_street(_beside(house, i, 1.6)):
				sides[i] = Side.SHOWN
		house.sides = sides
		house.arcade = _on_square(_beside(house, 0, 2.0)) and house.size.x > 6.4 and house.seed % 5 < 3


## Point outside the middle of a side.
static func _beside(house: Dictionary, side: int, away: float) -> Vector2:
	var out := Vector2(sin(house.facing), cos(house.facing))
	var across := Vector2(out.y, -out.x)
	return house.at + [out * (house.size.y * 0.5 + away), -out * (house.size.y * 0.5 + away), -across * (house.size.x * 0.5 + away), across * (house.size.x * 0.5 + away)][side]


static func _on_square(at: Vector2) -> bool:
	return SQUARES.any(func(square: Vector3) -> bool: return at.distance_to(Vector2(square.x, square.y)) < square.z + 5.0)


static func _on_street(at: Vector2) -> bool:
	for street: Array in STREETS:
		var line: Array = street[1]
		for i: int in line.size() - 1:
			if at.distance_to(Geometry2D.get_closest_point_to_segment(at, line[i], line[i + 1])) < float(street[0]) + 0.8:
				return true
	return false


static func _fits(at: Vector2, size: Vector2, facing: float) -> bool:
	var shape: LucerneShape = TerrainShape.shared()
	var ground: PackedVector2Array = corners(at, size + Vector2(0.0, 0.8), facing)
	for p: Vector2 in ground:
		if shape.lake_distance(p.x, p.y) < 3.2:
			return false
		if not Geometry2D.is_point_in_polygon(p, NORTH_QUARTER) and not Geometry2D.is_point_in_polygon(p, SOUTH_QUARTER):
			return false
	for wall: PackedVector2Array in [NORTH_WALL, SOUTH_WALL]:
		for i: int in wall.size() - 1:
			if at.distance_to(Geometry2D.get_closest_point_to_segment(at, wall[i], wall[i + 1])) < size.length() * 0.5 + 4.0:
				return false
	for square: Vector3 in SQUARES:
		for p: Vector2 in ground:
			if p.distance_to(Vector2(square.x, square.y)) < square.z:
				return false
	for block: Array in [[FRANCISCANS, Vector2(15, 36), 0.0], [PETERSKAPELLE, Vector2(9, 15), 0.0]]:
		if not Geometry2D.intersect_polygons(ground, corners(block[0], block[1], block[2])).is_empty():
			return false
	for street: Array in STREETS:
		var line := PackedVector2Array(street[1])
		for i: int in line.size() - 1:
			if at.distance_to(Geometry2D.get_closest_point_to_segment(at, line[i], line[i + 1])) > 16.0:
				continue
			var side: Vector2 = (line[i + 1] - line[i]).normalized().orthogonal() * (float(street[0]) + 0.1)
			if not Geometry2D.intersect_polygons(ground, [line[i] - side, line[i + 1] - side, line[i + 1] + side, line[i] + side]).is_empty():
				return false
	for house: Dictionary in _houses:
		if at.distance_to(house.at) < 16.0 and not Geometry2D.intersect_polygons(ground, corners(house.at, house.size, house.facing)).is_empty():
			return false
	return true
