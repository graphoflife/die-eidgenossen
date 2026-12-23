class_name Ways
extends RefCounted
## The path to the pass and the mountain brook, read from data/ways.json, and
## what they do to the land: a graded path (see WayGrader), a bed for the
## brook, a plot for the shelter. Made by tools/find_ways.gd. On the big map
## RoadWays fills in the same values from data/land/roads.json.

const FILE: String = "res://data/ways.json"
const BROOK_HALF_WIDTH: float = 1.0
## The banks end at the latest here, and they rise this much per metre.
const BROOK_REACH: float = 8.5
const BROOK_BANK: float = 0.95
const BANK_SMOOTHING: int = 2  # how often the banks are smoothed
const BROOK_DEPTH: float = 0.75
const BROOK_WATER: float = 0.24
## Shares of the path near which a bench stands.
const REST_PLACES: Array[float] = [0.20, 0.42, 0.66, 0.90]
const SHELTER_RADIUS: float = 6.5

var trail := PackedVector2Array()
## Height of the path at each trail point.
var trail_heights := PackedFloat32Array()
var brook := PackedVector2Array()
## Height of the water surface at each brook point, always falling.
var brook_levels := PackedFloat32Array()
var crossings := PackedVector2Array()
## Where hamlet lanes cross the brook: [point, direction, height of the lane].
var lane_crossings: Array[Array] = []
var shelter := Vector2.INF
## Bridges of the big map: [point, direction, height, width, length].
var bridges: Array[Array] = []


static func shared() -> Ways:
	var shape: TerrainShape = TerrainShape.shared()
	if shape.trails == null:
		shape.trails = Ways.new()
		shape.trails._load()
	return shape.trails


## Changes the stored height grid. Called once by EntlebuchShape, after the
## lanes of the hamlet are in place.
func shape_land(shape: TerrainShape, grader: WayGrader) -> void:
	_find_lane_crossings(shape.ways)
	_level_shelter(shape)
	var path := GradedWay.new(trail, GradedWay.Kind.FOOT, EntlebuchShape.FOOT_HALF_WIDTH)
	path.line = trail
	grader.grade(path)
	trail_heights = path.heights
	shape.ways.append(path)
	var spur := GradedWay.new(PackedVector2Array([shelter_turn(), shelter]), GradedWay.Kind.FOOT, EntlebuchShape.FOOT_HALF_WIDTH)
	grader.grade(spur)
	shape.ways.append(spur)
	for share: float in REST_PLACES:
		_add_rest(shape, grader, path, share)
	# Where a way and the brook meet, the water keeps below the bridge.
	var ground: PackedFloat32Array = _calm_heights(shape, brook, 2)
	brook_levels.clear()
	var level: float = INF
	for i: int in brook.size():
		level = minf(level - 0.02, ground[i] - BROOK_DEPTH + BROOK_WATER)
		for crossing: Vector2 in crossings:
			if brook[i].distance_to(crossing) < 5.0:
				level = minf(level, trail_height_near(crossing) - 0.85)
		for crossing: Array in lane_crossings:
			if brook[i].distance_to(crossing[0]) < 5.0:
				level = minf(level, crossing[2] - 0.85)
		level = maxf(level, EntlebuchShape.LAKE_LEVEL)
		brook_levels.append(level)
	var bed := PackedFloat32Array()
	for value: float in brook_levels:
		bed.append(value - BROOK_WATER)
	_dig_brook(shape, bed)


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


func _find_lane_crossings(lanes: Array[GradedWay]) -> void:
	lane_crossings.clear()
	for lane: GradedWay in lanes:
		for i: int in lane.line.size() - 1:
			for k: int in brook.size() - 1:
				var hit: Variant = Geometry2D.segment_intersects_segment(lane.line[i], lane.line[i + 1], brook[k], brook[k + 1])
				# A hit exactly on a point of the line counts once.
				if hit != null and not lane_crossings.any(func(known: Array) -> bool: return (known[0] as Vector2).distance_to(hit) < 3.0):
					lane_crossings.append([hit, (lane.line[i + 1] - lane.line[i]).normalized(), lane.heights[i]])


## Writes the brook into the grid of water levels.
func add_water(levels: PackedFloat32Array) -> void:
	for i: int in brook.size() - 1:
		for cell: Vector2i in _cells_near(brook[i], brook[i + 1], 3.6):
			var at: Vector2 = Vector2(cell) * TerrainShape.STEP - Vector2.ONE * TerrainShape.HALF
			var part: float = _share(at, brook[i], brook[i + 1])
			if at.distance_to(brook[i].lerp(brook[i + 1], part)) < 3.6:
				var index: int = cell.y * TerrainShape.RES + cell.x
				levels[index] = maxf(levels[index], lerpf(brook_levels[i], brook_levels[i + 1], part))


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


func _load() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	trail = _to_points(data.trail)
	brook = _to_points(data.brook)
	crossings = _to_points(data.crossings)
	shelter = Vector2(data.shelter[0], data.shelter[1])


func _to_points(list: Array) -> PackedVector2Array:
	var points := PackedVector2Array()
	for pair: Array in list:
		points.append(Vector2(pair[0], pair[1]))
	return points


## Ground heights along a line without its small bumps.
func _calm_heights(shape: TerrainShape, line: PackedVector2Array, window: int) -> PackedFloat32Array:
	var result := PackedFloat32Array()
	for i: int in line.size():
		var sum: float = 0.0
		var count: int = 0
		for k: int in range(maxi(i - window, 0), mini(i + window + 1, line.size())):
			sum += shape.height_at(line[k].x, line[k].y)
			count += 1
		result.append(sum / count)
	return result


func _share(at: Vector2, a: Vector2, b: Vector2) -> float:
	return clampf((at - a).dot(b - a) / maxf((b - a).length_squared(), 0.0001), 0.0, 1.0)


func _cells_near(a: Vector2, b: Vector2, reach: float) -> Array[Vector2i]:
	var low := Vector2i(((a.min(b) - Vector2.ONE * reach + Vector2.ONE * TerrainShape.HALF) / TerrainShape.STEP).floor())
	var high := Vector2i(((a.max(b) + Vector2.ONE * reach + Vector2.ONE * TerrainShape.HALF) / TerrainShape.STEP).ceil())
	var cells: Array[Vector2i] = []
	for z: int in range(maxi(low.y, 0), mini(high.y, TerrainShape.RES - 1) + 1):
		for x: int in range(maxi(low.x, 0), mini(high.x, TerrainShape.RES - 1) + 1):
			cells.append(Vector2i(x, z))
	return cells


## Cuts the bed into the land; every grid point obeys its nearest piece of the
## brook. Banks lean back as far as their height needs, the downhill one is
## heaped up just enough to hold the water.
func _dig_brook(shape: TerrainShape, bed: PackedFloat32Array) -> void:
	var nearest: Dictionary = {}
	for i: int in brook.size() - 1:
		for cell: Vector2i in _cells_near(brook[i], brook[i + 1], BROOK_REACH):
			var at: Vector2 = Vector2(cell) * TerrainShape.STEP - Vector2.ONE * TerrainShape.HALF
			var part: float = _share(at, brook[i], brook[i + 1])
			var away: float = at.distance_to(brook[i].lerp(brook[i + 1], part))
			if away < BROOK_REACH and (not nearest.has(cell) or away < (nearest[cell] as Vector2).x):
				nearest[cell] = Vector2(away, lerpf(bed[i], bed[i + 1], part))
	for cell: Vector2i in nearest:
		var index: int = cell.y * TerrainShape.RES + cell.x
		var away: float = (nearest[cell] as Vector2).x
		var bottom: float = (nearest[cell] as Vector2).y
		var before: float = shape.heights[index]
		var bank: float = bottom + maxf(away - BROOK_HALF_WIDTH, 0.0) * BROOK_BANK
		var after: float = lerpf(bottom, minf(before, bank), smoothstep(BROOK_HALF_WIDTH * 0.5, BROOK_HALF_WIDTH * 2.2, away))
		var rim: float = smoothstep(1.2, 2.3, away) * (1.0 - smoothstep(3.2, 6.5, away))
		after = lerpf(after, maxf(after, bottom + BROOK_WATER + 0.20), rim)
		shape.heights[index] = lerpf(after, before, smoothstep(BROOK_REACH * 0.65, BROOK_REACH, away))
	_calm_banks(shape, nearest)


## Where the brook crosses a slope, its rim would show the squares of the height map as teeth.
func _calm_banks(shape: TerrainShape, nearest: Dictionary) -> void:
	for turn: int in BANK_SMOOTHING:
		var sharp: PackedFloat32Array = shape.heights.duplicate()
		for cell: Vector2i in nearest:
			var away: float = (nearest[cell] as Vector2).x
			if away < 2.0 or cell.x < 1 or cell.y < 1 or cell.x > TerrainShape.RES - 2 or cell.y > TerrainShape.RES - 2:
				continue
			var i: int = cell.y * TerrainShape.RES + cell.x
			var sides: float = sharp[i - 1] + sharp[i + 1] + sharp[i - TerrainShape.RES] + sharp[i + TerrainShape.RES]
			var corners: float = (sharp[i - TerrainShape.RES - 1] + sharp[i - TerrainShape.RES + 1]
					+ sharp[i + TerrainShape.RES - 1] + sharp[i + TerrainShape.RES + 1])
			var calm: float = sharp[i] * 0.25 + sides * 0.125 + corners * 0.0625
			shape.heights[i] = lerpf(sharp[i], calm, smoothstep(2.0, 3.2, away))


func _level_shelter(shape: TerrainShape) -> void:
	var middle: float = shape.height_at(shelter.x, shelter.y)
	for cell: Vector2i in _cells_near(shelter, shelter, SHELTER_RADIUS + 6.0):
		var at: Vector2 = Vector2(cell) * TerrainShape.STEP - Vector2.ONE * TerrainShape.HALF
		var index: int = cell.y * TerrainShape.RES + cell.x
		shape.heights[index] = lerpf(middle, shape.heights[index], smoothstep(SHELTER_RADIUS, SHELTER_RADIUS + 6.0, at.distance_to(shelter)))
