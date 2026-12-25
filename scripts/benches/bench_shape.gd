class_name BenchShape
extends SettledShape
## The land around one of the famous benches, today: measured heights, and a
## foreground by the rules of its BenchCard. Good for about 300 metres around
## the bench; beyond that it is open land.

## Trodden half width and level half width of a path that names none.
const TREAD: float = 0.12
const PATH_HALF: float = 1.15
const EDGE: float = 16.0

var card: BenchCard

var _meadow := PackedVector2Array()
var _meadow_box := Rect2()
var _woods_sure: Array[PackedVector2Array] = []
var _edge: float = EDGE
var _loose: Dictionary = {}
var _knoll := Vector2.ZERO
var _lone := Vector2(0.0004, 0.006)


func _prepare() -> void:
	card = BenchCard.new(place)
	zero = card.middle
	lookout = card.bench
	ways_are_built = false
	if card.fields.has("tree_line"):
		tree_line = (float(card.fields.tree_line) - SEA_LEVEL_OF_ZERO) * CLIMATE_SHARE
	if card.fields.has("summer_snow"):
		summer_snow = (float(card.fields.summer_snow) - SEA_LEVEL_OF_ZERO) * CLIMATE_SHARE
	larches = card.fields.get("larches", 0.0)
	turf_holds = card.fields.get("turf_holds", 0.0)
	var eaten: Dictionary = card.fields.get("grazed", {})
	if not eaten.is_empty():
		var from: Vector2 = card.bench + card.out * float(eaten.ahead)
		grazed = Vector4(from.x, from.y, eaten.radius, eaten.share)
	_meadow = card.line(card.each("meadow"))
	if not _meadow.is_empty():
		_meadow_box = Rect2(_meadow[0], Vector2.ZERO)
		for corner: Vector2 in _meadow:
			_meadow_box = _meadow_box.expand(corner)
	for outline: Array in card.each("woods"):
		_woods_sure.append(card.line(outline))
	_edge = card.fields.get("edge", EDGE)
	_loose = card.fields.get("loose", {})
	if card.fields.has("knoll"):
		_knoll = Vector2(card.fields.knoll[0], card.fields.knoll[1])
	if card.fields.has("lone"):
		_lone = Vector2(card.fields.lone[0], card.fields.lone[1])
	for id: String in card.fields.get("water_look", {}):
		var color: Array = card.fields.water_look[id]
		water_look[StringName(id)] = Vector3(color[0], color[1], color[2])
	for pond: Array in card.each("ponds"):
		var at: Vector2 = card.spot(pond[0])
		ponds.append(Vector4(at.x, float(pond[1]) - SEA_LEVEL_OF_ZERO, at.y, pond[2]))
	super()
	hamlet = BenchPlan.new(card)
	hamlet.level_plots(_wild_height)


## Benches stand on small knolls that values 25 metres apart cut off. Lift and
## radius are such that the bench gets its published height.
func compute_height(x: float, z: float) -> float:
	var height: float = super(x, z)
	if _knoll == Vector2.ZERO:
		return height
	return height + _knoll.x * smoothstep(_knoll.y, 0.0, Vector2(x, z).distance_to(card.bench))


# --- Woods and meadows -----------------------------------------------------------

## Metres to the edge of the open land, negative inside.
func meadow_distance(x: float, z: float) -> float:
	var at := Vector2(x, z)
	if _meadow.is_empty() or not _meadow_box.grow(110.0).has_point(at):
		return 100.0
	return _outside(at, _meadow)


static func _outside(at: Vector2, outline: PackedVector2Array) -> float:
	var nearest: float = INF
	for i: int in outline.size():
		nearest = minf(nearest, at.distance_squared_to(Geometry2D.get_closest_point_to_segment(at, outline[i], outline[(i + 1) % outline.size()])))
	return sqrt(nearest) * (-1.0 if Geometry2D.is_point_in_polygon(at, outline) else 1.0)


func woods_at(x: float, z: float, height: float) -> float:
	var grown: float = wood_at(x, z, height)
	if maxf(absf(x), absf(z)) > HALF:
		return grown
	for outline: PackedVector2Array in _woods_sure:
		grown = maxf(grown, 0.85 * smoothstep(0.0, 40.0, -_outside(Vector2(x, z), outline)))
	if _meadow.is_empty() or grown <= 0.0:
		return grown
	var loose: float = _loosely(x, z)
	var ragged: float = _forest.get_noise_2d(x * 3.0, z * 3.0) * lerpf(10.0, 26.0, loose)
	return grown * smoothstep(0.0, lerpf(_edge, _loose.get("edge", _edge), loose), meadow_distance(x, z) + ragged)


## 0 where the wood ends sharply, 1 where single trees stand before it.
func _loosely(x: float, z: float) -> float:
	if _loose.is_empty():
		return 0.0
	return smoothstep(float(_loose.from), float(_loose.to), (Vector2(x, z) - card.bench).dot(BenchCard.towards(_loose.bearing)))


func lone_tree_chance(x: float, z: float) -> float:
	var inside: float = -meadow_distance(x, z)
	if inside < 0.0:
		return _lone.y
	if _loose.is_empty():
		return _lone.x
	var near: float = smoothstep(float(_loose.reach), 0.0, inside) * _loosely(x, z)
	return _lone.x + float(_loose.trees) * near * near * smoothstep(-0.15, 0.35, _forest.get_noise_2d(x * 5.0, z * 5.0))


func planted_trees() -> Array[Array]:
	var trees: Array[Array] = []
	for tree: Array in card.each("trees"):
		trees.append([tree[0], card.spot(tree[1]), float(tree[2])])
	return trees


func lime_at(x: float, z: float) -> float:
	return card.fields.lime if card.fields.has("lime") else super(x, z)


# --- Paths and the level place of the bench -----------------------------------------

func _shape_land() -> void:
	var grader := WayGrader.new(self)
	for path: Dictionary in card.each("paths"):
		var way := GradedWay.new(card.line(path.points), GradedWay.Kind.FOOT, path.get("half", PATH_HALF))
		grader.grade(way)
		way.tread = path.get("tread", TREAD)
		ways.append(way)
		if ways.size() > 1:
			continue
		trails.trail = way.line
		trails.trail_heights = way.heights
		var behind: Vector2 = card.bench - card.out * 2.5
		if path.get("open", false):
			_level_bench(grader, behind, height_at(behind.x, behind.y))
		else:
			var nearest: int = trails.nearest_index(way.line, behind)
			_level_bench(grader, way.line[nearest], way.heights[nearest])
	for lane: Array in hamlet.lanes:
		var way := GradedWay.new(PackedVector2Array(lane[1]), lane[0], FOOT_HALF)
		way.tread = lane[2]
		grader.grade(way)
		ways.append(way)
	for path: Dictionary in card.each("paths"):
		var line: PackedVector2Array = card.line(path.points)
		for end: Vector2 in [line[0], line[-1]]:
			_meet_border(end)


## Where a path leaves the place, the ground goes back to the measured slope,
## or a step would show at the border.
func _meet_border(end: Vector2) -> void:
	const WIDE: int = 45
	const DEEP: int = 22
	const CLOSE: float = 12.0
	var upright: bool = absf(end.y) > absf(end.x)
	var side: float = signf(end.y if upright else end.x)
	if maxf(absf(end.x), absf(end.y)) < HALF - CLOSE:
		return
	for step: int in range(-WIDE, WIDE + 1):
		var along: float = roundf(end.x if upright else end.y) + step
		if absf(along) > HALF:
			continue
		for inward: int in DEEP:
			var out: float = side * (HALF - inward)
			var at := Vector2(along, out) if upright else Vector2(out, along)
			var i: int = int(at.y + HALF) * RES + int(at.x + HALF)
			heights[i] = lerpf(_wild_height(at.x, at.y), heights[i], smoothstep(0.0, DEEP, inward))


## The bench stands almost on the natural slope; only a little earth holds it.
func _level_bench(grader: WayGrader, from: Vector2, high: float) -> void:
	var bay := GradedWay.new(PackedVector2Array([from, card.bench + card.out * 0.7]), GradedWay.Kind.FOOT, 1.3)
	bay.survey(self)
	var level: float = height_at(card.bench.x, card.bench.y) + 0.12
	for i: int in bay.heights.size():
		bay.heights[i] = lerpf(high, level, smoothstep(0.0, 1.7, from.distance_to(bay.line[i])))
	# Grass grows up to the bench; only feet have worn it thin.
	bay.tread = -0.25
	grader._cut(bay)
	ways.append(bay)


func places() -> Dictionary:
	var found: Dictionary = {"Bench": card.bench - card.out * 2.5}
	for spot: String in card.fields.get("places", {}):
		found[spot] = card.spot(card.fields.places[spot])
	return found
