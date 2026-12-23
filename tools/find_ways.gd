extends SceneTree
## Finds the path to the pass, a mountain brook and the shelter's site on the
## natural land, and saves them to data/ways.json. Run it again only after the
## land in terrain_shape.gd has changed:
## godot --headless --path . --script res://tools/find_ways.gd

const OUTPUT: String = "res://data/ways.json"
const LAND: float = 1000.0
## Coarse steps give the path long legs between its bends; water winds more.
const TRAIL_CELL: float = 8.0
const BROOK_CELL: float = 4.0
## In front of the chapel, where the last lane of HamletPlan ends.
const TRAIL_FROM := Vector2(-201.0, -26.5)
const TRAIL_TO := Vector2(430.0, -40.0)
## Steepest comfortable grade; steeper ground costs more and more.
const EASY_GRADE: float = 0.20
const STEEP_COST: float = 0.02
## Bumps smaller than this do not matter: the path is dug through them.
const BUMP: float = 6.0
const BROOK_FROM := Vector2(120.0, 70.0)
const BROOK_TO := Vector2(-292.0, -128.0)
## Metres between the points of a line.
const STEP: float = 3.0
const HAIRPIN_CALM: int = 5
const SHELTER_HEIGHT: float = 285.0


class Router extends AStar2D:
	var heights := PackedFloat32Array()
	var extra := PackedFloat32Array()
	var for_water: bool = false

	func _compute_cost(a: int, b: int) -> float:
		var length: float = get_point_position(a).distance_to(get_point_position(b))
		var climb: float = heights[b] - heights[a]
		if for_water:
			return length * (1.0 + 25.0 * maxf(climb, 0.0) + 0.012 * heights[b]) + extra[b]
		var steep: float = maxf(absf(climb) / length - EASY_GRADE, 0.0) / STEEP_COST
		return length * (1.0 + steep * steep) + extra[b]

	func _estimate_cost(a: int, b: int) -> float:
		return get_point_position(a).distance_to(get_point_position(b))


var _shape := TerrainShape.shared()
var _router: Router
var _cell: float
var _cells: int


func _initialize() -> void:
	_build_graph(TRAIL_CELL)
	var trail: PackedVector2Array = _smooth(_route(TRAIL_FROM, TRAIL_TO), 3, 1)
	_build_graph(BROOK_CELL)
	_router.for_water = true
	for point: Vector2 in trail:
		for id: int in _near(point, 7.0):
			_router.extra[id] = 15.0
	# No brook through the hamlet.
	for id: int in _router.get_point_ids():
		var at: Vector2 = _router.get_point_position(id)
		if _shape.hamlet.building_distance(at.x, at.y) < 25.0 or _shape.hamlet.lane_distance(at.x, at.y) < 12.0:
			_router.extra[id] = 500.0
	var brook: PackedVector2Array = _smooth(_route(BROOK_FROM, BROOK_TO), 2, 2)
	var crossings: Array[Vector2] = []
	for i: int in trail.size() - 1:
		for k: int in brook.size() - 1:
			var hit: Variant = Geometry2D.segment_intersects_segment(trail[i], trail[i + 1], brook[k], brook[k + 1])
			if hit != null:
				crossings.append(hit)
	var shelter: Vector2 = _find_shelter(trail)
	_report(trail, brook, crossings, shelter)
	var data: Dictionary = {trail = _to_lists(trail), brook = _to_lists(brook), crossings = _to_lists(crossings), shelter = [shelter.x, shelter.y]}
	var file := FileAccess.open(OUTPUT, FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()
	quit()


func _build_graph(cell: float) -> void:
	_router = Router.new()
	_cell = cell
	_cells = int(LAND / cell) + 1
	for iz: int in _cells:
		for ix: int in _cells:
			var at := Vector2(ix * _cell - 500.0, iz * _cell - 500.0)
			_router.add_point(iz * _cells + ix, at)
			var height: float = _shape.compute_height(at.x, at.y)
			_router.extra.append(200.0 if _shape.hamlet.building_distance(at.x, at.y) < 6.0 or _shape.water_level_at(at.x, at.y) > height else 0.0)
			if cell == TRAIL_CELL:
				for side: Vector2 in [Vector2(BUMP, 0), Vector2(-BUMP, 0), Vector2(0, BUMP), Vector2(0, -BUMP)]:
					height += _shape.compute_height(at.x + side.x, at.y + side.y)
				height /= 5.0
			_router.heights.append(height)
	for iz: int in _cells:
		for ix: int in _cells:
			for step: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(2, 1), Vector2i(1, 2), Vector2i(2, -1), Vector2i(1, -2),
					Vector2i(3, 1), Vector2i(1, 3), Vector2i(3, -1), Vector2i(1, -3), Vector2i(3, 2), Vector2i(2, 3), Vector2i(3, -2), Vector2i(2, -3)]:
				var to := Vector2i(ix, iz) + step
				if to.x >= 0 and to.y >= 0 and to.x < _cells and to.y < _cells:
					_router.connect_points(iz * _cells + ix, to.y * _cells + to.x)


func _near(point: Vector2, radius: float) -> Array[int]:
	var result: Array[int] = []
	var middle := Vector2i(((point + Vector2.ONE * 500.0) / _cell).round())
	for z: int in range(maxi(middle.y - 2, 0), mini(middle.y + 3, _cells)):
		for x: int in range(maxi(middle.x - 2, 0), mini(middle.x + 3, _cells)):
			if _router.get_point_position(z * _cells + x).distance_to(point) < radius:
				result.append(z * _cells + x)
	return result


func _route(from: Vector2, to: Vector2) -> PackedVector2Array:
	var points: PackedVector2Array = _router.get_point_path(_router.get_closest_point(from), _router.get_closest_point(to))
	points[0] = from
	points[-1] = to
	return points


## Averages neighbours, then cuts corners (Chaikin), so that bends become round.
func _smooth(points: PackedVector2Array, times: int, calm_passes: int) -> PackedVector2Array:
	for pass_index: int in calm_passes:
		var calm: PackedVector2Array = points.duplicate()
		for i: int in range(1, points.size() - 1):
			calm[i] = (points[i - 1] + points[i] * 2.0 + points[i + 1]) / 4.0
		points = calm
	for pass_index: int in times:
		var next := PackedVector2Array([points[0]])
		for i: int in points.size() - 1:
			next.append(points[i].lerp(points[i + 1], 0.25))
			next.append(points[i].lerp(points[i + 1], 0.75))
		next.append(points[-1])
		points = next
	# Even steps of STEP metres.
	var even := PackedVector2Array([points[0]])
	for point: Vector2 in points:
		while point.distance_to(even[-1]) >= STEP:
			even.append(even[-1].move_toward(point, STEP))
	even[-1] = points[-1]
	# Hairpins need room: nobody turns on the spot with a loaded mule.
	for pass_index: int in calm_passes * HAIRPIN_CALM:
		var calm: PackedVector2Array = even.duplicate()
		for i: int in range(1, even.size() - 1):
			calm[i] = (even[i - 1] + even[i] * 2.0 + even[i + 1]) / 4.0
		even = calm
	return even


## The flattest place a few metres beside the path, high up but below the top.
func _find_shelter(trail: PackedVector2Array) -> Vector2:
	var best := Vector2.ZERO
	var best_cost: float = INF
	for point: Vector2 in trail:
		var high: float = _shape.compute_height(point.x, point.y)
		if absf(high - SHELTER_HEIGHT) > 25.0:
			continue
		for side: Vector2 in [Vector2(10, 0), Vector2(-10, 0), Vector2(0, 10), Vector2(0, -10)]:
			var at: Vector2 = point + side
			var lowest: float = INF
			var highest: float = -INF
			for corner: Vector2 in [Vector2(-4, -4), Vector2(4, -4), Vector2(4, 4), Vector2(-4, 4)]:
				var y: float = _shape.compute_height(at.x + corner.x, at.y + corner.y)
				lowest = minf(lowest, y)
				highest = maxf(highest, y)
			var away: float = INF
			for other: Vector2 in trail:
				away = minf(away, other.distance_to(at))
			# Level ground, and on one level with the path.
			var cost: float = highest - lowest + 1.5 * absf(_shape.compute_height(at.x, at.y) - high)
			if away > 8.5 and cost < best_cost:
				best_cost = cost
				best = at.round()
	return best


func _to_lists(points: Variant) -> Array:
	var result: Array = []
	for point: Vector2 in points:
		result.append([snappedf(point.x, 0.01), snappedf(point.y, 0.01)])
	return result


func _report(trail: PackedVector2Array, brook: PackedVector2Array, crossings: Array[Vector2], shelter: Vector2) -> void:
	var length: float = 0.0
	var steepest: float = 0.0
	for i: int in trail.size() - 1:
		var part: float = trail[i].distance_to(trail[i + 1])
		length += part
		if part > 1.0:
			steepest = maxf(steepest, absf(_shape.compute_height(trail[i].x, trail[i].y) - _shape.compute_height(trail[i + 1].x, trail[i + 1].y)) / part)
	print("path %d m, %d points, steepest %d %%" % [length, trail.size(), steepest * 100.0])
	print("brook %d points, from %d m" % [brook.size(), _shape.compute_height(brook[0].x, brook[0].y)])
	print("crossings %s, shelter %s at %d m" % [crossings, shelter, _shape.compute_height(shelter.x, shelter.y)])
	var picture := Image.create_empty(500, 500, false, Image.FORMAT_RGB8)
	for z: int in 500:
		for x: int in 500:
			var y: float = _shape.height_at(x * 2.0 - 500.0, z * 2.0 - 500.0)
			picture.set_pixel(x, z, Color.from_hsv(0.3, 0.2, 0.25 + 0.5 * y / 450.0 + (0.12 if fmod(y, 25.0) < 2.5 else 0.0)))
	for line: Array in [[brook, Color.CYAN], [trail, Color.ORANGE_RED]]:
		for point: Vector2 in line[0]:
			picture.fill_rect(Rect2i(Vector2i((point + Vector2.ONE * 500.0) / 2.0), Vector2i(3, 3)), line[1])
	picture.fill_rect(Rect2i(Vector2i((shelter + Vector2.ONE * 500.0) / 2.0) - Vector2i(3, 3), Vector2i(8, 8)), Color.WHITE)
	picture.save_png("user://ways.png")
	print(ProjectSettings.globalize_path("user://ways.png"))
