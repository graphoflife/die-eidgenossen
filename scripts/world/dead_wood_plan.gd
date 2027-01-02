class_name DeadWoodPlan
extends RefCounted
## Decides where wood lies on the ground and why: trees that a storm has broken
## or uprooted, stumps the axe left, driftwood from the last flood.
## dead_wood.gd draws it, undergrowth.gd puts moss, ferns and twigs around it.
## Farmers fetch every stick near their houses, so the forest there is tidy.
## Works on any thread: a cell always gives the same result.

enum {OLD_TRUNK, FRESH_TRUNK, UPROOTED, SNAG, STUMP, BRANCH, DRIFTWOOD, BRUSHWOOD, KIND_COUNT}

const CELL: float = 64.0
## Spots tried per cell in the forest and along the water.
const FOREST_TRIES: int = 16
const SHORE_TRIES: int = 60
## Length of the meshes in dead_wood_meshes.gd, metres.
const LENGTHS: Dictionary = {OLD_TRUNK: 6.5, FRESH_TRUNK: 10.0, UPROOTED: 10.5, DRIFTWOOD: 3.2}
## Firewood is worth the walk up to so many metres from the houses.
const TIDY_FROM: float = 30.0
const TIDY_TO: float = 170.0
const TRUNK_GRID: float = 4.0
## A lying trunk keeps this far from standing ones.
const TRUNK_GAP: float = 0.75

## Standing trees, filled by forest.gd: square of 4 m -> their places.
## The last two lands are kept: the old place still stands while the next one is planted.
static var _lands: Array[TerrainShape] = []
static var _standing: Array[Dictionary] = []
static var _lock := Mutex.new()


class Site:
	var kind: int
	var at: Vector2
	var way: Vector2
	var size: float

	func _init(new_kind: int, new_at: Vector2, new_way: Vector2, new_size: float) -> void:
		kind = new_kind
		at = new_at
		way = new_way
		size = new_size

	func end() -> Vector2:
		return at + way * float(LENGTHS.get(kind, 0.0)) * size


## The trees of this land, none yet. forest.gd fills it before anybody asks.
static func begin(land: TerrainShape) -> Dictionary:
	var trees: Dictionary[Vector2i, PackedVector2Array] = {}
	_lock.lock()
	_lands.append(land)
	_standing.append(trees)
	if _lands.size() > 2:
		_lands.pop_front()
		_standing.pop_front()
	_lock.unlock()
	return trees


static func _trees_of(land: TerrainShape) -> Dictionary:
	_lock.lock()
	var at: int = _lands.rfind(land)
	var trees: Dictionary = _standing[at] if at >= 0 else {}
	_lock.unlock()
	return trees


static func add_standing(standing: Dictionary, at: Vector3) -> void:
	var here := Vector2(at.x, at.z)
	var key := Vector2i((here / TRUNK_GRID).floor())
	var known: PackedVector2Array = standing.get(key, PackedVector2Array())
	known.append(here)
	standing[key] = known


## All dead wood in one cell. cell = corner of the cell / CELL.
static func sites(cell: Vector2i, shape: TerrainShape) -> Array[Site]:
	var rng := RandomNumberGenerator.new()
	# Open places overlap: there the same wood lies on the same spot in each of them.
	var key: Vector2i = cell + Vector2i(((shape as TrueShape).pattern_zero() / CELL).round()) if shape is OpenShape else cell
	rng.seed = hash(key) + 4711
	var found: Array[Site] = []
	for i: int in FOREST_TRIES:
		_try_forest((Vector2(cell) + Vector2(rng.randf(), rng.randf())) * CELL, shape, rng, found)
	for i: int in SHORE_TRIES:
		_try_shore((Vector2(cell) + Vector2(rng.randf(), rng.randf())) * CELL, shape, rng, found)
	return found


static func _try_forest(at: Vector2, shape: TerrainShape, rng: RandomNumberGenerator, found: Array[Site]) -> void:
	var y: float = shape.height_at(at.x, at.y)
	var dice: float = rng.randf()
	if shape.forest_at(at.x, at.y, y) < 0.5 or not _is_open(at, shape, 2.5):
		return
	var steep: float = 1.0 - shape.normal_at(at.x, at.y).y
	var wild: float = clampf(smoothstep(TIDY_FROM, TIDY_TO, shape.building_distance(at.x, at.y)) * 0.85 + smoothstep(0.05, 0.22, steep) * 0.35, 0.0, 1.0)
	if dice < 0.50 * wild:
		var fate: float = rng.randf()
		var kind: int = UPROOTED if fate < 0.22 else (FRESH_TRUNK if fate < 0.50 else OLD_TRUNK)
		_fell(kind, at, shape, rng, found)
	elif dice < 0.50 * wild + 0.34 * (1.0 - wild * 0.8):
		found.append(Site.new(STUMP, at, _any_way(rng), rng.randf_range(0.75, 1.25)))
		var beside: Vector2 = at + _any_way(rng) * rng.randf_range(1.8, 2.8)
		if rng.randf() < 0.35 * (1.0 - wild) and _is_open(beside, shape, 1.8):
			found.append(Site.new(BRUSHWOOD, beside, _any_way(rng), rng.randf_range(0.8, 1.2)))
	elif dice > 1.0 - 0.22 * wild:
		found.append(Site.new(BRANCH, at, _any_way(rng), rng.randf_range(0.7, 1.3)))


## Lays a tree where it fits between the standing ones and on the ground.
static func _fell(kind: int, at: Vector2, shape: TerrainShape, rng: RandomNumberGenerator, found: Array[Site]) -> void:
	var size: float = rng.randf_range(0.75, 1.15)
	var turn: float = rng.randf() * TAU
	for i: int in 12:
		var tree := Site.new(kind, at, Vector2.from_angle(turn + i * TAU / 12.0), size)
		if not _fits(tree, shape):
			continue
		found.append(tree)
		if kind == FRESH_TRUNK or (kind == OLD_TRUNK and rng.randf() < 0.5):
			# It broke off here; the stump still stands.
			found.append(Site.new(SNAG, at - tree.way * 0.75, tree.way, size * rng.randf_range(0.85, 1.1)))
		if kind != OLD_TRUNK:
			for k: int in rng.randi_range(1, 3):
				var p: Vector2 = tree.end() + Vector2(rng.randfn(), rng.randfn()) * 1.3
				if _is_open(p, shape, 1.0):
					found.append(Site.new(BRANCH, p, tree.way.rotated(rng.randfn() * 0.7), rng.randf_range(0.6, 1.1)))
		return


## The flood leaves wood along the water line, several pieces in one place.
static func _try_shore(at: Vector2, shape: TerrainShape, rng: RandomNumberGenerator, found: Array[Site]) -> void:
	if not shape.is_wet(at.x, at.y, 0.75) or shape.is_wet(at.x, at.y, 0.12) or shape.building_distance(at.x, at.y) < 14.0:
		return
	var slope: Vector3 = shape.normal_at(at.x, at.y)
	if slope.y < 0.88 or rng.randf() < 0.55 or not shape.is_free(at.x, at.y, 1.5):
		return
	var shore: Vector2 = Vector2(-slope.z, slope.x).normalized() if slope.y < 0.999 else _any_way(rng)
	var log_piece := Site.new(DRIFTWOOD, at, shore.rotated(rng.randfn() * 0.25), rng.randf_range(0.55, 1.2))
	if _fits(log_piece, shape):
		found.append(log_piece)
	for k: int in rng.randi_range(0, 2):
		var p: Vector2 = at + shore * rng.randfn() * 2.0
		if _is_open(p, shape, 1.0):
			found.append(Site.new(BRANCH, p, shore.rotated(rng.randfn() * 0.4), rng.randf_range(0.4, 0.8)))


static func _fits(tree: Site, shape: TerrainShape) -> bool:
	var end: Vector2 = tree.end()
	if absf(end.x) > shape.half - 3.0 or absf(end.y) > shape.half - 3.0:
		return false
	var from: float = DrawnGround.near_height(shape, tree.at)
	var to: float = DrawnGround.near_height(shape, end)
	if absf(to - from) > tree.at.distance_to(end) * 0.55:
		return false
	var trees: Dictionary = _trees_of(shape)
	for i: int in 9:
		var t: float = i / 8.0
		var p: Vector2 = tree.at.lerp(end, t)
		# The ground must neither fall away below the trunk nor bury it.
		var above: float = lerpf(from, to, t) - DrawnGround.near_height(shape, p)
		if above > 0.16 or above < -0.30 or not _is_open(p, shape, 1.8) or _hits_trunk(p, trees):
			return false
	return true


static func _is_open(at: Vector2, shape: TerrainShape, margin: float) -> bool:
	return maxf(absf(at.x), absf(at.y)) < shape.half - 2.0 and shape.is_free(at.x, at.y, margin) and not shape.is_wet(at.x, at.y, 0.08) and not RockField.of(shape).stands_at(at.x, at.y, 0.2)


static func _hits_trunk(at: Vector2, standing: Dictionary) -> bool:
	var key := Vector2i((at / TRUNK_GRID).floor())
	for z: int in range(-1, 2):
		for x: int in range(-1, 2):
			for tree: Vector2 in standing.get(key + Vector2i(x, z), PackedVector2Array()):
				if tree.distance_squared_to(at) < TRUNK_GAP * TRUNK_GAP:
					return true
	return false


static func _any_way(rng: RandomNumberGenerator) -> Vector2:
	return Vector2.from_angle(rng.randf() * TAU)
