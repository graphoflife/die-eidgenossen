class_name FolkRoutes
extends RefCounted
## Finds the ways people of a town walk, around houses, yards and water, along the roads
## where they can. Only the layout tool uses it: the game walks finished lines.

const CELL: float = 0.5
const BEYOND: float = 14.0            ## metres around the outermost house
const FROM_WALL: float = 1.0
const FROM_THING: float = 0.35
const FROM_WELL: float = 1.7
const OFF_ROAD: float = 3.0           ## so many times dearer than a road
const FAR_STEP: float = 2.6           ## the last step from open ground, at most
const STRAIGHT: float = 0.22          ## metres a corner may be cut

var problems := PackedStringArray()

var _grid := AStarGrid2D.new()
## Cells one can really get to from the square; pockets between yards are none.
var _open: Dictionary[Vector2i, bool] = {}


func _init(places: Dictionary, middle: Vector2, land: Callable, water: Callable, roads: Array) -> void:
	var box := Rect2(middle, Vector2.ZERO)
	for building: Dictionary in places.buildings:
		for corner: Array in building.outline:
			box = box.expand(Vector2(corner[0], corner[1]))
	box = box.grow(BEYOND)
	_grid.region = Rect2i(Vector2i((box.position / CELL).floor()), Vector2i((box.size / CELL).ceil()))
	_grid.cell_size = Vector2.ONE * CELL
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	_grid.fill_weight_scale_region(_grid.region, OFF_ROAD)
	for road: Array in roads:
		for at: Vector2 in GradedWay.even_steps(road[0], CELL):
			_around(at, maxf(float(road[1]) - 0.3, 0.6), func(cell: Vector2i) -> void: _grid.set_point_weight_scale(cell, 1.0))
	for x: int in range(_grid.region.position.x, _grid.region.end.x):
		for y: int in range(_grid.region.position.y, _grid.region.end.y):
			var at := Vector2(x, y) * CELL
			if water.call(at) > land.call(at) - 0.05:
				_grid.set_point_solid(Vector2i(x, y))
	for building: Dictionary in places.buildings:
		_block(TownPlaces._points(building.outline), FROM_WALL)
	for thing: Dictionary in places.things:
		if thing.kind != "churchyard":
			_block(TownLayout.outline(Vector2(thing.at[0], thing.at[1]), deg_to_rad(thing.facing), Vector2(thing.size[0], thing.size[1])), FROM_THING)
	_around(middle, FROM_WELL, func(cell: Vector2i) -> void: _grid.set_point_solid(cell))
	var border: Array[Vector2i] = [Vector2i((middle / CELL).round()) + Vector2i(ceili((FROM_WELL + 0.6) / CELL), 0)]
	while not border.is_empty():
		var cell: Vector2i = border.pop_back()
		if _open.has(cell) or not _grid.is_in_boundsv(cell) or _grid.is_point_solid(cell):
			continue
		_open[cell] = true
		for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			border.append(cell + way)


## The line from one place to another. Both ends may lie beside a wall or in a yard:
## the last step goes straight.
func between(from: Vector2, to: Vector2) -> PackedVector2Array:
	var line: PackedVector2Array = _grid.get_point_path(_free(from), _free(to))
	if line.is_empty():
		problems.append("no way from %s to %s" % [from.round(), to.round()])
	var whole := PackedVector2Array([from])
	whole.append_array(line)
	whole.append(to)
	return _straighten(whole)


func _free(at: Vector2) -> Vector2i:
	var here := Vector2i((at / CELL).round())
	var best: Vector2i = here
	var least: float = INF
	for x: int in range(-9, 10):
		for y: int in range(-9, 10):
			var cell: Vector2i = here + Vector2i(x, y)
			var far: float = Vector2(cell).distance_to(at / CELL)
			if far < least and _open.has(cell):
				least = far
				best = cell
	if least * CELL > FAR_STEP:
		problems.append("%s lies %.1f m from open ground" % [at.round(), least * CELL])
	return best


func _around(middle: Vector2, reach: float, what: Callable) -> void:
	var box := Rect2(middle, Vector2.ZERO).grow(reach)
	for x: int in range(floori(box.position.x / CELL), ceili(box.end.x / CELL) + 1):
		for y: int in range(floori(box.position.y / CELL), ceili(box.end.y / CELL) + 1):
			if (Vector2(x, y) * CELL).distance_to(middle) <= reach and _grid.is_in_bounds(x, y):
				what.call(Vector2i(x, y))


func _block(corners: PackedVector2Array, gap: float) -> void:
	var box := Rect2(corners[0], Vector2.ZERO)
	for corner: Vector2 in corners:
		box = box.expand(corner)
	box = box.grow(gap)
	for x: int in range(floori(box.position.x / CELL), ceili(box.end.x / CELL) + 1):
		for y: int in range(floori(box.position.y / CELL), ceili(box.end.y / CELL) + 1):
			if _grid.is_in_bounds(x, y) and TownLayout.to_outline(corners, Vector2(x, y) * CELL) < gap:
				_grid.set_point_solid(Vector2i(x, y))


## Leaves out all corners that lie almost on the line between two others.
static func _straighten(line: PackedVector2Array) -> PackedVector2Array:
	if line.size() < 3:
		return line
	var furthest: int = 0
	var most: float = STRAIGHT
	for i: int in range(1, line.size() - 1):
		var off: float = Geometry2D.get_closest_point_to_segment(line[i], line[0], line[-1]).distance_to(line[i])
		if off > most:
			most = off
			furthest = i
	if furthest == 0:
		return PackedVector2Array([line[0], line[-1]])
	var found: PackedVector2Array = _straighten(line.slice(0, furthest + 1))
	found.append_array(_straighten(line.slice(furthest)).slice(1))
	return found
