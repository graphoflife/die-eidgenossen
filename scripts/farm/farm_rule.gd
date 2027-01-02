class_name FarmRule
extends RefCounted
## Who farms what in a valley of cattle, by rule: divides the land around the farms of a
## hamlet into pieces and says what each one carries, where hedges and fences stand, and
## where people have trodden paths to their fields. Reads the height of the land, its woods and
## waters, and the cover of today's maps (CoverMap): bog, rock and rubble are left alone.
##
## Documented for the Entlebuch: single farms with cattle, little grain, and barley as the old
## grain. Everything else here is a guess of what such land may have looked like, see
## docs/ENTLEBUCH_1478.md. To set for another place: the values below.

## Middle distance of two pieces across the strips, metres; along them so much more: FieldMosaic.stretch.
var piece_wide: float = 46.0
## How far from the middle of its cell a piece may lie, share of the cell.
var disorder: float = 0.30
## Metres from a house: the cattle stand here at night, hay and grain begin, nobody farms any more.
var yard_pasture: float = 44.0
var farmed_until: float = 270.0
## Beyond the hay the herds of all graze together, so many metres more.
var common_pasture: float = 70.0
## Of the better land, 0-1: how much is mown, the rest is grazed.
var mown: float = 0.68
## Each farm ploughs so many pieces; 0 = none.
var ploughed_each: int = 1
## Share of a ploughed piece with cabbage, hemp and flax.
var garden_share: float = 0.28
## Metres per metre.
var plough_steepest: float = 0.23
var mow_steepest: float = 0.50
var graze_steepest: float = 0.75
## A field lies so far from the house at most, metres.
var field_until: float = 170.0
## Land so low above the water belongs to the river, and no plough comes nearer to one, metres.
var above_water: float = 2.8
var river_room: float = 24.0
## Share of the borders between two grass pieces with a hedge, near the houses and far away.
var hedged_near: float = 0.55
var hedged_far: float = 0.16

## The search for paths: metres from point to point.
const PATH_CELL: float = 6.0
## Bare ground of a path to the fields, half its width; between it and the walkers' strip the grass is short.
const PATH_TREAD: float = 0.12
const PATH_HALF: float = 1.1
## A place this near to a way needs no path of its own.
const PATH_LEAST: float = 18.0

var _shape: SettledShape
var _mosaic: FieldMosaic
var _homes: Array[Vector2] = []
var _slopes := PackedVector2Array()
## For each cell of PATH_CELL with a way in it one point of that way.
var _way_in: Dictionary[Vector2i, Vector2] = {}


func _init(shape: SettledShape) -> void:
	_shape = shape
	for id: StringName in shape.hamlet.sites:
		if not (String(id).contains("barn") or id == &"chapel"):
			_homes.append(shape.hamlet.sites[id].at)


## Everything, when the land and its roads are there. Later ways join the earlier ones at their height.
func lay(along: Vector2, grader: WayGrader) -> void:
	_mosaic = FieldMosaic.new()
	_mosaic.along = along.normalized()
	for way: GradedWay in _shape.ways:
		_note_way(way.line)
	_divide()
	_plough()
	_mosaic.settle()
	_part()
	_shape.hamlet.mosaic = _mosaic
	for path: PackedVector2Array in _paths():
		var way := GradedWay.new(path, GradedWay.Kind.FOOT, PATH_HALF)
		way.tread = PATH_TREAD
		grader.grade(way)
		_shape.ways.append(way)
	_sow()


## Points in a net that is fixed to the land, pushed aside by chance.
func _divide() -> void:
	var middle: Vector2 = _mosaic.press(_shape.pattern_zero()) / piece_wide
	var reach: int = ceili(TerrainShape.HALF * 1.5 / piece_wide)
	for row: int in range(floori(middle.y) - reach, ceili(middle.y) + reach + 1):
		for column: int in range(floori(middle.x) - reach, ceili(middle.x) + reach + 1):
			var key := Vector2i(column, row)
			var pushed := Vector2(luck(key, 1) - 0.5, luck(key, 2) - 0.5) * 2.0 * disorder
			var at: Vector2 = _mosaic.unpress((Vector2(key) + Vector2.ONE * 0.5 + pushed) * piece_wide) - _shape.pattern_zero()
			if maxf(absf(at.x), absf(at.y)) > TerrainShape.HALF + piece_wide:
				continue
			var slope: Vector2 = _slope(at)
			# Strips run along the slope: nobody ploughs or mows uphill.
			_mosaic.add(at, _use(key, at, slope), absf(slope.dot(_mosaic.along)) > absf(slope.dot(_mosaic.along.orthogonal())))
			_slopes.append(slope)


func _use(key: Vector2i, at: Vector2, slope: Vector2) -> FieldMosaic.Kind:
	var away: float = _from_home(at)
	# The last pieces reach out here and there.
	var end: float = farmed_until * lerpf(0.82, 1.18, luck(key, 3))
	var steep: float = slope.length()
	if away > end + common_pasture or steep > graze_steepest or not _lies_inside(at) or _closed_spots(at) > 2:
		return FieldMosaic.Kind.WILD
	if away < yard_pasture or away > end or steep > mow_steepest:
		return FieldMosaic.Kind.PASTURE
	return FieldMosaic.Kind.HAY if luck(key, 4) < mown else FieldMosaic.Kind.PASTURE


func _lies_inside(at: Vector2) -> bool:
	return maxf(absf(at.x), absf(at.y)) < TerrainShape.HALF - 40.0 and _shape.outside_share(at.x, at.y) < 0.5


## How many of five spots around this one are wood, water, bog or bare; all five when the middle is.
func _closed_spots(at: Vector2) -> int:
	var closed: int = 0
	for off: Vector2 in [Vector2.ZERO, _mosaic.along * 20.0, _mosaic.along * -20.0, _mosaic.along.orthogonal() * 13.0, _mosaic.along.orthogonal() * -13.0]:
		var there: Vector2 = at + off
		var height: float = _shape.height_at(there.x, there.y)
		if height - _shape.water_level_at(there.x, there.y) < above_water or _shape.forest_at(there.x, there.y, height) > 0.4 \
				or _shape.mapped_bog(there.x, there.y) > 0.5 or _shape.mapped_bare(there.x, there.y) > 0.3:
			if off == Vector2.ZERO:
				return 5
			closed += 1
	return closed


## Each farm takes the best piece near it: level, sunny, not under fruit trees.
func _plough() -> void:
	for round_of: int in ploughed_each:
		for home: Vector2 in _homes:
			var best: int = -1
			var least: float = INF
			for i: int in _mosaic.count():
				var away: float = _mosaic.spots[i].distance_to(home)
				if _mosaic.kinds[i] in [FieldMosaic.Kind.WILD, FieldMosaic.Kind.GRAIN] or away > field_until or _slopes[i].length() > plough_steepest or not _is_dry(_mosaic.spots[i]) or _closed_spots(_mosaic.spots[i]) > 0 or _from_home(_mosaic.spots[i]) < yard_pasture:
					continue
				# The slope points uphill, y to the south: land that rises to the north looks into the sun.
				var price: float = away + _slopes[i].length() * 260.0 + _slopes[i].y * 120.0
				for tree: Array in _shape.hamlet.trees:
					price += 40.0 * smoothstep(30.0, 15.0, (tree[1] as Vector2).distance_to(_mosaic.spots[i]))
				if _has_way(_mosaic.spots[i], 2):
					price += 80.0
				# Two fields side by side would look like a land of grain.
				for k: int in _mosaic.count():
					if _mosaic.kinds[k] == FieldMosaic.Kind.GRAIN:
						price += 70.0 * smoothstep(95.0, 60.0, _mosaic.spots[k].distance_to(_mosaic.spots[i]))
				if price < least:
					least = price
					best = i
			if best >= 0:
				_cut_field(best, home)


## Little grain: only half of a piece goes under the plough, the half near the house. The rest stays hay.
func _cut_field(piece: int, home: Vector2) -> void:
	var spot: Vector2 = _mosaic.spots[piece]
	var across: Vector2 = _mosaic.strips_along(piece).orthogonal()
	across *= signf((home - spot).dot(across)) * piece_wide * (_mosaic.stretch if _mosaic.turned[piece] == 1 else 1.0) * 0.25
	_mosaic.kinds[piece] = FieldMosaic.Kind.GRAIN
	_mosaic.spots[piece] = spot + across
	_mosaic.add(spot - across, FieldMosaic.Kind.HAY, _mosaic.turned[piece] == 1)
	_slopes.append(_slopes[piece])


func _is_dry(at: Vector2) -> bool:
	return _shape.shores.river_at(at.x, at.y).x > river_room + piece_wide * 0.5 and _shape.shores.lake_distance(at.x, at.y) > river_room + piece_wide * 0.5


## Rails keep the cattle out of the corn; hedges part the grassland.
func _part() -> void:
	for pair: Vector2i in _mosaic.neighbours():
		var a: FieldMosaic.Kind = _mosaic.kinds[pair.x]
		var b: FieldMosaic.Kind = _mosaic.kinds[pair.y]
		if (a == FieldMosaic.Kind.GRAIN) != (b == FieldMosaic.Kind.GRAIN):
			_mosaic.fenced.append(pair)
		elif a < FieldMosaic.Kind.GRAIN and b < FieldMosaic.Kind.GRAIN:
			var middle: Vector2 = (_mosaic.spots[pair.x] + _mosaic.spots[pair.y]) * 0.5
			if luck(Vector2i(middle.round()), 5) < lerpf(hedged_near, hedged_far, smoothstep(60.0, 220.0, _from_home(middle))):
				_mosaic.hedged.append(pair)


## From each ploughed piece and each barn in the meadows to the next way, along the borders where it can.
func _paths() -> Array[PackedVector2Array]:
	var goals := PackedVector2Array()
	for i: int in _mosaic.count():
		if _mosaic.kinds[i] == FieldMosaic.Kind.GRAIN:
			goals.append(_mosaic.spots[i])
	for id: StringName in _shape.hamlet.sites:
		if String(id).contains("barn"):
			goals.append(_shape.hamlet.sites[id].at)
	var net := _path_net()
	var found: Array[PackedVector2Array] = []
	for goal: Vector2 in goals:
		var near: Vector2 = _next_way(goal)
		if near.distance_to(goal) < PATH_LEAST:
			continue
		var cells: Array[Vector2i] = net.get_id_path(_cell(goal), _cell(near))
		if cells.size() < 3:
			continue
		var line := PackedVector2Array()
		for i: int in cells.size() - 1:
			var at: Vector2 = _spot(cells[i])
			if line.size() > 1 and _has_way(at, 0):
				near = _way_in[cells[i]]
				break
			# It ends at the edge of the field and in front of the barn, and keeps clear of walls.
			var here: Vector3 = _mosaic.nearest_two(at)
			if line.is_empty() and ((_mosaic.kinds[int(here.x)] == FieldMosaic.Kind.GRAIN and here.z > 2.0) or _shape.building_distance(at.x, at.y) < 3.0):
				continue
			line.append(at)
		line.append(near)
		if line.size() > 2:
			found.append(_calm(line))
			_note_way(found[-1])
	return found


## Nobody walks in steps of a chessboard: each point goes to the middle of its neighbours, a few times.
func _calm(line: PackedVector2Array) -> PackedVector2Array:
	for turn: int in 4:
		var before: PackedVector2Array = line.duplicate()
		for i: int in range(1, line.size() - 1):
			line[i] = (before[i - 1] + before[i] * 2.0 + before[i + 1]) * 0.25
	return line


func _note_way(line: PackedVector2Array) -> void:
	for at: Vector2 in line:
		_way_in[_cell(at)] = at


## Does a way run through this cell, or so many cells beside it?
func _has_way(at: Vector2, beside: int) -> bool:
	var cell: Vector2i = _cell(at)
	for row: int in range(-beside, beside + 1):
		for column: int in range(-beside, beside + 1):
			if _way_in.has(cell + Vector2i(column, row)):
				return true
	return false


func _next_way(from: Vector2) -> Vector2:
	var best := Vector2.INF
	for at: Vector2 in _way_in.values():
		if at.distance_squared_to(from) < best.distance_squared_to(from):
			best = at
	return best


func _path_net() -> AStarGrid2D:
	var side: int = int(TerrainShape.SIZE / PATH_CELL)
	var prices: Array[PackedFloat32Array] = []
	prices.resize(side)
	Ahead.compute(func(row: int) -> void:
		var line := PackedFloat32Array()
		line.resize(side)
		for column: int in side:
			line[column] = _price(_spot(Vector2i(column, row)))
		prices[row] = line, side)
	var net := AStarGrid2D.new()
	net.region = Rect2i(0, 0, side, side)
	net.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	net.update()
	for row: int in side:
		for column: int in side:
			if prices[row][column] < 0.0:
				net.set_point_solid(Vector2i(column, row))
			else:
				net.set_point_weight_scale(Vector2i(column, row), prices[row][column])
	return net


## How unwilling somebody walks here, 1 = gladly, below 0 = never.
func _price(at: Vector2) -> float:
	if _from_home(at) > farmed_until + 60.0 or _shape.height_at(at.x, at.y) - _shape.water_level_at(at.x, at.y) < 0.6:
		return -1.0
	var here: Vector3 = _mosaic.nearest_two(at)
	var inside: float = smoothstep(1.5, 6.0, here.z)
	var price: float = 1.0 + _slope(at, 4.0).length() * 5.0 + smoothstep(5.0, 1.5, _shape.building_distance(at.x, at.y)) * 12.0
	return price + inside * {FieldMosaic.Kind.PASTURE: 0.8, FieldMosaic.Kind.HAY: 2.6, FieldMosaic.Kind.GRAIN: 7.0, FieldMosaic.Kind.WILD: 3.0}[_mosaic.kinds[int(here.x)]]


func _cell(at: Vector2) -> Vector2i:
	return Vector2i(((at + Vector2.ONE * TerrainShape.HALF) / PATH_CELL).floor().clampf(0.0, int(TerrainShape.SIZE / PATH_CELL) - 1.0))


func _spot(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2.ONE * 0.5) * PATH_CELL - Vector2.ONE * TerrainShape.HALF


## Strips of barley and oats, and beside them what the household needs for soup and cloth.
func _sow() -> void:
	const LONG: float = 110.0
	const WIDE: float = 40.0
	var blocks: Array[Array] = []
	for i: int in _mosaic.count():
		if _mosaic.kinds[i] != FieldMosaic.Kind.GRAIN:
			continue
		var along: Vector2 = _mosaic.strips_along(i)
		# The garden strips lie on the side of the house.
		var side: float = signf((_nearest_home(_mosaic.spots[i]) - _mosaic.spots[i]).dot(along.orthogonal()))
		var across: Vector2 = along.orthogonal() * side
		var turn: float = rad_to_deg(along.angle())
		# A ploughed piece is 23 or 33 metres wide; what hangs over its border is cut off.
		blocks.append([_mosaic.spots[i] - across * WIDE * garden_share * 0.5, turn, LONG, WIDE * (1.0 - garden_share), FieldsPlan.Third.SUMMER, 1.5])
		blocks.append([_mosaic.spots[i] + across * WIDE * (1.0 - garden_share) * 0.5, turn, LONG, WIDE * garden_share, FieldsPlan.Third.PLOTS, 1.5])
	var fields := FieldMap.new(_shape, blocks, [] as Array[Array], [] as Array[Array], _room)
	fields.wet = -INF
	fields.town_room = 1.0
	fields.lay_out()
	_shape.fields = fields


## Metres a strip may still grow at a spot: 0 outside of ploughed land, beside houses and under trees.
func _room(at: Vector2) -> float:
	const TURNING: float = 1.6
	var here: Vector3 = _mosaic.nearest_two(at)
	if here.x < 0.0 or _mosaic.kinds[int(here.x)] != FieldMosaic.Kind.GRAIN:
		return 0.0
	var room: float = minf(minf(here.z, FieldMosaic.REACH - here.y) - TURNING, _shape.building_distance(at.x, at.y) - 4.0)
	room = minf(room, _shape.shores.river_at(at.x, at.y).x - river_room)
	for tree: Array in _shape.hamlet.trees:
		room = minf(room, (tree[1] as Vector2).distance_to(at) - 4.0)
	for fence: PackedVector2Array in _shape.hamlet.fences:
		for k: int in fence.size() - 1:
			room = minf(room, Geometry2D.get_closest_point_to_segment(at, fence[k], fence[k + 1]).distance_to(at) - 1.0)
	return room


func _from_home(at: Vector2) -> float:
	return _nearest_home(at).distance_to(at)


func _nearest_home(at: Vector2) -> Vector2:
	var best := Vector2.INF
	for home: Vector2 in _homes:
		if home.distance_squared_to(at) < best.distance_squared_to(at):
			best = home
	return best


## Metres per metre, uphill, x = east, y = south.
func _slope(at: Vector2, reach: float = 15.0) -> Vector2:
	return Vector2(_shape.height_at(at.x + reach, at.y) - _shape.height_at(at.x - reach, at.y), _shape.height_at(at.x, at.y + reach) - _shape.height_at(at.x, at.y - reach)) / (reach * 2.0)


## Always the same number 0-1 for the same cell.
static func luck(cell: Vector2i, salt: int) -> float:
	var h: int = (cell.x * 374761393 + cell.y * 668265263 + salt * 1274126177) & 0xffffffff
	h = ((h ^ (h >> 13)) * 1103515245) & 0xffffffff
	h = ((h ^ (h >> 15)) * 2654435761) & 0xffffffff
	return ((h ^ (h >> 16)) & 0xffffff) / 16777216.0
