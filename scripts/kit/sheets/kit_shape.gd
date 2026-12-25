class_name KitShape
extends TerrainShape
## Test ground of the building kit, see sheet_plan.gd. Not part of the game.

const WATER: float = SheetPlan.FLAT - 1.3

const SHORT: float = 1.62             ## metres to a lane that make short grass
## Middle and direction of the front.
var _houses: Array[Array] = []


func _prepare() -> void:
	# The houses do not know yet how large they become; their middle is enough here.
	for house: Array in SheetPlan.houses():
		_houses.append([house[1], Vector2.from_angle(PI * 0.5 - deg_to_rad(house[2]))])


func compute_height(x: float, z: float) -> float:
	var away: float = maxf(absf(x), absf(z))
	var height: float = SheetPlan.height(x, z) + _detail.get_noise_2d(x, z) * 0.18
	return height + 260.0 * smoothstep(470.0, 1900.0, away) * (0.6 + 0.4 * _ridges.get_noise_2d(x, z))


func water_level_at(x: float, z: float) -> float:
	return WATER - maxf(Vector2(x, z).distance_to(SheetPlan.middle_of(2)) - 70.0, 0.0)


func forest_at(x: float, z: float, _height: float) -> float:
	return smoothstep(455.0, 500.0, maxf(absf(x), absf(z)))


func building_distance(x: float, z: float) -> float:
	var nearest: float = SheetPlan.bare(x, z)
	var here := Vector2(x, z)
	for house: Array in _houses:
		var at: Vector2 = house[0]
		var away: float = at.distance_to(here)
		if away > 26.0:
			continue
		var path: Vector2 = Geometry2D.get_closest_point_to_segment(here, at, at + (house[1] as Vector2) * 16.0)
		nearest = minf(nearest, minf(maxf(away - 5.6, 0.0), maxf(path.distance_to(here) - 0.7, 0.0)))
		nearest = minf(nearest, maxf(away - 19.0, 0.0) + SHORT)
	return nearest


func lone_tree_chance(x: float, z: float) -> float:
	return 0.0 if maxf(absf(x), absf(z)) < 430.0 else 0.006


func has_orchard(_x: float, _z: float) -> bool:
	return false


func far_reach() -> float:
	return 2000.0


func _make_trodden_image() -> Image:
	return Trodden.new().paint(ways, building_distance, Rect2(-500, -500, 1000, 1000))
