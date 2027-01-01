class_name BackRows
extends RefCounted
## Quiet houses behind the promenade and across the Reuss, set out by rule: only
## outlines that close the view. No real house is meant.

const NEXT: float = 25.0              ## metres between two houses in a row
const ROWS: float = 27.0
const FROM_LAKE := Vector2(76.0, 520.0)   ## first and last row, metres from the water
const REACH: float = 1150.0
const STEEPEST: float = 0.24
const EMPTY: float = 0.16             ## share of gardens and yards


static func lay_out(shape: QuayShape) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1950
	var fronts: Array[Dictionary] = QuayPlan.fronts()
	var keep_free: Array[Vector3] = [Vector3(QuayPlan.great_church().x, QuayPlan.great_church().y, 62.0)]
	for one: Array in QuayPlan.of_year(TerrainShape.place).get("far_shore", []):
		keep_free.append(Vector3(one[1], one[2], maxf(one[3], one[4]) * 0.5 + 14.0))
	# The tracks behind the station.
	keep_free.append_array([Vector3(-290, 420, 85), Vector3(-300, 540, 85), Vector3(-310, 660, 85)])
	var found: Array[Dictionary] = []
	var count: int = int(REACH / ROWS)
	for row: int in range(-count, count + 1):
		for column: int in range(-count, count + 1):
			var at := Vector2(column * NEXT + (row % 2) * 7.0, row * ROWS) + Vector2(rng.randf_range(-2.5, 2.5), rng.randf_range(-3.0, 3.0))
			var dice := Vector3(rng.randf(), rng.randf(), rng.randf())
			var shore: float = shape.shores.lake_distance(at.x, at.y) if maxf(absf(at.x), absf(at.y)) < ShoreMap.REACH - 40.0 else _far_shore(shape, at)
			if shore < FROM_LAKE.x or shore > FROM_LAKE.y or dice.x < EMPTY + 0.5 * smoothstep(250.0, FROM_LAKE.y, shore):
				continue
			# Beyond the square the painted lake counts, not the drawn shore.
			if maxf(absf(at.x), absf(at.y)) > TerrainShape.HALF and shape.is_open_water(at.x, at.y, 12.0):
				continue
			# North of the Musegg wall and high on the hills the town thins out.
			if _slope(shape, at) > STEEPEST or keep_free.any(func(spot: Vector3) -> bool: return Vector2(spot.x, spot.y).distance_to(at) < spot.z):
				continue
			var size := Vector2(lerpf(13.0, 21.0, dice.y), lerpf(11.0, 15.0, dice.z))
			if fronts.any(func(front: Dictionary) -> bool: return (front.at as Vector2).distance_to(at) < (front.size as Vector2).length() * 0.5 + 12.0):
				continue
			var near_centre: float = 1.0 - smoothstep(200.0, 420.0, shore)
			found.append({at = at, size = size, facing = (0.0 if dice.z < 0.65 else PI * 0.5) + (dice.y - 0.5) * 0.16, floors = 3 + int(near_centre * dice.x * 2.6), style = &"back", tint = dice.y})
	return found


static func _far_shore(shape: QuayShape, at: Vector2) -> float:
	for ring: int in [60, 120]:
		for k: int in 8:
			var spot: Vector2 = shape.to_swiss(at.x, at.y) + Vector2.from_angle(k * TAU / 8.0) * ring
			if shape.land.is_lake(spot.x, spot.y):
				return ring - 40.0
	return 200.0 if at.length() < REACH * 0.9 else 1000.0


static func _slope(shape: QuayShape, at: Vector2) -> float:
	const APART: float = 14.0
	return Vector2(shape.natural_height(at + Vector2(APART, 0)) - shape.natural_height(at - Vector2(APART, 0)),
			shape.natural_height(at + Vector2(0, APART)) - shape.natural_height(at - Vector2(0, APART))).length() / (APART * 2.0)
