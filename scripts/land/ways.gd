class_name Ways
extends RefCounted
## The way of the story through a place, its bridges and its shelter. Empty
## where no such way leads; on the big map RoadWays fills it in.

const SHELTER_RADIUS: float = 6.5

var trail := PackedVector2Array()
## Height of the path at each trail point.
var trail_heights := PackedFloat32Array()
var crossings := PackedVector2Array()
var shelter := Vector2.INF
## [point, direction, height, width, length]
var bridges: Array[Array] = []


static func shared() -> Ways:
	var shape: TerrainShape = TerrainShape.shared()
	if shape.trails == null:
		shape.trails = Ways.new()
	return shape.trails


## The land is built: do not hold on to it.
func let_go() -> void:
	pass


## The point of the path from which one turns off to the shelter.
func shelter_turn() -> Vector2:
	return trail[nearest_index(trail, shelter)]


func trail_height_near(at: Vector2) -> float:
	return trail_heights[nearest_index(trail, at)]


func nearest_index(line: PackedVector2Array, at: Vector2) -> int:
	var best: int = 0
	for i: int in line.size():
		if line[i].distance_squared_to(at) < line[best].distance_squared_to(at):
			best = i
	return best


func distance_to(line: PackedVector2Array, at: Vector2) -> float:
	var nearest: float = INF
	for i: int in line.size() - 1:
		nearest = minf(nearest, at.distance_to(Geometry2D.get_closest_point_to_segment(at, line[i], line[i + 1])))
	return nearest


## Near this share of the path: where the land falls away steepest beside it
## and no trees stand in the view.
func _add_rest(shape: TerrainShape, grader: WayGrader, path: GradedWay, share: float) -> void:
	const SEARCH: int = 26
	var best: int = 0
	var best_out := Vector2.ZERO
	var best_view: float = -INF
	var middle: int = int(share * path.line.size())
	for i: int in range(maxi(middle - SEARCH, 4), mini(middle + SEARCH, path.line.size() - 4)):
		if absf(path.grade_at(i)) > 0.28 or not _may_rest(path.line[i]):
			continue
		for side: float in [-1.0, 1.0]:
			var out: Vector2 = path.right_at(i) * side
			var view: float = 0.0
			for away: float in [8.0, 16.0, 28.0, 45.0]:
				var at: Vector2 = path.line[i] + out * away
				var ground: float = shape.height_at(at.x, at.y)
				view += clampf((path.heights[i] - ground) / away, -0.5, 0.5) - shape.forest_at(at.x, at.y, ground) * 0.35
			if view > best_view:
				best_view = view
				best = i
				best_out = out
	if best_out != Vector2.ZERO:
		grader.add_rest(path, best, best_out)


func _may_rest(at: Vector2) -> bool:
	for crossing: Vector2 in crossings:
		if at.distance_to(crossing) < 14.0:
			return false
	return at.distance_to(shelter) >= 14.0


func _cells_near(a: Vector2, b: Vector2, reach: float) -> Array[Vector2i]:
	var low := Vector2i(((a.min(b) - Vector2.ONE * reach + Vector2.ONE * TerrainShape.HALF) / TerrainShape.STEP).floor())
	var high := Vector2i(((a.max(b) + Vector2.ONE * reach + Vector2.ONE * TerrainShape.HALF) / TerrainShape.STEP).ceil())
	var cells: Array[Vector2i] = []
	for z: int in range(maxi(low.y, 0), mini(high.y, TerrainShape.RES - 1) + 1):
		for x: int in range(maxi(low.x, 0), mini(high.x, TerrainShape.RES - 1) + 1):
			cells.append(Vector2i(x, z))
	return cells


func _level_shelter(shape: TerrainShape) -> void:
	var middle: float = shape.height_at(shelter.x, shelter.y)
	for cell: Vector2i in _cells_near(shelter, shelter, SHELTER_RADIUS + 6.0):
		var at: Vector2 = Vector2(cell) * TerrainShape.STEP - Vector2.ONE * TerrainShape.HALF
		var index: int = cell.y * TerrainShape.RES + cell.x
		shape.heights[index] = lerpf(middle, shape.heights[index], smoothstep(SHELTER_RADIUS, SHELTER_RADIUS + 6.0, at.distance_to(shelter)))
