class_name DownhillShape
extends TrueShape
## The land around one of the great downhill courses, today: measured heights every
## 25 metres, every 2 metres along the course, and the piste combed over them.
## The region names its course in `course`, a file in data/ski/. It may also set
## `tree_line`, metres above the sea where the woods end, `larches`, their share, and
## `lakes_freeze`, metres above the sea from where the lakes are frozen in winter.

const FINE: String = "res://data/land/fine/%s.json"
## So much of the usual bumps is left on the fine ground, which brings its own.
const BUMPS: float = 0.15
## No tree stands nearer to the edge of the groomed snow than this, metres.
const TREES_FROM: float = 14.0
## So near to the groomed snow every point of the land is worked out; further away the
## heights are measured every 25 metres only, and a smooth curve between is as good.
const EXACT_WITHIN: float = 36.0
const SMOOTH_FROM: float = 56.0
const EXACT_BY_WATER: float = 46.0

var course: SkiCourse


func _prepare() -> void:
	var region: Dictionary = Regions.find(place)
	zero = region.middle
	fine = FineLand.new(FINE % region.course)
	ways_are_built = false
	if region.has("tree_line"):
		tree_line = (float(region.tree_line) - SEA_LEVEL_OF_ZERO) * CLIMATE_SHARE
	larches = region.get("larches", 0.0)
	if region.has("lakes_freeze"):
		lakes_freeze_above = (float(region.lakes_freeze) - SEA_LEVEL_OF_ZERO) * CLIMATE_SHARE
	course = SkiCourse.new(region.course, zero)
	lookout = course.middle(0.0)
	super()
	course.groom(measured_at)


func compute_height(x: float, z: float) -> float:
	var height: float = super(x, z)
	return course.groomed(x, z, height) if maxf(absf(x), absf(z)) < HALF - RIM else height


func _coarse_heights() -> PackedFloat32Array:
	return SparseGrid.fill(COARSE_RES, COARSE_STEP, HALF, compute_height, func(x: float, z: float) -> float:
		return 1.0 if _by_water(x, z) else smoothstep(SMOOTH_FROM, EXACT_WITHIN, piste_distance(x, z)))


func _coarse_water() -> PackedFloat32Array:
	return SparseGrid.fill(COARSE_RES, COARSE_STEP, HALF, water_level_at, func(x: float, z: float) -> float:
		return 1.0 if _by_water(x, z) else 0.0)


func _by_water(x: float, z: float) -> bool:
	return shores.river_at(x, z).x < EXACT_BY_WATER or shores.has_lake and shores.lake_distance(x, z) < 70.0


## Asked for every point of the land, so it reads only the coarse heights.
func detail_at(x: float, z: float, _height: float) -> float:
	var at: Vector2 = Vector2(x, z) + pattern_zero()
	var share: float = fine.weight_at(zero.x + x, zero.y - z)
	# Rough rock only outside the fine strip: asking it there would cost too much.
	return _detail.get_noise_2d(at.x, at.y) * (0.45 * BUMPS if share >= 1.0 else lerpf(lerpf(0.45, 1.3, steep_at(x, z)), 0.45 * BUMPS, share))


## Coarse heights where there are no fine ones: four times as quick for the far woods.
func _rise(x: float, z: float) -> float:
	var east: float = zero.x + x
	var north: float = zero.y - z
	if fine.weight_at(east, north) > 0.0:
		return super(x, z)
	return absf(land.height_at(east + 14.0, north) - land.height_at(east - 14.0, north)) + absf(land.height_at(east, north + 14.0) - land.height_at(east, north - 14.0))


## Metres to the groomed snow; large = far away.
func piste_distance(x: float, z: float) -> float:
	var at: Vector2 = course.nearest(x, z)
	return maxf(absf(at.y) - course.half_at(at.x), 0.0) if at != Vector2.INF else 1000.0


func forest_at(x: float, z: float, height: float) -> float:
	# Every tree asks for this; the map of the woods knows it already, every eight metres.
	var wood: float = _wood_on_map(x, z) if forest_image != null and maxf(absf(x), absf(z)) < HALF else wood_at(x, z, height)
	return wood * smoothstep(TREES_FROM, TREES_FROM * 2.5, piste_distance(x, z))


func _wood_on_map(x: float, z: float) -> float:
	var side: int = forest_image.get_width()
	var at: Vector2 = (Vector2(x, z) / SIZE + Vector2(0.5, 0.5)) * side - Vector2(0.5, 0.5)
	at = at.clamp(Vector2.ZERO, Vector2.ONE * (side - 1.001))
	var i := Vector2i(at)
	var share: Vector2 = at - Vector2(i)
	return lerpf(lerpf(forest_image.get_pixel(i.x, i.y).r, forest_image.get_pixel(i.x + 1, i.y).r, share.x),
			lerpf(forest_image.get_pixel(i.x, i.y + 1).r, forest_image.get_pixel(i.x + 1, i.y + 1).r, share.x), share.y)


func lone_tree_chance(x: float, z: float) -> float:
	return 0.002 if sea_height(height_at(x, z)) < 1850.0 and piste_distance(x, z) > TREES_FROM * 2.0 else 0.0


func is_free(x: float, z: float, margin: float) -> bool:
	return piste_distance(x, z) > TREES_FROM and super(x, z, margin)


func outer_forest_at(x: float, z: float) -> bool:
	return wood_at(x, z, compute_height(x, z)) > 0.5


func lime_at(_x: float, _z: float) -> float:
	return 0.8


func places() -> Dictionary:
	var found: Dictionary = {}
	for mark: Dictionary in course.card.get("marks", []):
		found[mark.name] = course.middle(course.marks[StringName(mark.id)])
	return found
