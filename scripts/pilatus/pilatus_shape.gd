class_name PilatusShape
extends TrueShape
## The Tomlishorn, highest top of the Pilatus, on the big map.

const HALF_WIDTH: float = 1.05
## No crags of ours closer to the path than this; all of them beyond that.
const CRAGS_FROM: float = 4.0
const CRAGS_TO: float = 20.0
## The trodden top is level up to here and rounds off up to there.
const TOP_FLAT: float = 2.5
const TOP_ROUND: float = 30.0
const TOP_FALL: float = 0.30
const TOP_EDGE: float = 7.0

## From the saddle in the west along the ridge, laid out so that it never gets
## steeper than one can walk.
const PATH: PackedVector2Array = [Vector2(-446, 20), Vector2(-432, 16), Vector2(-408, 8), Vector2(-336, 32), Vector2(-272, 64), Vector2(-200, 88), Vector2(-168, 104),
	Vector2(-144, 120), Vector2(-80, 184), Vector2(-64, 160), Vector2(-40, 144), Vector2(-24, 128), Vector2(-8, 104), Vector2(40, 32), Vector2(-24, 64), Vector2(-40, 40), Vector2(-24, 16), Vector2(-2, 7)]
const HUT := Vector2(-396.0, 34.0)
const LOOKOUT := Vector2(0.0, 6.0)
## The top in Swiss coordinates, and its height in the model above y = 0.
const TOP_AT := Vector2(661075, 202850)
const TOP: float = 2124.8 - SEA_LEVEL_OF_ZERO

var _crags := FastNoiseLite.new()


func compute_height(x: float, z: float) -> float:
	var height: float = super(x, z)
	var away: float = sqrt(x * x + z * z)
	if away > TOP_ROUND:
		return height
	# The very top is a small trodden place.
	# It is gentle where the path comes up; in the north the wall drops at once.
	var round_to: float = lerpf(TOP_EDGE, TOP_ROUND, smoothstep(-4.0, 10.0, z))
	return lerpf(TOP - maxf(away - TOP_FLAT, 0.0) * TOP_FALL, height, smoothstep(TOP_FLAT, round_to, away))


func detail_at(x: float, z: float, _height: float) -> float:
	var steep: float = steep_at(x, z)
	# People took the way between the crags, not over them.
	return _detail.get_noise_2d(x, z) * lerpf(0.55, 1.5, steep) \
			+ (absf(_crags.get_noise_2d(x, z)) - 0.35) * 9.0 * steep * smoothstep(CRAGS_FROM, CRAGS_TO, _path_distance(Vector2(x, z)))


func _path_distance(at: Vector2) -> float:
	var nearest: float = INF
	for i: int in PATH.size() - 1:
		nearest = minf(nearest, at.distance_squared_to(Geometry2D.get_closest_point_to_segment(at, PATH[i], PATH[i + 1])))
	return sqrt(nearest)


## Far above the last trees. A few spruces hold out low in the south.
func forest_at(x: float, z: float, height: float) -> float:
	return melted(x, z, height, smoothstep(1390.0, 1320.0, height + _forest.get_noise_2d(x, z) * 60.0)) * smoothstep(12.0, 34.0, building_distance(x, z))


func lone_tree_chance(x: float, z: float) -> float:
	return 0.004 if height_at(x, z) < 1450.0 else 0.0


func outer_forest_at(_x: float, _z: float) -> bool:
	return false


func lime_at(_x: float, _z: float) -> float:
	return 1.0


func places() -> Dictionary:
	return {"Saddle": PATH[1], "Lookout": LOOKOUT}


func _prepare() -> void:
	zero = TOP_AT
	hut = HUT
	lookout = LOOKOUT
	_setup_noise(_crags, 0.045, 3, 5)
	super()


func _shape_land() -> void:
	_level_hut()
	_lay_path(PATH, HALF_WIDTH)
