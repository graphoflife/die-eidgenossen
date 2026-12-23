class_name CraftsShape
extends RefCounted
## The land of the crafts in the test world: a hill in the south with a wood
## and a clearing on top, and a slope down to a landing. dev_shape.gd asks here.

const TOP: float = 18.0
## Foot and shoulder of the slope along z, and its middle and half width along x.
const FOOT: float = 96.0
const SHOULDER: float = 156.0
const MIDDLE: float = 10.0
const WIDE := Vector2(34.0, 84.0)
const WOOD := Vector2(10.0, 182.0)
const WOOD_RADIUS: float = 32.0
const CLEARING := Vector2(10.0, 170.0)
const CLEARING_RADII := Vector2(9.5, 8.0)
## The log chute from the edge of the clearing down to the landing.
const CHUTE: Array[Vector2] = [Vector2(4.0, 160.5), Vector2(2.0, 150.0), Vector2(-1.0, 138.0), Vector2(-4.0, 126.0), Vector2(-5.5, 114.0), Vector2(-6.0, 103.0)]
const LANDING := Vector2(-6.5, 94.0)

## Trees to fell around the stake; the wild ones move whenever the land changes.
const TREES: Array[Array] = [
	["spruce", Vector2(21.8, 163.2), 1.05], ["fir", Vector2(22.3, 169.9), 1.0], ["forest_spruce", Vector2(19.4, 175.0), 1.0],
	["spruce", Vector2(14.0, 177.9), 0.95], ["fir", Vector2(8.2, 177.6), 1.05], ["spruce", Vector2(3.2, 174.9), 1.0],
	["forest_spruce", Vector2(0.6, 169.2), 1.05]]
const TREE_ROOM: float = 3.2

## Trampled ground: [middle, half size].
const YARDS: Array[Array] = [[Vector2(10.5, 167), Vector2(5.5, 4.5)], [Vector2(-6.5, 94), Vector2(5, 5)], [Vector2(40, 89), Vector2(4, 7)], [Vector2(-27, 86), Vector2(4, 4)]]


static func height(x: float, z: float) -> float:
	return TOP * smoothstep(FOOT, SHOULDER, z) * smoothstep(WIDE.y, WIDE.x, absf(x - MIDDLE)) * smoothstep(300.0, 230.0, z)


## Here the woods of the crafts count, not the wild ones.
static func is_near(x: float, z: float) -> bool:
	return absf(x - MIDDLE) < 60.0 and z > 80.0 and z < 225.0


static func forest(x: float, z: float) -> float:
	var at := Vector2(x, z)
	if ((at - CLEARING) / CLEARING_RADII).length() < 1.0 or chute_distance(at) < 4.5:
		return 0.0
	for one: Array in TREES:
		if at.distance_to(one[1]) < TREE_ROOM:
			return 0.0
	return smoothstep(WOOD_RADIUS, WOOD_RADIUS - 5.0, at.distance_to(WOOD))


static func chute_distance(at: Vector2) -> float:
	var nearest: float = INF
	for i: int in CHUTE.size() - 1:
		nearest = minf(nearest, at.distance_to(Geometry2D.get_closest_point_to_segment(at, CHUTE[i], CHUTE[i + 1])))
	return nearest


static func yard_distance(x: float, z: float) -> float:
	var nearest: float = 1000.0
	for yard: Array in YARDS:
		var out: Vector2 = (Vector2(x, z) - (yard[0] as Vector2)).abs() - (yard[1] as Vector2)
		nearest = minf(nearest, out.max(Vector2.ZERO).length())
	return nearest
