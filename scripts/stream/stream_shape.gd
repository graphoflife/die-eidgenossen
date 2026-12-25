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


## As the finest net of far_land.gdshader with smooth_wide = 1.
func compute_height(x: float, z: float) -> float:
	var east: float = zero.x + x
	var north: float = zero.y - z
	var fine_here: float = land.fine_share(east, north)
	if fine_here >= 1.0:
		return land.smooth_height_at(east, north) - SEA_LEVEL_OF_ZERO
	if fine_here <= 0.0:
		return land.wide_height_at(east, north, true) - SEA_LEVEL_OF_ZERO
	return lerpf(land.wide_height_at(east, north, false), land.height_at(east, north), fine_here) - SEA_LEVEL_OF_ZERO


## Where only the wide picture is known, its lakes count.
func _is_lake(east: float, north: float) -> bool:
	return land.is_lake(east, north) if land.has_fine(east, north) else land.is_lake_roughly(east, north)


func is_dry_far(x: float, z: float) -> bool:
	for off: Vector2 in [Vector2(-12.0, -12.0), Vector2(12.0, -12.0), Vector2(-12.0, 12.0), Vector2(12.0, 12.0)]:
		if _is_lake(zero.x + x + off.x, zero.y - z + off.y):
			return false
	return true


func height_at(x: float, z: float) -> float:
	return inner.height_at(x, z) if _is_inner(x, z) else compute_height(x, z)


func water_level_at(x: float, z: float) -> float:
	if _is_inner(x, z):
		return inner.water_level_at(x, z)
	return compute_height(x, z) + (0.5 if _is_lake(zero.x + x, zero.y - z) else -20.0)


func is_wet(x: float, z: float, margin: float = 0.0) -> bool:
	return inner.is_wet(x, z, margin) if _is_inner(x, z) else _is_lake(zero.x + x, zero.y - z)


func trodden_distance(x: float, z: float) -> float:
	return inner.trodden_distance(x, z) if _is_inner(x, z) else Trodden.REACH


func forest_at(x: float, z: float, height: float) -> float:
	return inner.forest_at(x, z, height) if _is_inner(x, z) else wood_at(x, z, height)


func outer_forest_at(x: float, z: float) -> bool:
	return is_dry_far(x, z) and wood_at(x, z, compute_height(x, z)) > 0.5


func building_distance(x: float, z: float) -> float:
	return inner.building_distance(x, z) if _is_inner(x, z) else 1000.0
