class_name GoldauAfterShape
extends SettledShape
## The field of debris over Goldau. The measured heights of today carry it;
## mounds, hollows and plains of clay between the measured points are added here.

const MOUND_HEIGHT: float = 9.0
const HEAP_HEIGHT: float = 2.4
## Broad patches where mud came to rest and lies flat, below this noise value.
const CLAY_FROM: float = -0.30
const CLAY_TO: float = 0.02
## Ponds lie so far below the measured ground.
const POND_DEEP: float = 1.6
## Whoever built the road has chosen the low places and cleared the rest.
const ROAD_CALM := Vector2(5.0, 26.0)
const ROAD_SHARE: float = 0.22
const ROAD_CELL: float = 32.0

var _mounds := FastNoiseLite.new()
var _heaps := FastNoiseLite.new()
var _clay := FastNoiseLite.new()
var _road_cells: Dictionary[Vector2i, Array] = {}


func _init() -> void:
	super()
	_setup_noise(_mounds, 0.017, 2, 6)
	_setup_noise(_heaps, 0.060, 3, 7)
	_setup_noise(_clay, 0.0075, 2, 8)


func _prepare() -> void:
	zero = GoldauShape.MIDDLE
	_sort_roads()
	for pond: Vector3 in GoldauAfterPlan.PONDS:
		ponds.append(Vector4(pond.x, land.smooth_height_at(zero.x + pond.x, zero.y - pond.y) - SEA_LEVEL_OF_ZERO - POND_DEEP, pond.y, pond.z))
	super()
	hamlet = GoldauAfterPlan.new()
	hamlet.level_plots(_wild_height)


## 0 = heaps of rock, 1 = flat clay.
func clay_at(x: float, z: float) -> float:
	return 1.0 - smoothstep(CLAY_FROM, CLAY_TO, _clay.get_noise_2d(x, z))


func detail_at(x: float, z: float, height: float) -> float:
	var bare: float = bare_at(x, z)
	if bare <= 0.0:
		return super(x, z, height)
	var heaps: float = _mounds.get_noise_2d(x, z) * MOUND_HEIGHT + _heaps.get_noise_2d(x, z) * HEAP_HEIGHT
	heaps *= smoothstep(18.0, 46.0, Vector2(x, z).distance_to(GoldauAfterPlan.GIANT.at))
	heaps *= lerpf(ROAD_SHARE, 1.0, smoothstep(ROAD_CALM.x, ROAD_CALM.y, _off_road(Vector2(x, z))))
	return super(x, z, height) + bare * heaps * (1.0 - 0.9 * clay_at(x, z))


## Metres to the nearest cart road, at most ROAD_CALM.y.
func _off_road(at: Vector2) -> float:
	var nearest: float = ROAD_CALM.y
	for piece: PackedVector2Array in _road_cells.get(Vector2i((at / ROAD_CELL).floor()), []):
		nearest = minf(nearest, at.distance_to(Geometry2D.get_closest_point_to_segment(at, piece[0], piece[1])))
	return nearest


func _sort_roads() -> void:
	for way: Array in GoldauAfterPlan.WAYS:
		if way[0] != GradedWay.Kind.CART:
			continue
		for i: int in (way[1] as Array).size() - 1:
			var piece := PackedVector2Array([way[1][i], way[1][i + 1]])
			var around: Rect2 = Rect2(piece[0], Vector2.ZERO).expand(piece[1]).grow(ROAD_CALM.y)
			var first := Vector2i((around.position / ROAD_CELL).floor())
			var last := Vector2i((around.end / ROAD_CELL).floor())
			for row: int in range(first.y, last.y + 1):
				for column: int in range(first.x, last.x + 1):
					(_road_cells.get_or_add(Vector2i(column, row), []) as Array).append(piece)


func places() -> Dictionary:
	return {"From Arth": GoldauAfterPlan.WAYS[0][1][1], "Edge": GoldauAfterPlan.BRIDGE[1], "Cross": Vector2(44, 34), "Largest block": GoldauAfterPlan.GIANT.at + Vector2(-34, 20)}
