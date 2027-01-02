class_name TrueShape
extends TerrainShape
## A place on the one big map: real land in its true size. x = 0, z = 0 lies on
## `zero`, a point in Swiss coordinates; y = 0 is the level of Lake Lucerne
## everywhere, so weather and climate are the same on the whole map.

const SEA_LEVEL_OF_ZERO: float = 434.0
## The climate of the game was made for mountains at 1:5 and a bit; this turns
## true metres into its heights. The tree line stands at 1700-1800 m.
const CLIMATE_SHARE: float = 0.30
## The earth is round; light bends a little after it. Metres per square metre.
const DROP: float = 0.87 / (2.0 * 6371000.0)
## Within so many metres of its border the land of the place becomes exactly the far land.
const RIM: float = 70.0
## Inside this many metres from its border the place becomes the land around it, in colour and in trees.
const MELT: float = 170.0
const RAGGED: float = 6.0             ## how far the band winds in and out
## A river keeps its bed until so close to the border, or it would end in a meadow.
const RIVER_RIM: float = 15.0
const RIVER_BANK: float = 12.0
## The finest net of FarLand, and the level of TrueHeights it draws.
const NET_CELL: float = 8.0
const NET_LEVEL: int = 2
## So far around a place trees, huts and paths are put on the measured heights, metres.
const AROUND: float = 1500.0
## Where every 2 m are measured, only so much is left to invent between the points.
const KNOWN_DETAIL: float = 0.25
## South of this line, Swiss coordinates, larches grow by themselves. A rough guess.
const INNER_ALPS: float = 180000.0
## The Rhone from Martigny over Sion to Brig: the driest land of the country. Drawn from memory, a guess.
const DRY_FROM := Vector2(572000.0, 106000.0)
const DRY_BEND := Vector2(594000.0, 120000.0)
const DRY_TO := Vector2(642000.0, 129500.0)
## Where woods end, in heights of the game's climate. Inside the Alps they climb higher.
const WOODS_END: float = 385.0
const WOOD_PIXELS: int = 64
## Lakes near by: how fast the bed falls, and how deep it gets.
const BED_FALL: float = 0.14
const LAKE_DEPTH: float = 16.0
## A drawn bank leads from a river to the measured ground over so many metres.
const BANK_REACH: float = 14.0
## The same on fine heights, which know the banks themselves.
const FINE_BANK_REACH: float = 3.5
## The lakes of far_land.gdshader are only 7 m deep (LAKE_BED). The border lies a
## little higher, or one looks through holes between the two grounds.
const FAR_BED: float = 6.4
const BEACH_RISE: float = 0.06
const GRAVEL_RISE: float = 0.035

## Swiss coordinates (LV03), metres east and north.
var zero := Vector2.ZERO
var tree_line: float = WOODS_END
## 0 = larches by rule, 1 = the far woods are mostly larch, golden in autumn.
var larches: float = 0.0
## Where old snow lies closed in summer, in heights of the climate; 0 = as in the northern Alps.
var summer_snow: float = 0.0
## Painted lakes above this height of the climate are frozen in winter; as it is: never.
var lakes_freeze_above: float = 1000000.0
var land: SwissLand = _first_land()
## Finer heights for this place, or null. The place sets them before _prepare().
var fine: FineLand
## The measured heights every 2 m, or null: then the coarser ones count.
var known: TrueHeights:
	set(value):
		known = value
		_modelled = ModelledSquares.around(zero) if value != null else PackedVector3Array()
var _modelled := PackedVector3Array()
## On a summit: the herders' hut and the spot with the best view.
var hut := Vector2.INF
var hut_turn_deg: float = 0.0
var lookout := Vector2.ZERO
## Lakes and rivers of the current year around this place.
var shores: ShoreMap
## Small still waters that no map shows: x, height of the surface, z, radius.
## The place sets them before the heights are worked out.
var ponds: Array[Vector4] = []
## Colours of the lakes here, if they differ: names of the uniforms of water.gdshader.
var water_look: Dictionary[StringName, Vector3] = {}
## The soft noise as plain numbers: every tree asks for it several times.
var _woods: PackedFloat32Array
## Pieces of the rivers here, for the sound of water; found when first asked for.
var _flowing: Array[PackedFloat32Array] = []


func _init() -> void:
	var noise: Image = NoiseTextures.soft_image().duplicate()
	noise.convert(Image.FORMAT_RF)
	noise.resize(WOOD_PIXELS, WOOD_PIXELS, Image.INTERPOLATE_TRILINEAR)
	noise.clear_mipmaps()
	_woods = noise.get_data().to_float32_array()


## The land of the place that is being made.
func _first_land() -> SwissLand:
	return SwissLand.shared()


## A place first sets `zero` and then calls this.
func _prepare() -> void:
	_know_around()
	shores = ShoreMap.new(land, zero, known, _modelled, has_streams())
	trails = RoadWays.new(self)


## Do the small streams of the map run here too? A modelled place has laid its own.
func has_streams() -> bool:
	return false


## The place keeps the heights it was modelled on, the land around it goes over to the measured ones. Those that
## the net shows are fetched now, so that nobody on the main thread plants a tree on coarser ones because these are
## not there yet, see TrueHeights.height_if_there(). For whoever has a _prepare() of its own.
func _know_around() -> void:
	if known == null:
		known = TrueHeights.shared()
	if known == null:
		return
	var reach: float = HALF + AROUND
	var first: Vector3i = TrueHeights.tile_at(zero.x - reach, zero.y + reach, NET_LEVEL)
	var last: Vector3i = TrueHeights.tile_at(zero.x + reach, zero.y - reach, NET_LEVEL)
	for y: int in range(mini(first.y, last.y), maxi(first.y, last.y) + 1):
		for x: int in range(first.x, last.x + 1):
			known.raster(known.at_least(Vector3i(x, y, NET_LEVEL)))


func to_swiss(x: float, z: float) -> Vector2:
	return Vector2(zero.x + x, zero.y - z)


func from_swiss(at: Vector2) -> Vector2:
	return Vector2(at.x - zero.x, zero.y - at.y)


## Height of the ground as measured, over y = 0.
func measured_at(x: float, z: float) -> float:
	var at := to_swiss(x, z)
	var height: float = _known_at(x, z, 0.0)
	if is_nan(height):
		height = land.smooth_height_at(at.x, at.y)
	return (height if fine == null else fine.laid_over(height, at.x, at.y)) - SEA_LEVEL_OF_ZERO


## Metres above the sea every 2 m, further out every 4 to 64 m; NAN where nothing is measured.
## Nobody on the main thread waits for the disk because of land outside the place.
func _known_at(x: float, z: float, edge: float, level: int = -1) -> float:
	if known == null:
		return NAN
	var share: float = ModelledSquares.free_share(_modelled, x, z)
	if share <= 0.0:
		return NAN
	var found: float
	if edge > HALF and OS.get_thread_caller_id() == OS.get_main_thread_id():
		found = known.height_if_there(zero.x + x, zero.y - z)
	else:
		if level < 0:
			level = clampi(floori(log(maxf(edge, 1.0) / 1000.0) / log(2.0)), 0, TrueHeights.LEVELS - 1)
		found = known.height_at(zero.x + x, zero.y - z, level)
	return found if share >= 1.0 else lerpf(land.smooth_height_at(zero.x + x, zero.y - z), found, share)


## As the finest net of the far land draws it: straight between points NET_CELL apart. So both meet at the border.
func _on_net(x: float, z: float) -> float:
	var at := Vector2(x, z) / NET_CELL
	var low: Vector2 = at.floor()
	var share: Vector2 = at - low
	var corners := PackedFloat32Array()
	for corner: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN, Vector2.ONE]:
		var point: Vector2 = (low + corner) * NET_CELL
		var height: float = _known_at(point.x, point.y, 0.0, NET_LEVEL)
		corners.append(height if not is_nan(height) else land.smooth_height_at(zero.x + point.x, zero.y - point.y))
	return lerpf(lerpf(corners[0], corners[1], share.x), lerpf(corners[2], corners[3], share.x), share.y)


func compute_height(x: float, z: float) -> float:
	Breath.take()
	var edge: float = maxf(absf(x), absf(z))
	var found: float = _known_at(x, z, edge)
	if not is_nan(found):
		found -= SEA_LEVEL_OF_ZERO
		if edge > HALF:
			return found
		var border: float = 0.0
		if edge > HALF - RIM:
			border = _on_net(x, z) - SEA_LEVEL_OF_ZERO
			if shores.has_lake:
				border -= FAR_BED * smoothstep(0.0, -30.0, shores.lake_distance(x, z))
		return lerpf(border, _with_water(x, z, found + detail_at(x, z, found) * KNOWN_DETAIL), _own_share(x, z, edge))
	if edge > HALF + 1500.0:
		return land.height_at(zero.x + x, zero.y - z) - SEA_LEVEL_OF_ZERO
	var height: float = land.smooth_height_at(zero.x + x, zero.y - z) - SEA_LEVEL_OF_ZERO
	if edge > HALF:
		return height
	var near: float = height if fine == null else fine.laid_over(height + SEA_LEVEL_OF_ZERO, zero.x + x, zero.y - z) - SEA_LEVEL_OF_ZERO
	var far: float = height - FAR_BED * smoothstep(0.0, -30.0, shores.lake_distance(x, z)) if shores.has_lake else height
	return lerpf(far, _with_water(x, z, near + detail_at(x, z, near)), _own_share(x, z, edge))


## 1 = the ground of the place, 0 = at its border, the far land.
func _own_share(x: float, z: float, edge: float) -> float:
	if edge <= HALF - RIM:
		return 1.0
	var rim: float = lerpf(RIVER_RIM, RIM, smoothstep(0.0, RIVER_BANK, shores.river_at(x, z).x))
	return smoothstep(HALF, HALF - rim, edge)


## Beds of lakes and rivers, and the ground beside them.
func _with_water(x: float, z: float, height: float) -> float:
	var shore: float = shores.lake_distance(x, z)
	if shore < 60.0:
		var level: float = shores.lake_level(x, z)
		if shore < 0.0:
			return level - minf(-shore * BED_FALL, LAKE_DEPTH)
		height = maxf(height, level + minf(shore * BEACH_RISE, 0.9))
		height = lerpf(level + shore * BEACH_RISE * 2.0, height, smoothstep(0.0, 14.0, shore))
	var river: Vector4 = shores.river_at(x, z)
	if river.x < 24.0 + ShoreMap.GRAVEL_MOST:
		if river.x < 0.0:
			return river.y - river.z * smoothstep(0.0, river.w * 0.8, -river.x)
		# First a flat bar of gravel, then the bank. Where the fields lie lower than
		# the river, the bank runs out softly.
		var gravel: float = shores.gravel_width(x, z, river.w)
		var bank: float = river.y + minf(river.x, gravel) * GRAVEL_RISE + maxf(river.x - gravel, 0.0) * 0.35
		var lowland: float = maxf(height, lerpf(river.y + 0.5, height, smoothstep(gravel + 12.0, gravel + 24.0, river.x)))
		height = lerpf(bank, lowland, smoothstep(gravel * 0.75, gravel + (BANK_REACH if fine == null else FINE_BANK_REACH), river.x))
	for pond: Vector4 in ponds:
		var away: float = pond_distance(pond, x, z)
		if away < 12.0:
			height = lerpf(pond.y + maxf(away * 0.22, -1.4), height, smoothstep(0.0, 12.0, away))
	return height


## Metres to the shore of a pond, negative on the water. No pond is a circle.
func pond_distance(pond: Vector4, x: float, z: float) -> float:
	var off := Vector2(x - pond.x, z - pond.z)
	var turn: float = off.angle()
	return off.length() - pond.w * (1.0 + 0.20 * sin(turn * 2.0 + pond.x) + 0.10 * sin(turn * 3.0 + pond.z))


## Sinks away from the water, so dry land is dry.
func water_level_at(x: float, z: float) -> float:
	# Without water it lies this far below the ground: a deeper jump would swing
	# back above it when the points between are filled in.
	var level: float = land.height_at(zero.x + x, zero.y - z) - SEA_LEVEL_OF_ZERO - 20.0
	var shore: float = shores.lake_distance(x, z)
	if shore < 60.0:
		level = shores.lake_level(x, z) - maxf(shore - 10.0, 0.0) * 0.5
	var river: Vector4 = shores.river_at(x, z)
	if river.x <= 40.0:
		# In a gorge the ground of the coarse map lies far above the river: there only the river counts.
		var beside: float = river.y - maxf(river.x - shores.gravel_width(x, z, river.w) - 4.0, 0.0) * 0.6
		level = maxf(level, beside) if shore < 60.0 else beside
	for pond: Vector4 in ponds:
		var away: float = pond_distance(pond, x, z)
		if away < 30.0:
			level = maxf(level, pond.y - maxf(away - 5.0, 0.0) * 0.6)
	return level


func running_water_near(at: Vector3) -> Vector4:
	var best := Vector4(at.x, at.y, at.z, 0.0)
	var nearest: float = 200.0
	if _flowing.is_empty():
		_flowing = shores.stretches()
	for piece: PackedFloat32Array in _flowing:
		var away: float = Vector2(at.x - piece[0], at.z - piece[1]).length()
		if away < nearest:
			nearest = away
			best = Vector4(piece[0], shores.level_near(piece[0], piece[1]), piece[1], clampf(0.25 + piece[5] * 12.0, 0.0, 1.0))
	return best


## Ways that lead over water plan with the height of a bridge.
func way_ground(x: float, z: float) -> float:
	var river: Vector4 = shores.river_at(x, z)
	return maxf(height_at(x, z), river.y + RoadWays.CLEAR) if river.x < RoadWays.BRIDGE_HEAD else height_at(x, z)


func may_dig(x: float, z: float, height: float) -> float:
	return smoothstep(0.25, 0.9, height - water_level_at(x, z))


## May a traveller be put down here? A place says no where only outlines stand.
func may_arrive(_x: float, _z: float) -> bool:
	return true


func is_still_water(x: float, z: float) -> bool:
	return shores.lake_distance(x, z) < 1.0


func current_at(x: float, z: float) -> Vector2:
	return shores.current_at(x, z)


## What lies between the measured points, 25 metres apart: bumps and rocks, metres.
func detail_at(x: float, z: float, _height: float) -> float:
	var at: Vector2 = Vector2(x, z) + pattern_zero()
	return _detail.get_noise_2d(at.x, at.y) * lerpf(0.45, 1.3, steep_at(x, z))


## 0 = gentle, 1 = rock face, from the measured heights.
func steep_at(x: float, z: float) -> float:
	return smoothstep(18.0, 36.0, _rise(x, z))


func _rise(x: float, z: float) -> float:
	if fine != null:
		return absf(measured_at(x + 14.0, z) - measured_at(x - 14.0, z)) + absf(measured_at(x, z + 14.0) - measured_at(x, z - 14.0))
	var at := to_swiss(x, z)
	return absf(land.height_at(at.x + 14.0, at.y) - land.height_at(at.x - 14.0, at.y)) \
			+ absf(land.height_at(at.x, at.y + 14.0) - land.height_at(at.x, at.y - 14.0))


## A level place for the hut.
func _level_hut() -> void:
	var level: float = height_at(hut.x, hut.y)
	for iz: int in range(-12, 13):
		for ix: int in range(-12, 13):
			var at: Vector2 = hut.round() + Vector2(ix, iz)
			var i: int = int(at.y + HALF) * RES + int(at.x + HALF)
			heights[i] = lerpf(level, heights[i], smoothstep(4.0, 11.0, at.distance_to(hut)))


func _lay_path(points: PackedVector2Array, half_width: float) -> void:
	var way := GradedWay.new(points, GradedWay.Kind.FOOT, half_width)
	WayGrader.new(self).grade(way)
	ways.append(way)


func building_distance(x: float, z: float) -> float:
	var real: float = real_distance(x, z)
	return minf(real, maxf(Vector2(x, z).distance_to(hut) - 4.2, 0.0)) if hut != Vector2.INF else real


## Metres to the wall of a house that really stands there today, see RealHouses.
func real_distance(x: float, z: float) -> float:
	return RealHouses.distance_at(zero.x + x, zero.y - z) if RealHouses.stand() else RealHouses.FAR


func footprints() -> Array[Array]:
	var found: Array[Array] = super()
	if hut != Vector2.INF:
		found.append([hut, Vector2(7, 6), deg_to_rad(hut_turn_deg)])
	return found


func _make_trodden_image() -> Image:
	return Trodden.new().paint(ways, building_distance, Rect2(hut - Vector2(12, 12), Vector2(24, 24)) if hut != Vector2.INF else Rect2())


## How much the land around a place counts here, 0-1: 1 at its border and beyond, 0 from `MELT` metres inside.
## In between a wide ragged band, the same as border_melt() in terrain.gdshader.
func outside_share(x: float, z: float) -> float:
	var inside: float = (half - maxf(absf(x), absf(z))) / MELT
	if inside <= 0.0 or inside >= 1.0:
		return 1.0 if inside <= 0.0 else 0.0
	var at: Vector2 = Vector2(x, z) + pattern_zero()
	var ragged: float = _read(at * 0.0031 + Vector2(0.31, 0.31)) * 0.55 + _read(at * 0.013) * 0.45 - 0.5
	return 1.0 - smoothstep(0.25, 0.75, inside + ragged * RAGGED * inside * (1.0 - inside))


## Woods beyond the place, as far_land.gdshader paints them: where the maps have them, else by rule.
func wood_outside(x: float, z: float, height: float) -> float:
	var mapped: float = mapped_wood(x, z, height)
	return ruled_wood(x, z, height) if is_nan(mapped) else mapped


## The woods a place has by its own rule go over into those around it before its border.
func melted(x: float, z: float, height: float, own: float) -> float:
	var share: float = outside_share(x, z)
	return own if share <= 0.0 else lerpf(own, wood_outside(x, z, height), share)


## Woods, 0-1: inside a place by rule, unless it changes them, and beyond it by the maps.
func wood_at(x: float, z: float, height: float) -> float:
	return melted(x, z, height, ruled_wood(x, z, height) if outside_share(x, z) < 1.0 else 0.0)


## Woods by height and slope alone, where no map is known.
func ruled_wood(x: float, z: float, height: float) -> float:
	var at: Vector2 = Vector2(x, z) + pattern_zero()
	var broad: float = _read(at * 0.00062) * 0.55 + _read(Vector2(at.y, -at.x) * 0.00023 + Vector2(0.3, 0.3)) * 0.45
	var steep: float = smoothstep(0.12, 0.60, _rise(x, z) / 38.0)
	var wood: float = (broad - 0.5) * 2.0 + (_read(at * 0.0031 + Vector2(0.31, 0.31)) - 0.5) * 0.7 + lerpf(-0.06, 0.26, steep)
	var climate: float = height * CLIMATE_SHARE
	var grown: float = smoothstep(-0.03, 0.07, wood) * (1.0 - smoothstep(-0.25, 0.10, (climate - tree_line) / 130.0 - wood * 0.4))
	if not land.has_cover:
		return grown
	var cover: float = land.cover_at(zero.x + x, zero.y - z)
	return maxf(grown * smoothstep(-0.42, -0.10, cover), smoothstep(0.1, 0.8, cover))


## Woods where the maps have them, with the wandering edge of cover_map.gdshaderinc; NAN off the maps.
## For land nobody has modelled: from the air (StreamShape) and on the ground (OpenShape) alike,
## or the trees would change when one lands.
func mapped_wood(x: float, z: float, height: float) -> float:
	if not _is_mapped(x, z):
		return NAN
	var at: Vector2 = Vector2(x, z) + pattern_zero()
	var off: Vector2 = _wander(at)
	var there := Vector2(zero.x + x + off.x, zero.y - z - off.y)
	var wood: float = loosened(CoverMap.share_at(there.x, there.y, CoverMap.Kind.WOOD), at, there, height * CLIMATE_SHARE < tree_line)
	if not land.has_cover:
		return wood
	var cover: float = land.cover_at(zero.x + x, zero.y - z)
	return maxf(wood * smoothstep(-0.42, -0.10, cover), smoothstep(0.1, 0.8, cover))


## The wood of a map is one closed area. Clearings in it, small groups of trees on the open land around it;
## as loosened() in cover_map.gdshaderinc. there: the spot on the map. bears: below the line of the trees.
func loosened(share: float, at: Vector2, there: Vector2, bears: bool) -> float:
	var medium: float = _read(at * 0.013)
	var groups: float = _read(Vector2(at.x * 0.8 + at.y * 0.6, at.y * 0.8 - at.x * 0.6) * 0.0019 + Vector2(0.67, 0.21)) * 0.8 + medium * 0.2
	var wood: float = smoothstep(0.16, 0.78, share + (medium - 0.5) * 0.5) * (1.0 - 0.85 * smoothstep(0.68, 0.78, groups))
	if not bears or groups >= 0.33 or wood >= 0.75 or not CoverMap.kind_at(there.x, there.y) in [CoverMap.Kind.OPEN, CoverMap.Kind.WOOD, CoverMap.Kind.BOG, CoverMap.Kind.ORCHARD]:
		return wood
	return maxf(wood, 0.75 * smoothstep(0.33, 0.28, groups))


## How far the edges of the maps wander here, as cover_wander() in cover_map.gdshaderinc.
func _wander(at: Vector2) -> Vector2:
	return Vector2(_read(at * 0.0031 + Vector2(0.31, 0.31)) - 0.5, _read(Vector2(at.y, at.x) * 0.0047 + Vector2(0.77, 0.77)) - 0.5) * CoverMap.WANDER \
			+ Vector2(_read(at * 0.0021 + Vector2(0.13, 0.57)) - 0.5, _read(Vector2(at.y, at.x) * 0.0024 + Vector2(0.41, 0.29)) - 0.5) * CoverMap.FRAY


func _is_mapped(x: float, z: float) -> bool:
	return CoverMap.is_wanted and CoverMap.has(zero.x + x, zero.y - z)


## How the measured land falls, metres per metre to the east and to the south; the same from the air and on the ground.
func _fall(x: float, z: float) -> Vector2:
	const REACH: float = 14.0
	var at: Vector2 = to_swiss(x, z)
	return Vector2(land.height_at(at.x - REACH, at.y) - land.height_at(at.x + REACH, at.y), land.height_at(at.x, at.y + REACH) - land.height_at(at.x, at.y - REACH)) / (2.0 * REACH)


const BARE_KINDS: int = 1 << CoverMap.Kind.ROCK | 1 << CoverMap.Kind.SCREE | 1 << CoverMap.Kind.ICE


## Rock, rubble and ice of the maps, 0-1, about as mountain_ground.gdshaderinc: bare but for gentle ledges below the snow.
func mapped_bare(x: float, z: float) -> float:
	if not _is_mapped(x, z):
		return 0.0
	var at: Vector2 = Vector2(x, z) + pattern_zero()
	var off: Vector2 = _wander(at)
	var share: float = CoverMap.share_of(zero.x + x + off.x, zero.y - z - off.y, BARE_KINDS)
	if share <= 0.0:
		return 0.0
	var medium: float = _read(at * 0.013)
	var border: float = (_read(at * 0.0031 + Vector2(0.31, 0.31)) - 0.5) * 0.7 + (_read(Vector2(at.y, at.x) * 0.0067 + Vector2(0.23, 0.23)) - 0.5) * 0.6
	var line: float = (land.height_at(zero.x + x, zero.y - z) - SEA_LEVEL_OF_ZERO) * CLIMATE_SHARE - tree_line + (medium - 0.5) * 120.0
	var ledge: float = (1.0 - smoothstep(0.02, 0.12, _fall(x, z).length() * 0.5)) * (1.0 - smoothstep(-40.0, 230.0, line))
	return smoothstep(0.38, 0.58, share + border * (1.0 - absf(share * 2.0 - 1.0))) * (1.0 - ledge * 0.75)


## For land nobody has modelled, see OpenShape.
func kind_of_map(x: float, z: float) -> int:
	if not _is_mapped(x, z):
		return -1
	var off: Vector2 = _wander(Vector2(x, z) + pattern_zero())
	return CoverMap.kind_at(zero.x + x + off.x, zero.y - z - off.y)


func mapped_bog(x: float, z: float) -> float:
	if not _is_mapped(x, z):
		return 0.0
	var off: Vector2 = _wander(Vector2(x, z) + pattern_zero())
	return smoothstep(0.35, 0.65, CoverMap.share_at(zero.x + x + off.x, zero.y - z - off.y, CoverMap.Kind.BOG))


## Sunny slopes above the Rhone between Martigny and Brig, as dry_valley() in cover_map.gdshaderinc.
func mapped_dry(x: float, z: float) -> float:
	var at: Vector2 = to_swiss(x, z)
	var middle: Vector2 = Geometry2D.get_closest_point_to_segment(at, DRY_FROM, DRY_BEND)
	var other: Vector2 = Geometry2D.get_closest_point_to_segment(at, DRY_BEND, DRY_TO)
	var valley: float = smoothstep(9000.0, 6000.0, minf(at.distance_to(middle), at.distance_to(other)))
	if valley <= 0.0:
		return 0.0
	return valley * smoothstep(0.05, 0.35, _fall(x, z).y) * smoothstep(1650.0, 1250.0, land.height_at(at.x, at.y))


## Bare rock and earth where a patch of this year says so, 0-1.
func bare_at(x: float, z: float) -> float:
	var share: float = outside_share(x, z)
	var mapped: float = mapped_bare(x, z) * share if share > 0.0 else 0.0
	return maxf(mapped, smoothstep(-0.50, -0.92, land.cover_at(zero.x + x, zero.y - z)) if land.has_cover else 0.0)


## Nothing takes root in the rubble of the first years.
func is_free(x: float, z: float, margin: float) -> bool:
	return super(x, z, margin) and bare_at(x, z) < 0.6



## As the beeches of far_land.gdshader.
func leaf_wood_at(x: float, z: float, height: float) -> float:
	var at: Vector2 = Vector2(x, z) + pattern_zero()
	var vast: float = _read(at * 0.00062) * 0.55 + _read(Vector2(at.y, -at.x) * 0.00023 + Vector2(0.3, 0.3)) * 0.45
	var broad: float = _read(at * 0.0031 + Vector2(0.31, 0.31))
	return smoothstep(0.30, 0.62, broad * 0.6 + vast * 0.2 + _read(at * 0.013) * 0.2) * smoothstep(290.0, 120.0, height * CLIMATE_SHARE)


func _read(uv: Vector2) -> float:
	var x: float = fposmod(uv.x, 1.0) * WOOD_PIXELS - 0.5
	var y: float = fposmod(uv.y, 1.0) * WOOD_PIXELS - 0.5
	var ix: int = floori(x)
	var iy: int = floori(y)
	var left: int = ix & (WOOD_PIXELS - 1)
	var right: int = (ix + 1) & (WOOD_PIXELS - 1)
	var top: int = (iy & (WOOD_PIXELS - 1)) * WOOD_PIXELS
	var below: int = ((iy + 1) & (WOOD_PIXELS - 1)) * WOOD_PIXELS
	var a: float = lerpf(_woods[top + left], _woods[top + right], x - ix)
	var b: float = lerpf(_woods[below + left], _woods[below + right], x - ix)
	return lerpf(a, b, y - iy)


## margin is rounded: the lakes are marked every 25 metres.
func is_open_water(x: float, z: float, margin: float = 0.0) -> bool:
	if margin > 0.0:
		return not is_dry_far(x, z)
	var at: Vector2 = to_swiss(x, z)
	return land.is_water(at.x, at.y)


## Outside the square: no lake here, nor at the next measured points?
func is_dry_far(x: float, z: float) -> bool:
	var at: Vector2 = to_swiss(x, z)
	for off: Vector2 in [Vector2(-12.0, -12.0), Vector2(12.0, -12.0), Vector2(-12.0, 12.0), Vector2(12.0, 12.0)]:
		if land.is_water(at.x + off.x, at.y + off.y):
			return false
	return true


## Patterns are fixed to the land, not to the zero point.
func pattern_zero() -> Vector2:
	return pattern_of(zero)


static func pattern_of(point: Vector2) -> Vector2:
	return Vector2(point.x - 660000.0, 200000.0 - point.y)


func is_true_size() -> bool:
	return true


func sea_height(height: float) -> float:
	return height + SEA_LEVEL_OF_ZERO


## Rough guess, no map of the rocks: gneiss and granite inside the Alps,
## limestone in their northern chains and in the Jura, mixed stones between.
func lime_at(x: float, z: float) -> float:
	var at: Vector2 = to_swiss(x, z)
	if is_inner_alps(x, z):
		return 0.15
	var chains: float = smoothstep(208000.0, 203000.0, at.y)
	var jura: float = smoothstep(0.0, 6000.0, at.y - 240000.0 - (at.x - 620000.0) * 0.45)
	return lerpf(0.5, 1.0, maxf(chains, jura))


## The same line as INNER_ALPS in far_land.gdshader.
func is_inner_alps(_x: float, z: float) -> bool:
	return zero.y - z < INNER_ALPS


func climate_share() -> float:
	return CLIMATE_SHARE


func view_distance() -> float:
	return 200000.0


func air() -> Dictionary:
	return {share = 0.30, thins_over = 1500.0, sky_distance = 60000.0, blue_from = 2500.0, blue_to = 26000.0,
		# Valley fog lies up to about 850 metres above the sea, as it often does here.
		fog_lift = 370.0, fog_waves = 3.0}


func far_reach() -> float:
	return 65000.0


## Summits and open land have few animals; SettledShape has all.
func has_valley_life() -> bool:
	return false
