class_name StepsYardShape
extends LabShape
## Level land for tools/steps_yard.gd: the ground changes every few metres to the
## north. Some questions (is this a town?) hold for the whole place; the yard
## answers them for the strip the player stands on.

## Metres of each ground, the first begins at z = 0 and runs north.
const LONG: float = 7.0

## Beside the strips: a slope that rises to the north, grass on the left and stone on
## the right, and a pool so deep that one swims.
const SLOPE := Rect2(20.0, -40.0, 16.0, 40.0)
const SLOPE_DEG: float = 33.0
const POOL := Rect2(-60.0, -40.0, 30.0, 80.0)
const POOL_DEEP: float = 3.0

## Grounds one after the other.
static var strips: Array[StringName] = []
static var now: StringName = &"grass"


static func at(z: float) -> StringName:
	return strips[clampi(floori(-z / LONG), 0, strips.size() - 1)]


static func on_slope(x: float, z: float) -> bool:
	return SLOPE.has_point(Vector2(x, z))


## Bridge and room stand above the land.
func height_at(x: float, z: float) -> float:
	if on_slope(x, z):
		return -z * tan(deg_to_rad(SLOPE_DEG))
	return -1.0 if at(z) in [&"bridge", &"wood"] else 0.0


func water_level_at(x: float, z: float) -> float:
	if POOL.has_point(Vector2(x, z)):
		return POOL_DEEP
	if at(z) == &"wade":
		return 0.75
	return 0.12 if at(z) == &"water" else LabGround.DRY


func trodden_distance(_x: float, z: float) -> float:
	return 0.0 if at(z) in [&"dirt", &"gravel", &"mud"] else 6.0


func is_paved(x: float, z: float) -> bool:
	if on_slope(x, z):
		return x > SLOPE.get_center().x
	return at(z) in [&"stone", &"cobbles", &"lab"]


func floor_kind_at(_x: float, z: float) -> StringName:
	return at(z) if at(z) in [&"lab", &"sand"] else &""


func is_town() -> bool:
	return now == &"cobbles"


func growing_height(height: float) -> float:
	return 500.0 if now == &"gravel" else height


func forest_at(_x: float, z: float, _height: float) -> float:
	return 1.0 if at(z) == &"leaves" else 0.0
