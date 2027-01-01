class_name StreamShape
extends TrueShape
## The land as somebody sees it who flies between two places: the measured
## heights everywhere, nothing stored, nothing dug. Only reads, so any core may
## ask. While the place one comes from still stands, its ground counts there.

var inner: TrueShape

## Under the painted lakes lies a simple bed so deep, metres: enough to swim, too little to dive.
const BED: float = 1.6
## The paint hides whatever is below it: who swims there lies so much higher, metres.
const LIFT: float = 0.30


## shores: if they are known already; to work them out takes long near a lake, see ShoresAhead.
static func around(at: Vector2, on: SwissLand, shores_there: ShoreMap = null) -> StreamShape:
	var shape := StreamShape.new()
	shape.zero = at
	shape.known = TrueHeights.shared()
	shape.land = on
	shape.shores = shores_there if shores_there != null else ShoreMap.new(on, at)
	return shape


func _is_inner(x: float, z: float) -> bool:
	return inner != null and maxf(absf(x), absf(z)) < inner.half


## around() gives it. To ask for the one of the place would read the whole map of a place that is being left
## once more, half a second in the middle of the change.
func _first_land() -> SwissLand:
	return null


## As the finest net of far_land.gdshader with smooth_wide = 1.
## waits: for the finest heights, also on the main thread and from the disk, about 10 ms.
func compute_height(x: float, z: float, waits: bool = false) -> float:
	var east: float = zero.x + x
	var north: float = zero.y - z
	var share: float = ModelledSquares.free_share(_modelled, x, z) if known != null else 0.0
	if share > 0.0:
		var found: float = known.height_at(east, north) if waits else known.ground_at(east, north)
		if not is_nan(found):
			return (found if share >= 1.0 else lerpf(_coarse_at(east, north), found, share)) - SEA_LEVEL_OF_ZERO
	return _coarse_at(east, north) - SEA_LEVEL_OF_ZERO


func _coarse_at(east: float, north: float) -> float:
	var fine_here: float = land.fine_share(east, north)
	if fine_here >= 1.0:
		return land.smooth_height_at(east, north)
	if fine_here <= 0.0:
		return land.wide_height_at(east, north, true)
	return lerpf(land.wide_height_at(east, north, false), land.height_at(east, north), fine_here)


func _is_lake(east: float, north: float) -> bool:
	return land.is_water(east, north)


func is_dry_far(x: float, z: float) -> bool:
	for off: Vector2 in [Vector2(-12.0, -12.0), Vector2(12.0, -12.0), Vector2(-12.0, 12.0), Vector2(12.0, 12.0)]:
		if _is_lake(zero.x + x + off.x, zero.y - z + off.y):
			return false
	return true


func wood_at(x: float, z: float, height: float) -> float:
	return wood_outside(x, z, height)


## As OpenShape: no tree stands on bare rock, seen from the air or not.
func bare_at(x: float, z: float) -> float:
	return maxf(super(x, z), mapped_bare(x, z))


func height_at(x: float, z: float) -> float:
	return inner.height_at(x, z) if _is_inner(x, z) else floor_at(x, z)


## What feet touch: the land, or the simple bed of a lake.
func floor_at(x: float, z: float, waits: bool = false) -> float:
	return compute_height(x, z, waits) - (BED if _is_lake(zero.x + x, zero.y - z) else 0.0)


## As it is drawn and touched: flat triangles between points StreamGround.CELL apart, divided as PlaneMesh does.
func drawn_at(x: float, z: float) -> float:
	if _is_inner(x, z):
		return inner.height_at(x, z)
	var cell: float = StreamGround.CELL
	var corner := Vector2(floorf(x / cell), floorf(z / cell)) * cell
	var part: Vector2 = (Vector2(x, z) - corner) / cell
	var east: float = floor_at(corner.x + cell, corner.y)
	var south: float = floor_at(corner.x, corner.y + cell)
	if part.x + part.y <= 1.0:
		var first: float = floor_at(corner.x, corner.y)
		return first + (east - first) * part.x + (south - first) * part.y
	var last: float = floor_at(corner.x + cell, corner.y + cell)
	return last + (south - last) * (1.0 - part.x) + (east - last) * (1.0 - part.y)


func water_level_at(x: float, z: float) -> float:
	if _is_inner(x, z):
		return inner.water_level_at(x, z)
	return compute_height(x, z) + (LIFT if _is_lake(zero.x + x, zero.y - z) else -20.0)


func is_wet(x: float, z: float, margin: float = 0.0) -> bool:
	return inner.is_wet(x, z, margin) if _is_inner(x, z) else _is_lake(zero.x + x, zero.y - z)


func trodden_distance(x: float, z: float) -> float:
	return inner.trodden_distance(x, z) if _is_inner(x, z) else Trodden.REACH


func forest_at(x: float, z: float, height: float) -> float:
	return inner.forest_at(x, z, height) if _is_inner(x, z) else wood_at(x, z, height)


func outer_forest_at(x: float, z: float) -> bool:
	return is_dry_far(x, z) and wood_at(x, z, compute_height(x, z)) > 0.5


func building_distance(x: float, z: float) -> float:
	return inner.building_distance(x, z) if _is_inner(x, z) else real_distance(x, z)


func is_paved(x: float, z: float) -> bool:
	return inner.is_paved(x, z) if _is_inner(x, z) else false
