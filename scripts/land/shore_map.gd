class_name ShoreMap
extends RefCounted
## Lakes and rivers around one place, in its own metres: how far it is to the
## water and how high its surface lies. The lakes come from marks 25 metres
## apart; here they get smooth, slightly winding shores. All other lakes and ponds have their measured
## shores, see StandingWater; but not inside a modelled place, whose ground knows nothing of them.

const REACH: float = 750.0        ## half the side of the square that is worked out
const STEP: float = SwissLand.MIDDLE_STEP
const FAR: float = 100000.0
const SMOOTH_WITHIN: float = 230.0  ## further from the shore steps of 25 metres do no harm
const CELL: float = 24.0          ## river pieces are sorted into cells of this size
## The bars of gravel come and go along a river, so much finer than the pattern.
const WINDING: float = 0.8
const GRAVEL_SHARE: float = 2.0    ## widest gravel bar, as a share of half the river
const GRAVEL_MOST: float = 15.0
const RIVER_REACH: float = 40.0   ## metres beside a river that still ask for it

var has_lake: bool = false
var rivers: Array[Rivers] = []
## Where a road crosses, there is no gravel: the bridge reaches from bank to bank.
var narrows := PackedVector2Array()

var _corner := Vector2.ZERO       ## first value, in metres of the place
var _side: int = 0
var _distances := PackedFloat32Array()
var _levels := PackedFloat32Array()
## Cell -> pieces: from x, z, to x, z; half width, level and depth at both ends.
var _pieces: Dictionary[Vector2i, Array] = {}
var _winding := FastNoiseLite.new()
var _winds: float = 5.0           ## metres; 0 = every shore here is measured


## known: the measured heights every 2 m, if the land stands on them: then the rivers do too, but not inside
## the squares of modelled places, see ModelledSquares.
## streams: also those of StreamNet.
func _init(land: SwissLand, zero: Vector2, known: TrueHeights = null, modelled := PackedVector3Array(), streams: bool = false) -> void:
	_winding.seed = 434
	_winding.frequency = 0.014
	_winding.offset = Vector3(zero.x - 660000.0, 200000.0 - zero.y, 0.0)
	_find_lakes(land, zero, modelled)
	for river: Rivers in land.rivers:
		if river.box.grow(REACH).has_point(zero):
			_sort_in(river if known == null else river.laid_on(known, Rect2(zero, Vector2.ZERO).grow(REACH + CELL), zero, modelled), zero)
	if streams:
		var ground: Callable = func(east: float, north: float) -> float: return known.height_at(east, north) if known != null and known.has(east, north) else land.smooth_height_at(east, north)
		for stream: Rivers in StreamNet.rivers_in(Rect2(zero, Vector2.ZERO).grow(REACH + CELL), ground):
			_sort_in(stream, zero)


## Metres to the shore of the nearest lake, negative on the water.
func lake_distance(x: float, z: float) -> float:
	if not has_lake:
		return FAR
	var column: float = clampf((x - _corner.x) / STEP, 1.0, _side - 2.001)
	var row: float = clampf((z - _corner.y) / STEP, 1.0, _side - 2.001)
	var i: int = int(column)
	var j: int = int(row)
	if absf(_distances[j * _side + i]) > SMOOTH_WITHIN:
		return _distances[j * _side + i]
	var across: PackedFloat32Array = _spline(column - i) if _winds > 0.0 else _through(column - i)
	var down: PackedFloat32Array = _spline(row - j) if _winds > 0.0 else _through(row - j)
	var sum: float = 0.0
	for k: int in 4:
		var at: int = (j + k - 1) * _side + i - 1
		sum += down[k] * (across[0] * _distances[at] + across[1] * _distances[at + 1] + across[2] * _distances[at + 2] + across[3] * _distances[at + 3])
	return sum + _winding.get_noise_2d(x, z) * _winds if absf(sum) < 60.0 else sum


func lake_level(x: float, z: float) -> float:
	var column: int = clampi(roundi((x - _corner.x) / STEP), 0, _side - 1)
	var row: int = clampi(roundi((z - _corner.y) / STEP), 0, _side - 1)
	return _levels[row * _side + column] if has_lake else -FAR


## For the look of the water, see ShoreWater: direction in red and green, blue 1 = lake,
## alpha = white water.
func flow_at(_at: Vector2) -> Color:
	return Color(0.0, 0.5, 1.0, 0.0)


## x = metres to the bank of the nearest river, negative on the water,
## y = height of its surface, z = its depth, w = half its width.
func river_at(x: float, z: float) -> Vector4:
	var best := Vector4(FAR, -FAR, 0.0, 1.0)
	var here := Vector2(x, z)
	for piece: PackedFloat32Array in _pieces.get(Vector2i((here / CELL).floor()), []):
		var from := Vector2(piece[0], piece[1])
		var along: Vector2 = Vector2(piece[2], piece[3]) - from
		var t: float = clampf((here - from).dot(along) / along.length_squared(), 0.0, 1.0)
		var half: float = lerpf(piece[4], piece[5], t)
		var away: float = here.distance_to(from + along * t) - half
		if away < best.x:
			best = Vector4(away, lerpf(piece[6], piece[7], t), lerpf(piece[8], piece[9], t), half)
	return best


## Pieces of all rivers within the place: middle x, z, direction x, z, half
## width, fall per metre.
func stretches() -> Array[PackedFloat32Array]:
	var found: Array[PackedFloat32Array] = []
	var known: Dictionary[Vector2, bool] = {}
	for cell: Vector2i in _pieces:
		for piece: PackedFloat32Array in _pieces[cell]:
			var from := Vector2(piece[0], piece[1])
			var to := Vector2(piece[2], piece[3])
			var middle: Vector2 = (from + to) * 0.5
			var length: float = from.distance_to(to)
			if known.has(from) or length < 0.1 or maxf(absf(middle.x), absf(middle.y)) > TerrainShape.HALF:
				continue
			known[from] = true
			var along: Vector2 = (to - from) / length
			found.append(PackedFloat32Array([middle.x, middle.y, along.x, along.y, (piece[4] + piece[5]) * 0.5, (piece[6] - piece[7]) / length]))
	return found


## Height of the river surface at a point in or close to it.
func level_near(x: float, z: float) -> float:
	return river_at(x, z).y


## Where the nearest river flows to.
func current_at(x: float, z: float) -> Vector2:
	var here := Vector2(x, z)
	var best: float = FAR
	var flows := Vector2.UP
	for piece: PackedFloat32Array in _pieces.get(Vector2i((here / CELL).floor()), []):
		var from := Vector2(piece[0], piece[1])
		var to := Vector2(piece[2], piece[3])
		var away: float = here.distance_squared_to(Geometry2D.get_closest_point_to_segment(here, from, to))
		if away < best:
			best = away
			flows = (to - from).normalized()
	return flows


## Metres of flat gravel between the water and the bank, here on this side.
## Rivers before the dams had wide bars, mostly where the current was slow.
func gravel_width(x: float, z: float, half: float) -> float:
	var room: float = 1.0
	for narrow: Vector2 in narrows:
		room = minf(room, smoothstep(10.0, 26.0, narrow.distance_to(Vector2(x, z))))
	# The pattern adds its own zero in full: what is finer has to leave out the rest of it, or the bars lie elsewhere
	# for every place.
	var rest: Vector3 = _winding.offset * (1.0 - WINDING)
	return room * minf(half * GRAVEL_SHARE, GRAVEL_MOST) * smoothstep(-0.12, 0.34, _winding.get_noise_2d(x * WINDING + 900.0 - rest.x, z * WINDING - rest.y))


func _spline(t: float) -> PackedFloat32Array:
	var back: float = 1.0 - t
	return PackedFloat32Array([back * back * back / 6.0, (3.0 * t * t * t - 6.0 * t * t + 4.0) / 6.0, (3.0 * back * back * back - 6.0 * back * back + 4.0) / 6.0, t * t * t / 6.0])


## The same through the values themselves: the round one would dry up a small pond.
func _through(t: float) -> PackedFloat32Array:
	return PackedFloat32Array([((2.0 - t) * t - 1.0) * t * 0.5, ((3.0 * t - 5.0) * t * t + 2.0) * 0.5, ((4.0 - 3.0 * t) * t + 1.0) * t * 0.5, (t - 1.0) * t * t * 0.5])


## Does SwissLand itself mark a lake here? If not, the net is laid on the points of the measured shores.
func _has_marks(land: SwissLand, east: float, north: float) -> bool:
	for row: int in _side:
		for column: int in _side:
			if land.is_lake(east + column * STEP, north - row * STEP):
				return true
	return false


func _find_lakes(land: SwissLand, zero: Vector2, modelled: PackedVector3Array) -> void:
	# The first point of the stored net inside the square.
	var east: float = land.corner.x + ceilf((zero.x - REACH - land.corner.x) / STEP) * STEP
	var north: float = land.corner.y - ceilf((land.corner.y - zero.y - REACH) / STEP) * STEP
	_side = int(REACH * 2.0 / STEP)
	if not _has_marks(land, east, north):
		east = TrueHeights.CORNER.x + (floorf((zero.x - REACH - TrueHeights.CORNER.x) / STEP) + 0.5) * STEP
		north = TrueHeights.CORNER.y - (floorf((TrueHeights.CORNER.y - zero.y - REACH) / STEP) + 0.5) * STEP
	_corner = Vector2(east - zero.x, zero.y - north)
	var wet := PackedByteArray()
	wet.resize(_side * _side)
	var measured: PackedByteArray = wet.duplicate()
	for row: int in _side:
		for column: int in _side:
			var at := Vector2(east + column * STEP, north - row * STEP)
			if land.is_lake(at.x, at.y):
				wet[row * _side + column] = 1
			elif StandingWater.metres_at(at.x, at.y) > 0.0 and ModelledSquares.free_share(modelled, at.x - zero.x, zero.y - at.y) > 0.0:
				wet[row * _side + column] = 1
				measured[row * _side + column] = 1
	has_lake = wet.has(1)
	if not has_lake:
		return
	if wet == measured:
		_winds = 0.0
	_distances.resize(wet.size())
	_levels.resize(wet.size())
	var to_water: PackedInt32Array = _nearest_rows(wet, 1)
	var to_land: PackedInt32Array = _nearest_rows(wet, 0)
	for row: int in _side:
		for column: int in _side:
			var i: int = row * _side + column
			var nearest: Vector3i = _nearest(to_land if wet[i] else to_water, column, row)
			var away: float = (sqrt(float(nearest.z)) - 0.5) * STEP
			_distances[i] = -away if wet[i] else away
			var water := Vector2i(column, row) if wet[i] else Vector2i(nearest.x, nearest.y)
			var there := Vector2(east + water.x * STEP, north - water.y * STEP)
			if measured[water.y * _side + water.x] == 0:
				_levels[i] = land.height_at(there.x, there.y) - TrueShape.SEA_LEVEL_OF_ZERO
				continue
			_levels[i] = land.water_level_at(there.x, there.y) - TrueShape.SEA_LEVEL_OF_ZERO
			var metres: float = StandingWater.metres_at(east + column * STEP, north - row * STEP)
			if absf(metres) < 60.0:
				_distances[i] = -metres


## For every point the row of the nearest point of this kind in its column.
func _nearest_rows(wet: PackedByteArray, kind: int) -> PackedInt32Array:
	var rows := PackedInt32Array()
	rows.resize(wet.size())
	for column: int in _side:
		var last: int = -100000
		for row: int in _side:
			last = row if wet[row * _side + column] == kind else last
			rows[row * _side + column] = last
		last = 100000
		for row: int in range(_side - 1, -1, -1):
			var i: int = row * _side + column
			last = row if wet[i] == kind else last
			if absi(last - row) < absi(rows[i] - row):
				rows[i] = last
	return rows


## Column and row of the nearest point, and the square of its distance.
func _nearest(rows: PackedInt32Array, column: int, row: int) -> Vector3i:
	var best := Vector3i(column, row, _side * _side * 2)
	for other: int in _side:
		var down: int = rows[row * _side + other] - row
		if absi(down) > _side:
			continue
		var square: int = (other - column) * (other - column) + down * down
		if square < best.z:
			best = Vector3i(other, row + down, square)
	return best


func _sort_in(river: Rivers, zero: Vector2) -> void:
	var square := Rect2(-Vector2.ONE * REACH, Vector2.ONE * REACH * 2.0)
	var used: bool = false
	for i: int in river.points.size() - 1:
		var from := Vector2(river.points[i].x - zero.x, zero.y - river.points[i].y)
		var to := Vector2(river.points[i + 1].x - zero.x, zero.y - river.points[i + 1].y)
		var around: Rect2 = Rect2(from, Vector2.ZERO).expand(to).grow(maxf(river.widths[i], river.widths[i + 1]) * 0.5 + RIVER_REACH)
		if not square.intersects(around) or from.distance_squared_to(to) < 0.01:
			continue
		used = true
		var piece := PackedFloat32Array([from.x, from.y, to.x, to.y, river.widths[i] * 0.5, river.widths[i + 1] * 0.5,
					river.levels[i] - TrueShape.SEA_LEVEL_OF_ZERO, river.levels[i + 1] - TrueShape.SEA_LEVEL_OF_ZERO, river.depths[i], river.depths[i + 1]])
		var first := Vector2i((around.position / CELL).floor())
		var last := Vector2i((around.end / CELL).floor())
		for row: int in range(first.y, last.y + 1):
			for column: int in range(first.x, last.x + 1):
				var cell := Vector2i(column, row)
				if not _pieces.has(cell):
					_pieces[cell] = []
				_pieces[cell].append(piece)
	if used:
		rivers.append(river)
