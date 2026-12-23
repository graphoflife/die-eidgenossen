class_name RigiShape
extends TrueShape
## The Rigi Kulm on the big map: pastures in the south, a wall in the north,
## and a view over the whole country.

## The top in Swiss coordinates.
const TOP_AT := Vector2(679500, 212250)
const HALF_WIDTH: float = 1.05
## From the Staffel in the west along the edge of the wall to the top.
const PATH: PackedVector2Array = [Vector2(-500, 190), Vector2(-450, 196), Vector2(-400, 196), Vector2(-350, 180), Vector2(-300, 160), Vector2(-240, 156), Vector2(-180, 150),
	Vector2(-130, 128), Vector2(-90, 104), Vector2(-50, 80), Vector2(-24, 56), Vector2(-16, 34), Vector2(-3, 9)]
const TOP_FLAT: float = 4.0
const TOP_ROUND: float = 22.0


func compute_height(x: float, z: float) -> float:
	var height: float = super(x, z)
	var away: float = sqrt(x * x + z * z)
	if away > TOP_ROUND:
		return height
	return lerpf(land.height_at(zero.x, zero.y) - SEA_LEVEL_OF_ZERO, height, smoothstep(TOP_FLAT, TOP_ROUND, away))


## Cleared for the cattle; spruces hold the steep sides.
func forest_at(x: float, z: float, height: float) -> float:
	return wood_at(x, z, height) * smoothstep(12.0, 34.0, building_distance(x, z)) * smoothstep(60.0, 110.0, Vector2(x, z).length())


func lone_tree_chance(x: float, z: float) -> float:
	return 0.003 if height_at(x, z) < 1270.0 else 0.0


func outer_forest_at(x: float, z: float) -> bool:
	return wood_at(x, z, compute_height(x, z)) > 0.5


## Conglomerate: pebbles of many rocks, held together with lime.
func lime_at(_x: float, _z: float) -> float:
	return 0.5


func places() -> Dictionary:
	return {"Staffel": PATH[1], "Kulm": lookout}


func _prepare() -> void:
	zero = TOP_AT
	hut = Vector2(130.0, 190.0)
	hut_turn_deg = 160.0
	lookout = Vector2(0.0, 3.0)
	super()


func _shape_land() -> void:
	_level_hut()
	_lay_path(PATH, HALF_WIDTH)
