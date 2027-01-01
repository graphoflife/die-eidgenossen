class_name Plan1478
extends RefCounted
## Where everything in Lucerne of 1478 stands, in true size. Reads what
## tools/make_lucerne_1478.py and tools/lay_out_lucerne_1478.py worked out.
## x = east, y of Vector2 = south, zero = ZERO in Swiss coordinates.
## Sources and guesses: docs/LUCERNE_1478.md.

const ZERO := Vector2(665975, 211600)
## Since then the Musegg wall and the bridge of the mills are whole, see docs/LUCERNE_1478.md.
const MUSEGG_YEAR: int = 1408
const PLAN: JSON = preload("res://data/lucerne_1478.json")
const HOUSES: JSON = preload("res://data/lucerne_1478_houses.json")
const WORKS: JSON = preload("res://data/lucerne_1478_works.json")
## Metres between two stored distances to the nearest wall.
const CELL: float = 2.0
const FAR: float = 40.0               ## no wall within the reach of the grid
const REACH: float = 14.0
## A barn stands so far from the middle of the brook, metres.
const BARN_DRY: float = 8.0

static var _lines: Dictionary[String, Array] = {}
static var _houses: Array[Dictionary] = []
static var _rings: Array[PackedVector2Array] = []
static var _walls := PackedFloat32Array()
static var _side: int = 0
static var _no_works: bool = false
## Parts of a place may be built on several cores at once.
static var _lock := Mutex.new()


static func points(list: Array) -> PackedVector2Array:
	var found := PackedVector2Array()
	for point: Array in list:
		found.append(Vector2(point[0], point[1]))
	return found


## A line of the plan: right_bank, left_bank, weir, mills, small_town_wall.
static func line(name: String) -> PackedVector2Array:
	return points(PLAN.data[name])


static func bridge(name: String) -> PackedVector2Array:
	return points(PLAN.data.bridges[name])


static func site(name: String) -> Vector2:
	var at: Array = PLAN.data.sites[name]
	return Vector2(at[0], at[1])


## [name, half width, course] of each street; `roads` outside the town.
static func streets(roads: bool = false) -> Array[Array]:
	var key: String = "roads" if roads else "streets"
	_lock.lock()
	if not _lines.has(key):
		var found: Array[Array] = []
		for one: Array in PLAN.data[key]:
			found.append([one[0], float(one[1]), points(one[2])])
		_lines[key] = found
	var known: Array[Array] = _lines[key]
	_lock.unlock()
	return known


static func street(name: String) -> PackedVector2Array:
	for one: Array in streets() + streets(true):
		if one[0] == name:
			return one[2]
	return PackedVector2Array()


## x, z and radius.
static func squares() -> Array[Vector3]:
	var found: Array[Vector3] = []
	for one: Array in PLAN.data.squares:
		found.append(Vector3(one[1], one[2], one[3]))
	return found


static func square(name: String) -> Vector2:
	for one: Array in PLAN.data.squares:
		if one[0] == name:
			return Vector2(one[1], one[2])
	return Vector2.INF


## As in LucernePlan.houses().
static func houses() -> Array[Dictionary]:
	_lock.lock()
	if _houses.is_empty():
		for h: Array in HOUSES.data.houses:
			var sides: Array[int] = [int(h[8]), int(h[9]), int(h[10]), int(h[11])]
			_houses.append({at = Vector2(h[0], h[1]), size = Vector2(h[2], h[3]), facing = float(h[4]), floors = int(h[5]), seed = int(h[6]), arcade = int(h[7]) == 1, sides = sides, old = true})
		_houses.append_array(_public_houses())
	var found: Array[Dictionary] = _houses
	_lock.unlock()
	return found


## The trade house of the council, the hospital and the inn at the bridge: of stone, larger than the rest.
static func _public_houses() -> Array[Dictionary]:
	var shown: int = LucernePlan.Side.SHOWN
	var found: Array[Dictionary] = []
	for one: Array in [["rathaus", Vector2(14, 20), 0.35, 4, 1602], ["hospital", Vector2(26, 11.5), 0.0, 3, 1260], ["freienhof", Vector2(16, 11.5), 0.1, 3, 1404]]:
		var sides: Array[int] = [shown, shown, shown, shown]
		found.append({at = site(one[0]), size = one[1], facing = float(one[2]), floors = one[3], seed = one[4], arcade = false, sides = sides, old = true, stone = true})
	return found


## Farms along the roads, as in FieldsPlan.BUILDINGS: a house, and a barn behind it.
static func farms() -> Array[Array]:
	var found: Array[Array] = []
	for farm: Array in HOUSES.data.farms:
		var at := Vector2(farm[0], farm[1])
		var turn: float = rad_to_deg(farm[4])
		found.append([FieldsPlan.Build.HOUSE, at, turn, minf(farm[2], 9.5), minf(farm[3], 8.5)])
		if int(farm[0] * 10.0) % 3 != 0:
			var back := Vector2(sin(farm[4]), cos(farm[4])) * -(float(farm[3]) * 0.5 + 9.5)
			# Behind the house, or beside it where the brook runs behind.
			for spot: Vector2 in [at + back + back.orthogonal() * 0.4, at + back.orthogonal() * 1.1, at - back.orthogonal() * 1.1]:
				if _from_brook(spot) > BARN_DRY:
					found.append([FieldsPlan.Build.BARN, spot, turn + 90.0, 7.5, 10.0])
					break
	return found


## Metres from the middle of the brook.
static func _from_brook(at: Vector2) -> float:
	var nearest: float = INF
	var course: PackedVector2Array = points(PLAN.data.brook[1])
	for i: int in course.size() - 1:
		nearest = minf(nearest, at.distance_to(Geometry2D.get_closest_point_to_segment(at, course[i], course[i + 1])))
	return nearest


## The two halves of the town inside their walls and the court around the great church.
static func rings() -> Array[PackedVector2Array]:
	_lock.lock()
	if _rings.is_empty():
		# The old ditch from west to east, then along the lake and back down the river.
		var big: PackedVector2Array = points(PLAN.data.old_ditch[1])
		big.append_array([Vector2(-8, -182), Vector2(95, -178)])
		for point: Vector2 in line("right_bank"):
			if point.x > -352.0 and point.x < 125.0 and point.y > -178.0:
				big.append(point)
		var small := PackedVector2Array()
		for point: Vector2 in line("left_bank"):
			if point.x > -440.0 and point.x < -76.0:
				small.append(point)
		var wall: PackedVector2Array = line("small_town_wall")
		wall.reverse()
		small.append_array(wall)
		_rings = [big, small]
	var found: Array[PackedVector2Array] = _rings
	_lock.unlock()
	return found


## Metres to the town inside its walls, 0 within.
static func town_distance(at: Vector2) -> float:
	var nearest: float = 100000.0
	for ring: PackedVector2Array in rings():
		if Geometry2D.is_point_in_polygon(at, ring):
			return 0.0
		for i: int in ring.size():
			nearest = minf(nearest, at.distance_to(Geometry2D.get_closest_point_to_segment(at, ring[i], ring[(i + 1) % ring.size()])))
	return nearest


## Metres to the nearest wall of a house or church, 0 inside, FAR if none is near.
static func wall_distance(x: float, z: float) -> float:
	# Asked for very often, and filled before the threads start: see lucerne_1478_shape.gd.
	if _walls.is_empty():
		_lock.lock()
		if _walls.is_empty():
			_find_walls()
		_lock.unlock()
	var column: int = clampi(int(x / CELL + _side * 0.5), 0, _side - 1)
	var row: int = clampi(int(z / CELL + _side * 0.5), 0, _side - 1)
	return _walls[row * _side + column]


## Workshops and yards: kind, middle, half size, facing and the point of the road
## where their path begins (INF = none), from tools/find_works_1478.gd.
static func works() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	if not _no_works:
		for one: Array in WORKS.data.works:
			found.append({kind = StringName(one[0]), at = Vector2(one[1], one[2]), facing = float(one[3]), half = Vector2(one[4], one[5]), road = Vector2(one[6], one[7]) if one.size() > 6 else Vector2.INF})
	return found


## The tool that looks for their places starts without them.
static func forget_works() -> void:
	_no_works = true


## Large buildings that are not in the list of houses: middle, size, turn in radians.
static func large_buildings() -> Array[Array]:
	return [[site("hofkirche"), Vector2(22, 62), -PI * 0.5], [site("franciscans"), Vector2(20, 50), PI * 0.5], [site("peterskapelle"), Vector2(8, 14), -PI * 0.5]]


static func _find_walls() -> void:
	_side = int(1280.0 / CELL)
	var blocks: Array[Array] = large_buildings()
	for farm: Array in farms():
		blocks.append([farm[1], Vector2(farm[3], farm[4]), deg_to_rad(farm[2])])
	for work: Dictionary in works():
		if (work.half as Vector2) != Vector2.ZERO:
			blocks.append([work.at, (work.half as Vector2) * 2.0, work.facing])
	for house: Dictionary in houses():
		blocks.append([house.at, house.size, house.facing])
	_walls = WallGrid.measure(blocks, _side, CELL, FAR, REACH)
