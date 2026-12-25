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
## South of this line, Swiss coordinates, larches grow by themselves. A rough guess.
const INNER_ALPS: float = 180000.0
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
var land: SwissLand = SwissLand.shared()
## Finer heights for this place, or null. The place sets them before _prepare().
var fine: FineLand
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
var _woods: Image
## Pieces of the rivers here, for the sound of water; found when first asked for.
var _flowing: Array[PackedFloat32Array] = []


func _init() -> void:
	_woods = NoiseTextures.soft_image().duplicate()
	_woods.convert(Image.FORMAT_RF)
	_woods.resize(WOOD_PIXELS, WOOD_PIXELS, Image.INTERPOLATE_TRILINEAR)


## A place first sets `zero` and then calls this.
func _prepare() -> void:
	shores = ShoreMap.new(land, zero)
	trails = RoadWays.new(self)


func to_swiss(x: float, z: float) -> Vector2:
	return Vector2(zero.x + x, zero.y - z)


func from_swiss(at: Vector2) -> Vector2:
	return Vector2(at.x - zero.x, zero.y - at.y)


## Height of the ground as measured, over y = 0.
func measured_at(x: float, z: float) -> float:
	var at := to_swiss(x, z)
	var height: float = land.smooth_height_at(at.x, at.y)
	return (height if fine == null else fine.laid_over(height, at.x, at.y)) - SEA_LEVEL_OF_ZERO


func compute_height(x: float, z: float) -> float:
	var edge: float = maxf(absf(x), absf(z))
	if edge > HALF + 1500.0:
		return land.height_at(zero.x + x, zero.y - z) - SEA_LEVEL_OF_ZERO
	var height: float = land.smooth_height_at(zero.x + x, zero.y - z) - SEA_LEVEL_OF_ZERO
	if edge > HALF:
		return height
	var near: float = height if fine == null else fine.laid_over(height + SEA_LEVEL_OF_ZERO, zero.x + x, zero.y - z) - SEA_LEVEL_OF_ZERO
	var far: float = height - FAR_BED * smoothstep(0.0, -30.0, shores.lake_distance(x, z)) if shores.has_lake else height
	return lerpf(far, _with_water(x, z, near + detail_at(x, z, near)), smoothstep(HALF, HALF - RIM, edge))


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
		level = maxf(level, river.y - maxf(river.x - shores.gravel_width(x, z, river.w) - 4.0, 0.0) * 0.6)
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
	return maxf(Vector2(x, z).distance_to(hut) - 4.2, 0.0) if hut != Vector2.INF else 1000.0


func footprints() -> Array[Array]:
	var found: Array[Array] = super()
	if hut != Vector2.INF:
		found.append([hut, Vector2(7, 6), deg_to_rad(hut_turn_deg)])
	return found


func _make_trodden_image() -> Image:
	return Trodden.new().paint(ways, building_distance, Rect2(hut - Vector2(12, 12), Vector2(24, 24)) if hut != Vector2.INF else Rect2())


## Woods as far_land.gdshader paints them, 0-1.
func wood_at(x: float, z: float, height: float) -> float:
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


## Bare rock and earth where a patch of this year says so, 0-1.
func bare_at(x: float, z: float) -> float:
	return smoothstep(-0.50, -0.92, land.cover_at(zero.x + x, zero.y - z)) if land.has_cover else 0.0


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
	var a: float = lerpf(_woods.get_pixel(posmod(ix, WOOD_PIXELS), posmod(iy, WOOD_PIXELS)).r, _woods.get_pixel(posmod(ix + 1, WOOD_PIXELS), posmod(iy, WOOD_PIXELS)).r, x - ix)
	var b: float = lerpf(_woods.get_pixel(posmod(ix, WOOD_PIXELS), posmod(iy + 1, WOOD_PIXELS)).r, _woods.get_pixel(posmod(ix + 1, WOOD_PIXELS), posmod(iy + 1, WOOD_PIXELS)).r, x - ix)
	return lerpf(a, b, y - iy)


## Outside the square: no lake here, nor at the next measured points?
func is_dry_far(x: float, z: float) -> bool:
	var at: Vector2 = to_swiss(x, z)
	for off: Vector2 in [Vector2(-12.0, -12.0), Vector2(12.0, -12.0), Vector2(-12.0, 12.0), Vector2(12.0, 12.0)]:
		if land.is_lake(at.x + off.x, at.y + off.y):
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
