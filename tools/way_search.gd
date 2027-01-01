class_name WaySearch
extends RefCounted
## For make_ways.gd: how one would walk between two points near each other: along the
## valleys, over the lower saddles, never through a lake. Looks only at heights and water.
## Slow and thorough; the game itself reads the finished net, see WayFinder.

const STEP: float = 200.0
## Room around start and goal for detours, share of their distance and least metres.
const ROOM: float = 0.45
const LEAST_ROOM: float = 4500.0
## Each 100 % of slope costs as much as so many times the flat way.
const SLOPE_COST: float = 26.0
## Above this height one is in snow and rock, metres above the sea.
const HIGH: float = 1500.0


## [points in Swiss coordinates, start and goal included, and what the way costs]; empty = there is none.
static func between(land: SwissLand, from: Vector2, to: Vector2) -> Array:
	var box := Rect2(from, Vector2.ZERO).expand(to).grow(maxf(from.distance_to(to) * ROOM, LEAST_ROOM))
	var step: float = STEP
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
	var cells: Array[Vector2i] = grid.get_id_path(start, goal)
	if cells.is_empty():
		return []
	var cost: float = 0.0
	for i: int in range(1, cells.size()):
		cost += Vector2(cells[i - 1]).distance_to(Vector2(cells[i])) * step * grid.get_point_weight_scale(cells[i])
	var rough := PackedVector2Array([from])
	for i: int in range(1, cells.size() - 1):
		rough.append(box.position + Vector2(cells[i]) * step)
	rough.append(to)
	return [rough, maxf(cost, from.distance_to(to))]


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
