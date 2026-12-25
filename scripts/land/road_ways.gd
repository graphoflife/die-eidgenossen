class_name RoadWays
extends Ways
## The roads and paths of the big map that cross one square. They come from
## data/land/roads.json in Swiss coordinates, so a path goes on exactly where
## it left the last square. Lays them, finds their bridges and benches, and
## tells TrailMarks and others which one is the way of the story.

const ROADS: String = "res://data/land/roads.json"
## Metres of the path between two benches.
const REST_GAP: float = 330.0
## A bridge begins and ends so far beside the water.
const BRIDGE_HEAD: float = 1.6
## Deck above the water, metres.
const CLEAR: float = 1.05
## No bench so near the end of the square, where one walks on.
const REST_BORDER: float = 70.0

static var _roads: Array = []
static var _lock := Mutex.new()

var _shape: TrueShape
var _trail_way: GradedWay
## Pieces inside this square: [line, kind, half width, is it the trail].
var _pieces: Array[Array] = []


func _init(shape: TrueShape) -> void:
	_shape = shape
	_lock.lock()
	if _roads.is_empty():
		_roads = (load(ROADS) as JSON).data
	_lock.unlock()
	for road: Dictionary in _roads:
		if WorldTime.holds(road):
			_cut_out(road)
	# The water keeps close to its bed under a bridge.
	for piece: Array in _pieces:
		var line: PackedVector2Array = piece[0]
		for i: int in range(0, line.size(), 2):
			if shape.shores.river_at(line[i].x, line[i].y).x < 0.0:
				shape.shores.narrows.append(line[i])


func let_go() -> void:
	_shape = null


## Call from _shape_land(), before lanes that join these roads.
func lay(grader: WayGrader) -> void:
	for piece: Array in _pieces:
		var kind: GradedWay.Kind = piece[1]
		var way := GradedWay.new(piece[0], kind, piece[2], false)
		grader.grade(way)
		_shape.ways.append(way)
		_find_bridges(way)
		if piece[3] and way.line.size() > trail.size():
			trail = way.line
			trail_heights = way.heights
			_trail_way = way
	if _trail_way != null:
		var length: float = trail.size() * GradedWay.STEP
		var count: int = floori(length / REST_GAP)
		for i: int in count:
			_add_rest(_shape, grader, _trail_way, (i + 0.5) / count)


## The point of all roads that lies nearest, also before they are laid.
func nearest_point(at: Vector2) -> Vector2:
	var best := Vector2.INF
	for piece: Array in _pieces:
		for point: Vector2 in piece[0]:
			if at.distance_squared_to(point) < at.distance_squared_to(best):
				best = point
	return best


func _cut_out(road: Dictionary) -> void:
	var points := PackedVector2Array()
	for point: Array in road.points:
		points.append(_shape.from_swiss(Vector2(point[0], point[1])))
	var most: float = TerrainShape.HALF - 1.0
	var run := PackedVector2Array()
	for at: Vector2 in GradedWay.even_steps(points, GradedWay.STEP):
		if maxf(absf(at.x), absf(at.y)) < most:
			run.append(at)
		elif not run.is_empty():
			_keep(run, road)
			run = PackedVector2Array()
	_keep(run, road)


func _keep(run: PackedVector2Array, road: Dictionary) -> void:
	if run.size() > 10:
		_pieces.append([run, GradedWay.Kind.CART if road.kind == "cart" else GradedWay.Kind.FOOT, road.width, road.get("trail", false)])


func _find_bridges(way: GradedWay) -> void:
	var first: int = -1
	for i: int in way.line.size():
		var river: Vector4 = _shape.shores.river_at(way.line[i].x, way.line[i].y)
		if river.x < BRIDGE_HEAD and river.y > _shape.height_at(way.line[i].x, way.line[i].y) - 3.0:
			first = i if first < 0 else first
		elif first >= 0:
			var from: Vector2 = way.line[first]
			var to: Vector2 = way.line[i]
			var level: float = maxf(maxf(way.heights[first], way.heights[i]), river.y + CLEAR)
			bridges.append([(from + to) * 0.5, (to - from).normalized(), level, 1.7 if way.kind == GradedWay.Kind.FOOT else 2.9, from.distance_to(to) + 0.6])
			crossings.append((from + to) * 0.5)
			first = -1


func _may_rest(at: Vector2) -> bool:
	return super(at) and maxf(absf(at.x), absf(at.y)) < TerrainShape.HALF - REST_BORDER
