class_name WayFinder
extends RefCounted
## Finds how one would walk from any point of the country to any other: along the
## valleys, over the lower saddles, never through a lake. Looks only at heights
## and water. Runs in any thread; about half a second for the longest ways.

## No more squares than this along the longer side; so big ones for long ways.
const MOST: int = 260
const SMALLEST: float = 200.0
## Room around start and goal for detours, share of their distance and least metres.
const ROOM: float = 0.45
const LEAST_ROOM: float = 6000.0
## Each 100 % of slope costs as much as so many times the flat way.
const SLOPE_COST: float = 26.0
## Above this height one is in snow and rock, metres above the sea.
const HIGH: float = 1500.0


## Points about 150 metres apart, Swiss coordinates, start and goal included.
static func between(land: SwissLand, from: Vector2, to: Vector2) -> PackedVector2Array:
	var box := Rect2(from, Vector2.ZERO).expand(to).grow(maxf(from.distance_to(to) * ROOM, LEAST_ROOM))
	var step: float = maxf(SMALLEST, maxf(box.size.x, box.size.y) / MOST)
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(0, 0, ceili(box.size.x / step) + 1, ceili(box.size.y / step) + 1)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	var across: int = grid.region.size.x
	var heights := PackedFloat32Array()
	heights.resize(across * grid.region.size.y)
	for row: int in grid.region.size.y:
		for column: int in across:
			heights[row * across + column] = land.height_at(box.position.x + column * step, box.position.y + row * step)
	for row: int in grid.region.size.y:
		for column: int in across:
			var cell := Vector2i(column, row)
			var at: Vector2 = box.position + Vector2(cell) * step
			if land.is_lake_roughly(at.x, at.y):
				grid.set_point_solid(cell)
				continue
			var here: float = heights[row * across + column]
			var rise: float = absf(heights[row * across + mini(column + 1, across - 1)] - heights[row * across + maxi(column - 1, 0)]) \
					+ absf(heights[mini(row + 1, grid.region.size.y - 1) * across + column] - heights[maxi(row - 1, 0) * across + column])
			var steep: float = rise / (2.0 * step)
			grid.set_point_weight_scale(cell, 1.0 + SLOPE_COST * steep * steep * 4.0 + steep * 5.0 + maxf(here - HIGH, 0.0) * 0.004 + here * 0.0012)
	var start: Vector2i = _dry(grid, (from - box.position) / step)
	var goal: Vector2i = _dry(grid, (to - box.position) / step)
	var cells: Array[Vector2i] = grid.get_id_path(start, goal, true)
	var rough := PackedVector2Array([from])
	for i: int in range(1, cells.size() - 1):
		rough.append(box.position + Vector2(cells[i]) * step)
	rough.append(to)
	return _softened(rough)


## Stations on the shore count from the nearest dry square.
static func _dry(grid: AStarGrid2D, at: Vector2) -> Vector2i:
	var middle := Vector2i(at.round())
	for ring: int in 12:
		for y: int in range(-ring, ring + 1):
			for x: int in range(-ring, ring + 1):
				var cell: Vector2i = middle + Vector2i(x, y)
				if maxi(absi(x), absi(y)) == ring and grid.is_in_boundsv(cell) and not grid.is_point_solid(cell):
					return cell
	return middle


## Ways have no corners: several times the middle of three neighbours, then even steps.
static func _softened(line: PackedVector2Array) -> PackedVector2Array:
	for turn: int in 3:
		var next: PackedVector2Array = line.duplicate()
		for i: int in range(1, line.size() - 1):
			next[i] = line[i - 1] * 0.25 + line[i] * 0.5 + line[i + 1] * 0.25
		line = next
	var even := PackedVector2Array([line[0]])
	for i: int in range(1, line.size()):
		var parts: int = maxi(roundi(line[i - 1].distance_to(line[i]) / 150.0), 1)
		for k: int in parts:
			even.append(line[i - 1].lerp(line[i], (k + 1.0) / parts))
	return even


static func length_of(line: PackedVector2Array) -> float:
	var sum: float = 0.0
	for i: int in range(1, line.size()):
		sum += line[i - 1].distance_to(line[i])
	return sum


## On foot: 4.2 km an hour on the flat, an hour for each 400 metres of climb.
static func hours_on_foot(land: SwissLand, line: PackedVector2Array) -> float:
	var climb: float = 0.0
	for i: int in range(4, line.size(), 4):
		climb += maxf(land.height_at(line[i].x, line[i].y) - land.height_at(line[i - 4].x, line[i - 4].y), 0.0)
	return length_of(line) / 4200.0 + climb / 400.0
