class_name StreamShape
extends TrueShape
## The land as somebody sees it who flies between two places: the measured
## heights everywhere, nothing stored, nothing dug. Only reads, so any core may
## ask. While the place one comes from still stands, its ground counts there.

var inner: TrueShape


static func around(at: Vector2, on: SwissLand) -> StreamShape:
	var shape := StreamShape.new()
	shape.zero = at
	shape.land = on
	shape.shores = ShoreMap.new(on, at)
	return shape


func _is_inner(x: float, z: float) -> bool:
	return inner != null and maxf(absf(x), absf(z)) < inner.half


func compute_height(x: float, z: float) -> float:
	return land.smooth_height_at(zero.x + x, zero.y - z) - SEA_LEVEL_OF_ZERO


func height_at(x: float, z: float) -> float:
	return inner.height_at(x, z) if _is_inner(x, z) else compute_height(x, z)


func water_level_at(x: float, z: float) -> float:
	if _is_inner(x, z):
		return inner.water_level_at(x, z)
	return compute_height(x, z) + (0.5 if land.is_lake(zero.x + x, zero.y - z) else -20.0)


func is_wet(x: float, z: float, margin: float = 0.0) -> bool:
	return inner.is_wet(x, z, margin) if _is_inner(x, z) else land.is_lake(zero.x + x, zero.y - z)


func trodden_distance(x: float, z: float) -> float:
	return inner.trodden_distance(x, z) if _is_inner(x, z) else Trodden.REACH


func forest_at(x: float, z: float, height: float) -> float:
	return inner.forest_at(x, z, height) if _is_inner(x, z) else wood_at(x, z, height)


func outer_forest_at(x: float, z: float) -> bool:
	return is_dry_far(x, z) and wood_at(x, z, compute_height(x, z)) > 0.5


func building_distance(x: float, z: float) -> float:
	return inner.building_distance(x, z) if _is_inner(x, z) else 1000.0
