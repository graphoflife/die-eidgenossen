class_name RockField
extends RefCounted
## Where rocks lie, in both places. They come in families: a block with its
## splinters, heaps that farmers cleared from their meadows, stones in the bed
## of river and brook, scree on the pass. rocks.gd draws them; plants and
## animals ask stands_at() or look through `large`.

## The land is laid out in so many parts at the same time. The numbers of
## tries, stones and families below are for each of them.
const PARTS: int = 8
## Spots that are looked at, and how many of them get rocks where.
const TRIES: int = 1200
const IN_FOREST: float = 0.15
const ON_MEADOW: float = 0.034
const BELOW_STEEP: float = 0.16
const ON_PASS: float = 0.30
const AT_FOREST_EDGE: float = 0.10
## Heights between which the pass turns bare and stony.
const PASS_FROM: float = 230.0
const PASS_TO: float = 335.0
## Stones per place along river, brook and lake.
const WATER_STONES: int = 112
## Families below and outside the wall on the Musegg.
const WALL_FAMILIES: int = 6
## Steeper ground (y of its normal) holds no loose rock; it rolls on.
const STEEPEST: float = 0.79
const LARGEST: float = 1.45       ## half its width in metres
const CELL: float = 3.0

## One rock. radius = half its width.
class Rock:
	var place: Transform3D
	var radius: float
	var kind: RockShapes.Kind
	var number: int
	var moss: float
	var lichen: float
	var luck: float

static var _lands: Array[TerrainShape] = []
static var _fields: Array[RockField] = []
static var _lock := Mutex.new()

## The quays of Lucerne end here, x; so far from the houses no stone lies.
const QUAYS_END: float = 112.0
const QUAY_ROOM: float = 17.0
## Kept free around the shelter below the pass, metres.
const HUT_ROOM: float = 5.5

var _built_lines: Array[PackedVector2Array] = []
var rocks: Array[Rock] = []
## Rocks one can sit or climb on: x, height of the top, z, radius.
var large: Array[Vector4] = []
var _cells: Dictionary = {}
var _shape: TerrainShape
var _rng := RandomNumberGenerator.new()
## Slope, forest and water where the current family lies; the same for all of it.
var _slope: Vector3
var _forest: float
var _damp: float
## No house or garden anywhere near this family.
var _lonely: bool


## The rocks of the current place.
static func shared() -> RockField:
	return of(TerrainShape.shared())


## Those of one land. The last two are kept: the old place still stands while the next one is built.
static func of(land: TerrainShape) -> RockField:
	_lock.lock()
	for i: int in _lands.size():
		if _lands[i] == land:
			var known: RockField = _fields[i]
			_lock.unlock()
			return known
	var fresh := RockField.new()
	fresh._lay_out(land)
	_lands.append(land)
	_fields.append(fresh)
	if _lands.size() > 2:
		_lands.pop_front()
		_fields.pop_front()
	_lock.unlock()
	return fresh


## Does a rock stand here? margin = so many metres around count as well.
func stands_at(x: float, z: float, margin: float = 0.0) -> bool:
	var reach: int = ceili((LARGEST + margin) / CELL)
	var here := Vector2i(floori(x / CELL), floori(z / CELL))
	for i: int in range(-reach, reach + 1):
		for k: int in range(-reach, reach + 1):
			for spot: Vector3 in _cells.get(here + Vector2i(i, k), _NOTHING):
				if Vector2(spot.x - x, spot.y - z).length_squared() < (spot.z + margin) * (spot.z + margin):
					return true
	return false


## No rock is tried for farther from the middle of a place than this, metres.
const LAST_ROCK: float = 505.0
## Side of the squares with their own dice in the open land, metres. Places there lie on a grid of 256 m.
const ROCK_SQUARE: float = 64.0
const _NOTHING: PackedVector3Array = []
const FIRST_SEED: int = 41


func _lay_out(shape: TerrainShape) -> void:
	# Whatever is only made when first asked for must exist before the threads.
	_shape = shape
	_know_ground(Vector2.ZERO)
	_is_open(Vector2(200.0, 200.0), 1.0)
	Ways.shared()
	var parts: Array[RockField] = []
	for i: int in PARTS:
		var part := RockField.new()
		part._shape = shape
		part._rng.seed = FIRST_SEED + i
		parts.append(part)
	# Under a lock, so not with the pool.
	Ahead.share_out(func(i: int) -> void: parts[i]._lay_out_part(), PARTS)
	for part: RockField in parts:
		rocks.append_array(part.rocks)
		large.append_array(part.large)
	for rock: Rock in rocks:
		if rock.radius > 0.12:
			var at: Vector3 = rock.place.origin
			var key := Vector2i(floori(at.x / CELL), floori(at.z / CELL))
			if not _cells.has(key):
				_cells[key] = PackedVector3Array()
			_cells[key].append(Vector3(at.x, at.z, rock.radius))


func _lay_out_part() -> void:
	if _rng.seed == FIRST_SEED:
		for one: Vector3 in _shape.placed_rocks():
			_family(Vector2(one.x, one.y), one.z)
		_rng.seed = FIRST_SEED
	if _shape is LucerneShape:
		_built_lines = GroundsPlan.LAKE_WALLS + GroundsPlan.STOCKADES + ([LucernePlan.KAPELLBRUECKE, LucernePlan.HOFBRUECKE, LucernePlan.SPREUERBRUECKE, LucernePlan.REUSSBRUECKE] as Array[PackedVector2Array])
	if _shape is OpenShape:
		_try_cells(_rng.seed - FIRST_SEED)
	else:
		for i: int in TRIES:
			_try_spot(Vector2(_rng.randf_range(-LAST_ROCK, LAST_ROCK), _rng.randf_range(-LAST_ROCK, LAST_ROCK)))
	_line_waters(WATER_STONES)
	if _shape is LucerneShape:
		for i: int in WALL_FAMILIES:
			var x: float = _rng.randf_range(-290.0, 80.0)
			_family(Vector2(x, _rng.randf_range(-288.0, -240.0)), _rng.randf_range(0.35, 1.0))


## Open places overlap: each square of the country has its own dice, so the same rocks lie in every place that holds it.
## part: this one of PARTS; the squares are shared out.
func _try_cells(part: int) -> void:
	var dice: int = _rng.seed
	var tries: int = roundi(float(TRIES * PARTS) * ROCK_SQUARE * ROCK_SQUARE / (4.0 * LAST_ROCK * LAST_ROCK))
	var zero := Vector2i(((_shape as TrueShape).pattern_zero() / ROCK_SQUARE).round())
	var half: int = ceili(TerrainShape.HALF / ROCK_SQUARE)
	for number: int in range(part, 4 * half * half, PARTS):
		@warning_ignore("integer_division")
		var square := Vector2i(number % (2 * half) - half, number / (2 * half) - half)
		_rng.seed = hash(square + zero) + FIRST_SEED
		for i: int in tries:
			var luck: int = _rng.randi()
			var after: int = _rng.randi()
			_rng.seed = luck
			var at: Vector2 = (Vector2(square) + Vector2(_rng.randf(), _rng.randf())) * ROCK_SQUARE
			if maxf(absf(at.x), absf(at.y)) < LAST_ROCK:
				_try_spot(at)
			# What one spot needs of the dice does not change the next one.
			_rng.seed = after
	_rng.seed = dice


func _try_spot(at: Vector2) -> void:
	# Most spots are ruled out early, before anything costly is asked.
	const NEVER: float = IN_FOREST + AT_FOREST_EDGE + ON_MEADOW + BELOW_STEEP
	var luck: float = _rng.randf()
	if luck > NEVER + ON_PASS:
		return
	var height: float = _shape.height_at(at.x, at.y)
	var high: float = _shape.stony_at(height)
	if luck > NEVER + ON_PASS * high:
		return
	var steep: float = _steep_above(at, height)
	var chance: float = ON_MEADOW + BELOW_STEEP * steep + ON_PASS * high
	if luck > chance + IN_FOREST + AT_FOREST_EDGE or _shape.is_wet(at.x, at.y, 0.3):
		return
	var forest: float = _shape.forest_at(at.x, at.y, height)
	var edge: float = smoothstep(0.02, 0.15, forest) * smoothstep(0.6, 0.35, forest)
	if luck < edge * AT_FOREST_EDGE:
		_cleared_stones(at)
	elif luck < chance + forest * IN_FOREST:
		# Few are big. Rockfall brings larger pieces.
		_family(at, 0.34 + (LARGEST - 0.34) * pow(_rng.randf(), 2.4 - 1.3 * maxf(steep, high * 0.8)))


## 1 = foot of a steep slope, where fallen rock comes to rest.
func _steep_above(at: Vector2, height: float) -> float:
	const FAR: float = 14.0
	var n: Vector3 = _shape.normal_at(at.x, at.y)
	var flat := Vector2(-n.x, -n.z)
	if flat.length() < 0.05:
		return 0.0
	var up: Vector2 = at + flat.normalized() * FAR
	var above: float = (_shape.height_at(up.x, up.y) - height) / FAR
	return smoothstep(0.52, 0.85, above) * smoothstep(0.9, 0.5, flat.length())


## One block, splinters close to it, small stones further off and downhill.
func _family(at: Vector2, radius: float) -> void:
	var kind: RockShapes.Kind = ([RockShapes.Kind.BLOCK, RockShapes.Kind.BLOCK, RockShapes.Kind.SLAB, RockShapes.Kind.ROUND] as Array)[_rng.randi() % 4]
	if not _put(at, radius, kind):
		return
	var n: Vector3 = _slope
	var count: int = _rng.randi_range(3, 5) + int(radius * 5.0)
	for i: int in count:
		var way := Vector2.from_angle(_rng.randf() * TAU)
		var far: float = radius * _rng.randf_range(0.85, 1.4) + 0.9 * pow(_rng.randf(), 2.0) * (1.0 + radius * 1.6)
		var spot: Vector2 = at + way * far + Vector2(n.x, n.z) * far * _rng.randf_range(0.0, 1.6)
		var size: float = maxf(radius * (0.07 + 0.42 * pow(_rng.randf(), 2.4)), 0.05)
		_put(spot, size, RockShapes.Kind.SPLINTER if kind != RockShapes.Kind.ROUND and _rng.randf() < 0.5 else (kind if _rng.randf() < 0.6 else RockShapes.Kind.BLOCK), 0.0, true)


## Farmers carried the stones to the edge of the meadow: a heap or a low row.
func _cleared_stones(at: Vector2) -> void:
	var row: bool = _rng.randf() < 0.5
	_know_ground(at)
	var n: Vector3 = _slope
	var along: Vector2 = Vector2(-n.z, n.x).normalized() if Vector2(n.x, n.z).length() > 0.03 else Vector2.from_angle(_rng.randf() * TAU)
	var long: float = _rng.randf_range(2.5, 6.0) if row else 0.75
	var wide: float = 0.35 if row else 0.75
	for i: int in int(long * 7.0) if row else 20:
		var a := Vector2(_rng.randfn(0.0, 0.42), _rng.randfn(0.0, 0.42)).limit_length(1.0)
		var share: float = _rng.randf_range(-1.0, 1.0) if row else a.x
		var spot: Vector2 = at + along * share * long + along.orthogonal() * a.y * wide
		var middle: float = 1.0 - (absf(a.y) if row else a.length())
		# Those in the middle lie on the others.
		_put(spot, _rng.randf_range(0.11, 0.26), RockShapes.Kind.ROUND if _rng.randf() < 0.55 else RockShapes.Kind.BLOCK, middle * (0.16 if row else 0.34) * _rng.randf(), true)


## Rounded stones in the bed and on the banks, in groups.
func _line_waters(count: int) -> void:
	if _shape is TrueShape:
		_line_rivers(count, _shape as TrueShape)
		return
	if not _shape is LucerneShape:
		return
	for i: int in count:
		var w: PackedFloat32Array = LucerneShape.WATERS[_rng.randi() % LucerneShape.NEAR_WATERS]
		var t: float = _rng.randf()
		var at := Vector2(lerpf(w[0], w[3], t), lerpf(w[1], w[4], t))
		if absf(at.x) > 500.0 or absf(at.y) > 500.0:
			continue
		at = _to_shore(at, Vector2(w[1] - w[4], w[3] - w[0]).normalized() * (1.0 if _rng.randf() < 0.5 else -1.0))
		if absf(at.x) > 505.0 or absf(at.y) > 505.0 or _shape.water_depth_at(at.x, at.y) > 1.3:
			continue
		var size: float = (0.10 + 0.75 * pow(_rng.randf(), 2.3))
		if not _put(at, size, RockShapes.Kind.ROUND if _rng.randf() < 0.8 else RockShapes.Kind.SLAB):
			continue
		for k: int in _rng.randi_range(1, 5):
			_put(at + Vector2(_rng.randfn(), _rng.randfn()) * (0.4 + size * 1.3), size * _rng.randf_range(0.15, 0.6) + 0.03, RockShapes.Kind.ROUND, 0.0, true)


## The big map: cobbles on the gravel bars everywhere, and blocks in the bed
## where the water falls. They are what makes it fall.
func _line_rivers(count: int, land: TrueShape) -> void:
	var stretches: Array[PackedFloat32Array] = land.shores.stretches()
	if stretches.is_empty():
		return
	for i: int in count:
		var here: PackedFloat32Array = stretches[_rng.randi() % stretches.size()]
		var middle := Vector2(here[0], here[1])
		var across := Vector2(-here[3], here[2])
		var half: float = here[4]
		var rapid: float = smoothstep(0.015, 0.06, here[5])
		var in_bed: bool = _rng.randf() < 0.18 + rapid * 0.6
		var out: float = half * (_rng.randf_range(0.0, 0.95) if in_bed else _rng.randf_range(0.9, 1.3) + 1.2 * absf(_rng.randfn(0.0, 0.8)))
		var at: Vector2 = middle + across * out * (1.0 if _rng.randf() < 0.5 else -1.0) + Vector2(here[2], here[3]) * _rng.randf_range(-4.0, 4.0)
		if absf(at.x) > 505.0 or absf(at.y) > 505.0:
			continue
		# A block is never wider than a third of the brook it lies in.
		var most: float = minf(0.75 + rapid * 0.5, half * 0.42)
		var size: float = 0.10 + most * pow(_rng.randf(), 1.5 if in_bed else 2.6)
		if not _put(at, size, RockShapes.Kind.ROUND if _rng.randf() < 0.75 else RockShapes.Kind.BLOCK):
			continue
		for k: int in _rng.randi_range(2, 7):
			_put(at + Vector2(_rng.randfn(), _rng.randfn()) * (0.5 + size * 1.4), size * _rng.randf_range(0.15, 0.55) + 0.03, RockShapes.Kind.ROUND, 0.0, true)


## Walks from the water to the shore.
func _to_shore(from: Vector2, way: Vector2) -> Vector2:
	const STEP: float = 2.5
	for i: int in 100:
		if not _shape.is_wet(from.x, from.y):
			break
		from += way * STEP
	return from - way * _rng.randf_range(-0.6, 3.2)


## Puts down one rock, sunk and tilted with the slope. False where people walk,
## live or plant. lifted = lies on other stones; member = close to the last one
## that was no member, so the slope is known.
func _put(at: Vector2, radius: float, kind: RockShapes.Kind, lifted: float = 0.0, member: bool = false) -> bool:
	if maxf(absf(at.x), absf(at.y)) > 508.0:
		return false
	if not member:
		_lonely = false
	if not _is_open(at, radius):
		return false
	if not member:
		_know_ground(at)
	elif _slope.y < 0.9 and _shape.normal_at(at.x, at.y).y < STEEPEST:
		return false
	if _slope.y < STEEPEST:
		return false
	var rock := Rock.new()
	rock.kind = kind
	rock.number = _rng.randi() % RockShapes.PER_KIND
	rock.radius = radius
	rock.luck = _rng.randf()
	var n: Vector3 = _slope
	var up: Vector3 = Vector3.UP.lerp(n, 0.75).normalized()
	var side: Vector3 = up.cross(Vector3(sin(rock.luck * TAU), 0, cos(rock.luck * TAU))).normalized()
	var loose: float = 0.10 if kind == RockShapes.Kind.SLAB else 0.24
	var turn: Basis = Basis(side, up, side.cross(up)) * Basis.from_euler(Vector3(_rng.randf_range(-loose, loose), 0, _rng.randf_range(-loose, loose)))
	turn = turn.scaled_local(Vector3(_rng.randf_range(0.85, 1.12), _rng.randf_range(0.8, 1.15), _rng.randf_range(0.85, 1.12)) * radius)
	# The lowest ground around it decides, so that no edge hangs in the air.
	var ground: float = _shape.height_at(at.x, at.y)
	if radius > 0.25:
		var flat := Vector2(n.x, n.z)
		var low: Vector2 = at + flat.limit_length(1.0) * radius
		ground = minf(ground, lerpf(ground, _shape.height_at(low.x, low.y), 0.6))
	# On a slope the lower side shows more, so it has to sit deeper.
	ground -= Vector2(n.x, n.z).length() * radius * 0.38
	var half: float = RockShapes.half_height(kind) * radius
	rock.place = Transform3D(turn, Vector3(at.x, ground + half * _rng.randf_range(0.20, 0.55) + lifted, at.y))
	_dress(rock, n)
	rocks.append(rock)
	if radius > 0.5:
		large.append(Vector4(at.x, rock.place.origin.y + half * 0.9, at.y, radius))
	return true


func _know_ground(at: Vector2) -> void:
	_slope = _shape.normal_at(at.x, at.y)
	_forest = _shape.forest_at(at.x, at.y, _shape.height_at(at.x, at.y))
	_damp = 1.0 if _shape.is_wet(at.x, at.y, 1.2) else 0.0
	_lonely = _shape.is_free(at.x, at.y, 12.0)


func _is_open(at: Vector2, radius: float) -> bool:
	# Beside a lane small stones may lie closer than blocks.
	if _shape.trodden_distance(at.x, at.y) < radius + (0.25 if radius < 0.2 else 0.75):
		return false
	if not _lonely and not _shape.is_free(at.x, at.y, radius + 0.9 if radius < 0.4 else radius + 1.8):
		return false
	for rest: Array in _shape.rests:
		if (rest[0] as Vector2).distance_squared_to(at) < 16.0:
			return false
	var plan: HamletPlan = _shape.hamlet
	if plan != null and radius > 0.12 and at.distance_squared_to(plan.center) < plan.reach * plan.reach:
		for fence: PackedVector2Array in plan.fences:
			for i: int in fence.size() - 1:
				if at.distance_to(Geometry2D.get_closest_point_to_segment(at, fence[i], fence[i + 1])) < radius + 0.3:
					return false
	if not _shape is LucerneShape:
		if at.distance_squared_to(Ways.shared().shelter) < (radius + HUT_ROOM) * (radius + HUT_ROOM):
			return false
	else:
		if _is_built(at, radius):
			return false
		# No stones left in ploughed land, nor right at the end of the plough.
		var fields: FieldMap = (_shape as LucerneShape).fields
		for side: Vector2 in [Vector2.ZERO, Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			var spot: Vector2 = at + side * (radius + 0.5)
			if fields.crop_at(spot.x, spot.y) != FieldsPlan.Crop.NONE:
				return false
		for wall: PackedVector2Array in [LucernePlan.NORTH_WALL, LucernePlan.SOUTH_WALL]:
			for i: int in wall.size() - 1:
				if at.distance_to(Geometry2D.get_closest_point_to_segment(at, wall[i], wall[i + 1])) < radius + 5.0:
					return false
	return true


## Quays, lake walls, bridges, farms and work places of Lucerne.
func _is_built(at: Vector2, radius: float) -> bool:
	if at.x < QUAYS_END and LucernePlan.distance_to_town(at) < radius + QUAY_ROOM:
		return true
	for line: PackedVector2Array in _built_lines:
		for i: int in line.size() - 1:
			if at.distance_to(Geometry2D.get_closest_point_to_segment(at, line[i], line[i + 1])) < radius + 3.0:
				return true
	for building: Array in FieldsPlan.BUILDINGS:
		var room: float = radius + maxf(building[3], building[4]) * 0.7 + 1.5
		if at.distance_squared_to(building[1]) < room * room:
			return true
	for site: Array in LucernePlan.SITES:
		if at.distance_squared_to(site[2]) < (radius + 6.0) * (radius + 6.0):
			return true
	return false


## Moss grows in the shade and near water, lichen where sun and wind reach.
func _dress(rock: Rock, n: Vector3) -> void:
	var height: float = rock.place.origin.y
	var forest: float = _forest
	var damp: float = _damp
	# North is -z.
	var shady: float = clampf(-n.z * 1.6, -0.35, 0.35)
	var alpine: float = _shape.stony_at(height + 35.0)
	var moss: float = 0.16 + 0.66 * forest + 0.30 * damp + shady + _rng.randf_range(-0.22, 0.26)
	rock.moss = clampf(moss * (1.0 - alpine), 0.0, 1.0)
	rock.lichen = clampf(0.45 + 0.4 * alpine - 0.5 * forest - 0.4 * damp + _rng.randf_range(-0.2, 0.2), 0.0, 1.0)
