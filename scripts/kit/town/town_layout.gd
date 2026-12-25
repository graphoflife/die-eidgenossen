class_name TownLayout
extends RefCounted
## Finds a place for every house of a recipe: tries many spots around the wished one
## and keeps the best. Nothing overlaps, no way is blocked, what must be seen from the
## square stays in sight. The same recipe on the same land always gives the same town.

const TRIES: int = 1400
const GAP: float = 2.4                ## metres between two houses
const BESIDE: float = 1.2             ## between a wall and things beside it: room to walk
const GAP_APART: float = 34.0
const FRONT: float = 1.6              ## from a front to the edge of its way
const WHEEL: float = 1.6              ## from the side of a mill to the middle of its water
const STEEPEST: float = 2.6           ## difference of the land below one house, metres
const SIGHT := Vector2(3.5, 7.0)      ## half width of a line of sight: at the square, 60 m on
const SEARCH: float = 16.0            ## how far around a named point
const SEARCH_WIDE: float = 62.0       ## around the square, for houses without one
const CHAPEL := Vector2(6.4, 11.5)    ## with porch and steps

## Height of the land and of the water: func(Vector2) -> float.
var land: Callable
var water: Callable
## Points and lines of the land by name: func(String).
var point: Callable
var line: Callable

var middle: Vector2
var radius: float
## [name, wish, place, facing in degrees, size]
var placed: Array[Array] = []
## [kind, whose, place, facing in degrees, size]
var things: Array[Array] = []
var problems := PackedStringArray()

var _ways: Array[Array] = []          ## [line, half width]
var _seen: Array[Vector2] = []
var _brook: PackedVector2Array


func lay(recipe: Dictionary) -> void:
	middle = point.call(recipe.square.near)
	radius = recipe.square.radius
	for id: String in recipe.ways:
		_ways.append([line.call(id), float(recipe.ways[id])])
	for id: String in recipe.keep_in_sight:
		_seen.append(point.call(id))
	if recipe.has("water"):
		_brook = line.call(recipe.water)
	for house: Dictionary in recipe.houses:
		_place(house, recipe.all)
	for thing: Dictionary in recipe.get("things", []):
		_place_thing(thing)


func _place(house: Dictionary, shared: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = absi(hash(house.name)) % 1000000 + 1
	var words: Dictionary = shared.duplicate()
	words.merge(house, true)
	words.luck = int(house.get("luck", rng.seed))
	var size: Vector2 = CHAPEL
	if house.kind != "chapel":
		var missing: PackedStringArray = KitWish.unknown(words)
		if not missing.is_empty():
			problems.append("%s: the kit does not know %s" % [house.name, ", ".join(missing)])
			return
		size = KitHouse.size_of(KitWish.from(words))
	# A yard around a building belongs to its place.
	size += Vector2.ONE * float(house.get("yard", 0.0)) * 2.0
	var at: String = house.get("at", "")
	var wished: Vector2 = point.call(house.near) if house.has("near") else middle
	var reach: float = SEARCH if house.has("near") else (radius + 16.0 if at == "square" else SEARCH_WIDE)
	var best: float = INF
	var found := Vector2.ZERO
	var turned: float = 0.0
	for i: int in TRIES:
		var spot: Vector2 = wished + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * reach
		var facing: float = _facing(spot, at, rng)
		var cost: float = _cost(spot, facing, size, at, house.has("near"), wished)
		if cost < best:
			best = cost
			found = spot
			turned = facing
	if best == INF:
		problems.append("%s: no room found" % house.name)
		return
	placed.append([house.name, words, found, rad_to_deg(turned), size])


## Things stand beside the house they belong to, or on the square around the well.
func _place_thing(thing: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	var whose: String = thing.get("by", "")
	rng.seed = absi(hash(whose + thing.kind)) + 1
	if not KitYard.KINDS.has(thing.kind):
		problems.append("the kit does not know the thing \"%s\"" % thing.kind)
		return
	var size: Vector2 = Vector2(thing.size[0], thing.size[1]) if thing.has("size") else KitYard.KINDS[thing.kind]
	var home: Array = []
	for house: Array in placed:
		if house[0] == whose:
			home = house
	if whose != "" and home.is_empty():
		problems.append("%s: there is no house \"%s\"" % [thing.kind, whose])
		return
	var best: float = INF
	var found := Vector2.ZERO
	var turned: float = 0.0
	for i: int in TRIES:
		var spot: Vector2
		var facing: float
		if home.is_empty():
			var way: float = rng.randf() * TAU
			spot = middle + Vector2.from_angle(way) * rng.randf_range(3.6, radius - 1.5)
			facing = atan2(middle.x - spot.x, middle.y - spot.y)
		else:
			facing = deg_to_rad(home[3]) + PI * 0.5 * (rng.randi() % 4)
			var across: bool = absf(cos(facing - deg_to_rad(home[3]))) < 0.5
			var wall: float = (home[4].x if across else home[4].y) * 0.5
			var wide: float = (home[4].y if across else home[4].x) * 0.5
			var ahead := Vector2(sin(facing), cos(facing))
			spot = home[2] + ahead * (wall + BESIDE + size.y * 0.5) + Vector2(ahead.y, -ahead.x) * rng.randf_range(-wide, wide)
		var cost: float = _thing_cost(spot, facing, size, home, thing)
		if cost < best:
			best = cost
			found = spot
			turned = facing
	if best == INF:
		problems.append("%s %s: no room found" % [thing.kind, whose])
		return
	things.append([thing.kind, whose, found, rad_to_deg(turned), size])


func _thing_cost(spot: Vector2, facing: float, size: Vector2, home: Array, thing: Dictionary) -> float:
	var corners: PackedVector2Array = outline(spot, facing, size)
	if _blocks_way(corners):
		return INF
	for other: Array in placed:
		var walls: PackedVector2Array = outline(other[2], deg_to_rad(other[3]), other[4])
		if _distance(corners, walls) < BESIDE - 0.1:
			return INF
		# The way to every door stays free.
		var ahead := Vector2(sin(deg_to_rad(other[3])), cos(deg_to_rad(other[3])))
		var before := PackedVector2Array([other[2] + ahead * other[4].y * 0.5, other[2] + ahead * (other[4].y * 0.5 + 5.0)])
		if _line_distance(before, corners) < 1.3:
			return INF
	for other: Array in things:
		if _distance(corners, outline(other[2], deg_to_rad(other[3]), other[4])) < 1.0:
			return INF
	var low: float = INF
	var high: float = -INF
	for corner: Vector2 in corners:
		var level: float = land.call(corner)
		low = minf(low, level)
		high = maxf(high, level)
		if level < (water.call(corner) as float) + 0.3:
			return INF
	var cost: float = (high - low) * 3.0
	if home.is_empty():
		if to_outline(corners, middle) < 2.2:
			return INF
		cost += absf(spot.distance_to(middle) - float(thing.get("away", 6.0)))
		# Nothing tall in the line of sight to the ways out.
		for goal: Vector2 in _seen:
			var on: Vector2 = Geometry2D.get_closest_point_to_segment(spot, middle, goal)
			cost += maxf(3.0 - on.distance_to(spot), 0.0) * 4.0
	else:
		if to_outline(corners, middle) < radius - 1.0:
			return INF
		# Where people see it from the square, but not before the front door.
		cost += spot.distance_to(middle) * 0.15
	return cost


## Direction the front looks to: x = sin, z = cos.
func _facing(spot: Vector2, at: String, rng: RandomNumberGenerator) -> float:
	var towards: Vector2 = middle - spot
	match at:
		"way", "apart":
			towards = _nearest_way(spot) - spot
		"water":
			var across: Vector2 = (nearest_on(_brook, spot) - spot).orthogonal()
			towards = across if across.dot(middle - spot) > 0.0 else -across
	return atan2(towards.x, towards.y) + rng.randf_range(-0.12, 0.12)


func _cost(spot: Vector2, facing: float, size: Vector2, at: String, named: bool, wished: Vector2) -> float:
	var corners: PackedVector2Array = outline(spot, facing, size)
	var front: Vector2 = spot + Vector2(sin(facing), cos(facing)) * size.y * 0.5
	if to_outline(corners, middle) < radius or _blocks_way(corners) or _blocks_sight(corners):
		return INF
	var gap: float = GAP_APART if at == "apart" else GAP
	for other: Array in placed:
		if _distance(corners, outline(other[2], deg_to_rad(other[3]), other[4])) < gap:
			return INF
	var low: float = INF
	var high: float = -INF
	for corner: Vector2 in corners:
		var level: float = land.call(corner)
		low = minf(low, level)
		high = maxf(high, level)
		if level < (water.call(corner) as float) + (0.3 if at != "water" else -1.2):
			return INF
	if high - low > STEEPEST:
		return INF
	var cost: float = (high - low) * 0.8
	if named:
		cost += spot.distance_to(wished) * 0.35
	match at:
		"square":
			cost += absf(front.distance_to(middle) - radius - 1.2) * 1.2
		"way":
			cost += absf(_way_edge(front) - FRONT) + (0.0 if named else spot.distance_to(middle) * 0.05)
		"water":
			var side: float = nearest_on(_brook, spot).distance_to(spot) - size.x * 0.5
			if side < WHEEL - 0.3:
				return INF
			cost += (side - WHEEL) * 3.0
	return cost


static func outline(spot: Vector2, facing: float, size: Vector2) -> PackedVector2Array:
	var ahead := Vector2(sin(facing), cos(facing)) * size.y * 0.5
	var right := Vector2(cos(facing), -sin(facing)) * size.x * 0.5
	return PackedVector2Array([spot - right - ahead, spot + right - ahead, spot + right + ahead, spot - right + ahead])


func _blocks_way(corners: PackedVector2Array) -> bool:
	for way: Array in _ways:
		if _line_distance(way[0], corners) < float(way[1]) + 0.9:
			return true
	return not _brook.is_empty() and _line_distance(_brook, corners) < 1.3


func _blocks_sight(corners: PackedVector2Array) -> bool:
	for goal: Vector2 in _seen:
		var ray := PackedVector2Array([middle, goal])
		if not Geometry2D.intersect_polyline_with_polygon(ray, corners).is_empty():
			return true
		for corner: Vector2 in corners:
			var on: Vector2 = Geometry2D.get_closest_point_to_segment(corner, middle, goal)
			if on.distance_to(corner) < lerpf(SIGHT.x, SIGHT.y, clampf(on.distance_to(middle) / 60.0, 0.0, 1.0)):
				return true
	return false


## Metres from a point to a house, 0 inside.
static func to_outline(corners: PackedVector2Array, at: Vector2) -> float:
	if Geometry2D.is_point_in_polygon(at, corners):
		return 0.0
	var nearest: float = INF
	for i: int in corners.size():
		nearest = minf(nearest, at.distance_to(Geometry2D.get_closest_point_to_segment(at, corners[i], corners[(i + 1) % corners.size()])))
	return nearest


static func _distance(a: PackedVector2Array, b: PackedVector2Array) -> float:
	if not Geometry2D.intersect_polygons(a, b).is_empty():
		return 0.0
	var nearest: float = INF
	for corner: Vector2 in a:
		nearest = minf(nearest, to_outline(b, corner))
	for corner: Vector2 in b:
		nearest = minf(nearest, to_outline(a, corner))
	return nearest


static func _line_distance(way: PackedVector2Array, corners: PackedVector2Array) -> float:
	if not Geometry2D.intersect_polyline_with_polygon(way, corners).is_empty():
		return 0.0
	var nearest: float = INF
	for i: int in way.size() - 1:
		for k: int in corners.size():
			var pair: PackedVector2Array = Geometry2D.get_closest_points_between_segments(way[i], way[i + 1], corners[k], corners[(k + 1) % corners.size()])
			nearest = minf(nearest, pair[0].distance_to(pair[1]))
	return nearest


static func nearest_on(way: PackedVector2Array, at: Vector2) -> Vector2:
	var best := Vector2.INF
	for i: int in way.size() - 1:
		var on: Vector2 = Geometry2D.get_closest_point_to_segment(at, way[i], way[i + 1])
		if on.distance_squared_to(at) < best.distance_squared_to(at):
			best = on
	return best


func _nearest_way(at: Vector2) -> Vector2:
	var best := Vector2.INF
	for way: Array in _ways:
		var on: Vector2 = nearest_on(way[0], at)
		if on.distance_squared_to(at) < best.distance_squared_to(at):
			best = on
	return best


## Where a path from a door meets the nearest way; the start itself if that is too
## far or something stands between.
func on_to_way(from: Vector2, own: String) -> Vector2:
	const FURTHEST: float = 32.0
	var goal: Vector2 = _nearest_way(from)
	if goal.distance_to(from) > FURTHEST or from.distance_to(middle) < radius:
		return from
	for other: Array in placed + things:
		var place: Array = other.slice(-3)
		# From the gate of its own yard the path may begin close to the wall.
		var room: float = 0.9 if other[0] != own else 0.1
		if _line_distance(PackedVector2Array([from, goal]), outline(place[0], deg_to_rad(place[1]), place[2])) < room:
			return from
	return goal


## Metres from a point to the edge of the nearest way.
func _way_edge(at: Vector2) -> float:
	var nearest: float = INF
	for way: Array in _ways:
		nearest = minf(nearest, nearest_on(way[0], at).distance_to(at) - float(way[1]))
	return nearest
