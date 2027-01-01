class_name RuetliShape
extends SettledShape
## A cleared meadow on the west shore of Lake Uri, about 1291. The heights are
## the measured ones; the outline of the meadow then is a guess. "Ruetli" means
## a small clearing, so there was wood all around it. x = east, z = south.

const MIDDLE := Vector2(687807, 202626)
## Open grass, down to the shore, so that the view is free.
const MEADOW: PackedVector2Array = [Vector2(-22, -36), Vector2(34, -50), Vector2(84, -66), Vector2(170, -60), Vector2(190, 60), Vector2(190, 172), Vector2(122, 186), Vector2(70, 196), Vector2(16, 200), Vector2(-26, 160), Vector2(-36, 60)]
const EDGE: float = 13.0
## Trees that somebody spared: x, z, radius of the group.
const SPARED: Array[Vector3] = [Vector3(127, 172, 10), Vector3(-6, 118, 8), Vector3(122, 104, 5)]


func _prepare() -> void:
	zero = MIDDLE
	ways_are_built = false
	super()
	hamlet = RuetliPlan.new()
	hamlet.level_plots(_wild_height)


## Metres to the edge of the meadow, negative inside.
func meadow_distance(x: float, z: float) -> float:
	var at := Vector2(x, z)
	if maxf(absf(x - 77.0), absf(z - 67.0)) > 190.0:
		return 100.0
	var nearest: float = INF
	for i: int in MEADOW.size():
		nearest = minf(nearest, at.distance_squared_to(Geometry2D.get_closest_point_to_segment(at, MEADOW[i], MEADOW[(i + 1) % MEADOW.size()])))
	return sqrt(nearest) * (-1.0 if Geometry2D.is_point_in_polygon(at, MEADOW) else 1.0)


## Wood wherever nobody has cleared it.
func forest_at(x: float, z: float, height: float) -> float:
	var winding: float = _forest.get_noise_2d(x * 3.0, z * 3.0) * 9.0
	var grown: float = maxf(wood_at(x, z, height), 0.88 * smoothstep(400.0, 340.0, absf(z)))
	grown *= smoothstep(0.0, EDGE, meadow_distance(x, z) + winding)
	for group: Vector3 in SPARED:
		grown = maxf(grown, 0.75 * smoothstep(group.z, group.z * 0.4, Vector2(x - group.x, z - group.y).length()))
	# Bare rock stays bare; the measured points would leave a pattern of dots on it.
	grown *= smoothstep(0.56, 0.72, normal_at(x, z).y)
	return melted(x, z, height, grown) * smoothstep(1.0, 7.0, shores.lake_distance(x, z)) * smoothstep(3.0, 11.0, building_distance(x, z))


func lone_tree_chance(x: float, z: float) -> float:
	return 0.0008 if meadow_distance(x, z) < 0.0 else 0.006


func places() -> Dictionary:
	return {"Out of the forest": Vector2(12, 206), "Log": RuetliPlan.LOOKOUT + Vector2(-2, 0), "Hut": Vector2(-6, 60), "Landing place": RuetliPlan.LANDING}
