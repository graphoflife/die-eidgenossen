class_name GorgeShape
extends IslandShape
## Platform "Brook in the gorge": a mountain brook between rock walls, its fall
## into a round pool, blocks in the bed, a bridge, and a path up to the lip.

const SEA_LEVEL_OF_ZERO: float = 1030.0
const DECK := Rect2(11.0, 32.0, 9.0, 6.0)
## The brook from behind to the front: x, height of its water, z.
const BROOK: Array[Vector3] = [Vector3(-10.5, 14.6, -33.0), Vector3(-8.5, 14.3, -26.0), Vector3(-6.0, 13.8, -19.5), Vector3(-5.6, 13.5, -15.2), Vector3(-5.4, 7.0, -14.2),
	Vector3(-4.6, 6.9, -9.0), Vector3(-6.4, 6.4, -3.0), Vector3(-4.0, 5.7, 3.0), Vector3(-1.5, 5.2, 9.0), Vector3(-5.0, 4.5, 16.0), Vector3(-10.5, 3.9, 23.0), Vector3(-13.0, 3.4, 33.0)]
## Number of the point where the water falls.
const LIP: int = 3
const POOL := Vector2(-4.8, -9.8)
const POOL_WIDE: float = 5.4
const BED_HALF: float = 1.55
const DEEP: float = 0.5
const PATH: Array[Vector2] = [Vector2(15.5, 32.0), Vector2(14.0, 24.0), Vector2(9.0, 15.0), Vector2(3.8, 9.8)]
const PATH_BEYOND: Array[Vector2] = [Vector2(-7.2, 8.0), Vector2(-13.5, 4.5), Vector2(-17.5, -2.5), Vector2(-19.0, -10.0), Vector2(-16.5, -17.0), Vector2(-11.0, -20.5)]
const BRIDGE_WIDE: float = 1.7
const TREES: Array[Array] = [["spruce", Vector2(-13.0, -26.5), 1.35], ["spruce", Vector2(-15.8, -23.0), 1.1], ["spruce", Vector2(3.5, -24.0), 1.4], ["fir", Vector2(8.5, -20.5), 1.35],
	["spruce", Vector2(6.0, -28.0), 1.2], ["maple", Vector2(9.0, -8.5), 1.0], ["beech", Vector2(15.0, -12.0), 1.15], ["spruce", Vector2(-24.0, -14.0), 1.35], ["fir", Vector2(-26.0, -4.0), 1.2],
	["beech", Vector2(-23.0, 6.5), 1.05], ["ash", Vector2(12.5, 2.0), 1.0], ["birch", Vector2(-15.5, 14.0), 0.85], ["alder", Vector2(-15.0, 27.0), 0.8], ["alder", Vector2(-2.0, 20.5), 0.75],
	["spruce", Vector2(20.0, -20.0), 1.3], ["spruce", Vector2(24.5, -8.0), 1.2], ["hazel", Vector2(1.5, 17.0), 0.7], ["hazel", Vector2(-10.5, 12.5), 0.75], ["hazel", Vector2(-23.5, 16.5), 0.9]]


## Metres to the middle of the brook, height of its water there.
func _brook_at(at: Vector2) -> Vector2:
	var best := Vector2(INF, 0.0)
	for i: int in BROOK.size() - 1:
		var a := Vector2(BROOK[i].x, BROOK[i].z)
		var b := Vector2(BROOK[i + 1].x, BROOK[i + 1].z)
		var on: Vector2 = Geometry2D.get_closest_point_to_segment(at, a, b)
		var off: float = at.distance_to(on)
		if off < best.x:
			best = Vector2(off, lerpf(BROOK[i].y, BROOK[i + 1].y, a.distance_to(on) / a.distance_to(b)))
	return best


func compute_height(x: float, z: float) -> float:
	var at := Vector2(x, z)
	var brook: Vector2 = _brook_at(at)
	var back: float = smoothstep(17.0, -15.0, z + _forest.get_noise_2d(x * 4.0, z * 4.0) * 9.0)
	var land: float = lerpf(5.6 + absf(x + 4.0) * 0.045, 16.2 + absf(x + 6.0) * 0.06, back)
	land += _detail.get_noise_2d(x * 1.5, z * 1.5) * 0.9 + _detail.get_noise_2d(x * 4.0 + 90.0, z * 4.0) * 0.25
	# Upright walls where the land is high above the water, soft banks at the front.
	var walls: float = smoothstep(2.0, 6.0, land - brook.y)
	var pool: float = at.distance_to(POOL)
	var out: float = minf(brook.x - BED_HALF, pool - POOL_WIDE) + _detail.get_noise_2d(x * 5.0, z * 5.0) * 2.2 * walls
	var bed: float = brook.y - DEEP - 0.9 * smoothstep(POOL_WIDE, 1.0, pool) * smoothstep(-15.0, -13.5, z)
	# A ledge halfway up, so that the wall does not look poured.
	var up: float = lerpf(smoothstep(-0.4, 6.5, out), clampf(out / 1.7, 0.0, 1.0) * 0.70 + smoothstep(2.6, 4.4, out) * 0.30, walls)
	var height: float = lerpf(bed, maxf(land, bed + 0.8), up)
	var to_deck: float = maxf(at.distance_to(Vector2(15.5, 33.0)) - 4.0, 0.0)
	return lerpf(deck_height() + 0.02, height, smoothstep(0.0, 9.0, to_deck))


func _shape_land() -> void:
	for line: Array[Vector2] in [PATH, PATH_BEYOND]:
		var way := GradedWay.new(PackedVector2Array(line), GradedWay.Kind.FOOT, 0.55)
		WayGrader.new(self).grade(way)
		way.tread = 0.02
		ways.append(way)
	ways_are_built = false


## No earth from the path falls into the bed.
func may_dig(x: float, z: float, _height: float) -> float:
	return smoothstep(BED_HALF, BED_HALF + 1.2, _brook_at(Vector2(x, z)).x)


func water_level_at(x: float, z: float) -> float:
	if not is_inside(x, z):
		return super(x, z)
	var at := Vector2(x, z)
	var brook: Vector2 = _brook_at(at)
	if at.distance_to(POOL) < POOL_WIDE + 1.0 and z > -14.6:
		return BROOK[LIP + 1].y
	# Falls off gently beside the bed: the stored grid is too coarse for an edge.
	return brook.y - maxf(brook.x - BED_HALF - 1.4, 0.0) * 0.6


func is_still_water(x: float, z: float) -> bool:
	return Vector2(x, z).distance_to(POOL) < POOL_WIDE


func current_at(x: float, z: float) -> Vector2:
	var at := Vector2(x, z)
	var best: float = INF
	var flow := Vector2.DOWN
	for i: int in BROOK.size() - 1:
		var a := Vector2(BROOK[i].x, BROOK[i].z)
		var b := Vector2(BROOK[i + 1].x, BROOK[i + 1].z)
		var off: float = at.distance_to(Geometry2D.get_closest_point_to_segment(at, a, b))
		if off < best:
			best = off
			flow = (b - a).normalized()
	return flow * (0.3 if is_still_water(x, z) else 1.0)


## The fall is louder than the brook and heard from everywhere on the block.
func running_water_near(at: Vector3) -> Vector4:
	var fall: Vector3 = BROOK[LIP + 1]
	if at.distance_to(fall) < 15.0:
		return Vector4(fall.x, fall.y, fall.z, 1.0)
	var nearest: Vector3 = fall
	for i: int in BROOK.size() - 1:
		var on: Vector3 = Geometry3D.get_closest_point_to_segment(at, BROOK[i], BROOK[i + 1])
		if on.distance_to(at) < nearest.distance_to(at):
			nearest = on
	return Vector4(nearest.x, nearest.y, nearest.z, 0.6)


func forest_at(x: float, z: float, _height: float) -> float:
	var at := Vector2(x, z)
	var back: float = smoothstep(6.0, -6.0, z + _forest.get_noise_2d(x * 5.5, z * 5.5) * 9.0)
	return back * smoothstep(5.5, 9.5, _brook_at(at).x) * 0.8


func leaf_wood_at(_x: float, _z: float, _height: float) -> float:
	return 0.45


func lone_tree_chance(_x: float, _z: float) -> float:
	return 0.0


func has_reeds() -> bool:
	return false


func has_orchard(_x: float, _z: float) -> bool:
	return false


func sea_height(height: float) -> float:
	return SEA_LEVEL_OF_ZERO + height


func lime_at(_x: float, _z: float) -> float:
	return 0.8


func planted_trees() -> Array[Array]:
	return TREES


## Blocks in the bed and round the pool.
func placed_rocks() -> Array[Vector3]:
	return [Vector3(-8.6, -6.4, 0.95), Vector3(-1.2, -7.0, 1.1), Vector3(-0.4, -10.0, 0.7), Vector3(-5.6, -2.4, 0.65), Vector3(-3.6, 1.6, 0.8), Vector3(-6.0, 0.6, 0.5), Vector3(-3.6, 13.0, 0.7),
		Vector3(-6.6, 18.6, 0.8), Vector3(-8.2, 19.6, 0.45), Vector3(-11.6, 25.5, 0.6), Vector3(-9.2, -23.6, 0.6), Vector3(6.0, 20.0, 0.7), Vector3(-20.0, 20.0, 0.9)]


func furnish(to: Node3D) -> void:
	to.add_child(GorgeBrook.new(self))
	var land := func(at: Vector2) -> float: return height_at(at.x, at.y)
	var bridge := KitBridge.new(PackedVector2Array([PATH[-1], PATH_BEYOND[0]]), BRIDGE_WIDE, land)
	var piece := KitPiece.new(Vector3(-1.5, 0.0, 9.0))
	bridge.draw(piece)
	for node: Node3D in piece.nodes():
		to.add_child(node)


func soil() -> float:
	return 0.6


func deck() -> Rect2:
	return DECK


func deck_height() -> float:
	return 5.6


func first_look() -> float:
	return 27.0


func places() -> Dictionary:
	return {"Deck": DECK.get_center(), "At the pool": Vector2(0.8, -5.0), "On the bridge": Vector2(-1.5, 9.0), "Above the fall": PATH_BEYOND[-1]}
