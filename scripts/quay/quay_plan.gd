class_name QuayPlan
extends RefCounted
## Where everything on the promenade of Lucerne stands, for all its years. Along
## the water one counts in metres from Schwanenplatz (`along`) and in metres from
## the edge of the quay towards the houses (`inland`). x = east, y of Vector2 =
## south, zero = ZERO in Swiss coordinates. See data/lucerne_quay.json.

const ZERO := Vector2(666480, 211700)
const PLAN: JSON = preload("res://data/lucerne_quay.json")
const SIDE: float = 1280.0
const PIECE: float = 5.0              ## metres between two points of a line
## The strips from the water to the houses, metres inland.
const WALL: float = 0.7
const TREES := Vector2(3.6, 9.6)      ## the two rows stand six metres apart, as documented
const GRAVEL := Vector2(0.7, 12.8)
const ROAD := Vector2(13.0, 23.0)
const PAVEMENT := Vector2(23.0, 28.6)
const FRONTS: float = 29.0
## The stroll ends at this x, behind a garden gate.
const LAST_X: float = 582.0
## The road bridge: its breadth, the pavement on each side, how much its middle lies above its ends. Guesses.
const BRIDGE_WIDE: float = 22.0
const BRIDGE_PAVEMENT: float = 4.0
const BRIDGE_RISE: float = 0.7

static var _promenade := PackedVector2Array()
static var _walked := PackedFloat32Array()
## Raised pavements and islands on the squares: place, half size, height. SquareThings notes them.
static var raised: Array[Array] = []
## Outlines of the paved squares.
static var _squares: Array[PackedVector2Array] = []
## Parts of a place may be built on several cores at once.
static var _lock := Mutex.new()


static func points(list: Array) -> PackedVector2Array:
	var found := PackedVector2Array()
	for point: Array in list:
		found.append(Vector2(point[0], point[1]))
	return found


## The edge of the quay, rounded, a point about every PIECE metres.
static func promenade() -> PackedVector2Array:
	_lock.lock()
	if _promenade.is_empty():
		_walked = PackedFloat32Array([0.0])
		var line: PackedVector2Array = GradedWay.even_steps(GradedWay.round_off(points(PLAN.data.promenade)), PIECE)
		for i: int in range(1, line.size()):
			_walked.append(_walked[-1] + line[i].distance_to(line[i - 1]))
		_promenade = line
	var found: PackedVector2Array = _promenade
	_lock.unlock()
	return found


static func river_bank() -> PackedVector2Array:
	return points(PLAN.data.river_bank)


static func south_bank() -> PackedVector2Array:
	return points(PLAN.data.south_bank)


static func seebruecke() -> PackedVector2Array:
	return points(PLAN.data.seebruecke)


## The chapel bridge is the one of Plan1478, seen from another zero point.
static func chapel_bridge() -> PackedVector2Array:
	return Transform2D(0.0, _shift()) * Plan1478.bridge("kapellbruecke")


static func water_tower() -> Vector2:
	return Plan1478.site("wasserturm") + _shift()


## Deck of the road bridge at this share of its way, 0-1.
static func bridge_level(share: float) -> float:
	return QuayShape.QUAY + 0.08 + BRIDGE_RISE * sin(clampf(share, 0.0, 1.0) * PI)


## Height of the paving people walk on; only for places on quay, squares and bridge.
static func paving(at: Vector2) -> float:
	var bridge: PackedVector2Array = seebruecke()
	var way: Vector2 = bridge[1] - bridge[0]
	var share: float = (at - bridge[0]).dot(way) / way.length_squared()
	var aside: float = absf((at - bridge[0]).cross(way.normalized()))
	if share > 0.0 and share < 1.0 and aside < BRIDGE_WIDE * 0.5:
		return bridge_level(share) + (0.12 if aside > BRIDGE_WIDE * 0.5 - BRIDGE_PAVEMENT else 0.0)
	for slab: Array in raised:
		var local: Vector2 = (slab[0] as Transform2D).affine_inverse() * at
		if absf(local.x) < slab[1].x and absf(local.y) < slab[1].y:
			return slab[2]
	var i: int = _nearest(at)
	var inland: float = (at - promenade()[i]).dot(inward(_walked[i]))
	if inland > PAVEMENT.x and inland < PAVEMENT.y + 0.6:
		return QuayShape.QUAY + 0.15
	return QuayShape.QUAY + 0.05


static func _nearest(at: Vector2) -> int:
	var line: PackedVector2Array = promenade()
	var best: int = 0
	for i: int in line.size():
		if line[i].distance_squared_to(at) < line[best].distance_squared_to(at):
			best = i
	return best


## Middle line of the trams: from the station over the bridge to Luzernerhof, where it turns off.
static func tram_line() -> PackedVector2Array:
	var bridge: PackedVector2Array = seebruecke()
	var line := PackedVector2Array([bridge[1] + Vector2(3, 18), bridge[1], bridge[0].lerp(bridge[1], 0.12), spot(7.0, 20.0)])
	var turn_off: float = (float(PLAN.data.streets[0][0]) + float(PLAN.data.streets[0][1])) * 0.5
	var along: float = 22.0
	while along < turn_off - 14.0:
		line.append(spot(along, 18.0))
		along += 12.0
	line.append_array([spot(turn_off - 5.0, 20.0), spot(turn_off, 27.0), spot(turn_off, 39.0)])
	return GradedWay.even_steps(GradedWay.round_off(line), 2.0, true)


static func on_square(at: Vector2) -> bool:
	# Asked for very often, and filled before the threads start: see quay_shape.gd.
	if _squares.is_empty():
		_lock.lock()
		if _squares.is_empty():
			var found: Array[PackedVector2Array] = []
			for one: Array in PLAN.data.squares:
				found.append(points(one))
			_squares = found
		_lock.unlock()
	return _squares.any(func(outline: PackedVector2Array) -> bool: return Geometry2D.is_point_in_polygon(at, outline))


static func great_church() -> Vector2:
	return Plan1478.site("hofkirche") + _shift()


static func _shift() -> Vector2:
	return Vector2(Plan1478.ZERO.x - ZERO.x, ZERO.y - Plan1478.ZERO.y)


static func spot(along: float, inland: float) -> Vector2:
	var line: PackedVector2Array = promenade()
	var i: int = clampi(_walked.bsearch(along) - 1, 0, line.size() - 2)
	var way: Vector2 = (line[i + 1] - line[i]) / (_walked[i + 1] - _walked[i])
	return line[i] + way * (along - _walked[i]) + inward(along) * inland


## Towards the houses. Turns evenly, so that strips have no kinks.
static func inward(along: float) -> Vector2:
	const SOFT: float = 6.0
	var line: PackedVector2Array = promenade()
	var sum := Vector2.ZERO
	for off: float in [-SOFT, 0.0, SOFT]:
		var i: int = clampi(_walked.bsearch(along + off) - 1, 0, line.size() - 2)
		sum += (line[i + 1] - line[i]).normalized()
	sum = sum.normalized()
	return Vector2(sum.y, -sum.x)


## Local x along the promenade to the east, local z towards the water.
static func turn(along: float) -> float:
	var back: Vector2 = -inward(along)
	return atan2(back.x, back.y)


## Metres along the promenade where it passes this x.
static func along_at(x: float) -> float:
	var line: PackedVector2Array = promenade()
	for i: int in line.size() - 1:
		if line[i + 1].x > x:
			return _walked[i] + (_walked[i + 1] - _walked[i]) * clampf((x - line[i].x) / maxf(line[i + 1].x - line[i].x, 0.01), 0.0, 1.0)
	return _walked[-1]


## Houses of the first row: at, size, facing, floors, style, tint.
static func fronts() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for one: Array in PLAN.data.fronts:
		var middle: float = float(one[0]) + float(one[1]) * 0.5
		found.append({at = spot(middle, FRONTS + float(one[2]) * 0.5), size = Vector2(one[1], one[2]), facing = turn(middle), floors = int(one[3]), style = StringName(one[4]), tint = float(one[5])})
	for one: Array in PLAN.data.blocks:
		found.append({at = Vector2(one[0], one[1]), size = Vector2(one[2], one[3]), facing = deg_to_rad(one[4]), floors = int(one[5]), style = StringName(one[6]), tint = float(one[7])})
	return found


## What belongs to one year only, by the id of its region.
static func of_year(region: StringName) -> Dictionary:
	return PLAN.data.years.get(String(region), {})
