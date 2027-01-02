class_name FieldMap
extends RefCounted
## Works out where the fields of a town lie (Lucerne: FieldsPlan) and keeps a map
## of them: which crop grows at a spot and how high the ridge stands there.
## Terrain, forest, grass and crops all ask this class.

const STEP: float = 1.5               ## metres between two points along a strip
const SHORTEST: int = 9               ## strips with fewer points are left out
const RIDGE: float = 0.30             ## height of a ploughed ridge over its furrows
const STEEPEST: float = 0.90          ## ground that is too steep to plough
const WET: float = 2.3                 ## land this low over the lake is left as meadow
const BALK: float = 0.55              ## unploughed grass between some strips
const BARE: float = 0.35              ## metres to bare ground, keeps grass out
const COARSE: int = 8                 ## metres per point of the grid of open land

class Strip:
	var line := PackedVector2Array()
	var half: float
	var crop: FieldsPlan.Crop
	var third: FieldsPlan.Third
	var luck: float
	## Filled by a worker: pairs of pixel and value.
	var painted := PackedInt32Array()

var strips: Array[Strip] = []
## Two bytes per square metre: crop times 20, height of the ridge in 1/400 m.
var pixels := PackedByteArray()
## Numbers of all pixels with a field, some of them twice.
var sown_pixels := PackedInt32Array()

## Side of the map in metres, its middle, and points of the grid of open land.
var pixels_wide: int = int(TerrainShape.SIZE)
var middle_pixel: int = int(TerrainShape.HALF)
var coarse_res: int = ceili(TerrainShape.SIZE / COARSE) + 2
## Ground this low over the lake is left as meadow.
var wet: float = WET
## No field nearer than this to the edge of the land and to the town, metres.
var edge_room: float = 14.0
var town_room: float = 8.0
## Metres to the town: Callable(at: Vector2) -> float.
var town_distance: Callable

var _blocks: Array[Array]
var _buildings: Array[Array]
var _paddocks: Array[Array]
var _shape: TerrainShape
var _open := PackedFloat32Array()
var _taken := PackedByteArray()


## Blocks, buildings and paddocks as in FieldsPlan.
func _init(shape: TerrainShape, blocks: Array[Array], buildings: Array[Array], paddocks: Array[Array], from_town: Callable) -> void:
	_shape = shape
	_blocks = blocks
	_buildings = buildings
	_paddocks = paddocks
	town_distance = from_town
	_clear_land()


## The land is built: do not hold on to it.
func let_go() -> void:
	_shape = null
	town_distance = Callable()


## 1 where fields and farms lie, 0 in the wild land; soft in between.
func openness(x: float, z: float) -> float:
	var gx: float = clampf((x + middle_pixel) / COARSE, 0.0, coarse_res - 1.001)
	var gz: float = clampf((z + middle_pixel) / COARSE, 0.0, coarse_res - 1.001)
	var i: int = int(gz) * coarse_res + int(gx)
	var part: float = gx - floorf(gx)
	return lerpf(lerpf(_open[i], _open[i + 1], part), lerpf(_open[i + coarse_res], _open[i + coarse_res + 1], part), gz - floorf(gz))


func crop_at(x: float, z: float) -> FieldsPlan.Crop:
	@warning_ignore("integer_division")
	return (pixels[(clampi(floori(z) + middle_pixel, 0, pixels_wide - 1) * pixels_wide + clampi(floori(x) + middle_pixel, 0, pixels_wide - 1)) * 2] / 20) as FieldsPlan.Crop


func texture() -> ImageTexture:
	return ImageTexture.create_from_image(Image.create_from_data(pixels_wide, pixels_wide, false, Image.FORMAT_RG8, pixels))


func _clear_land() -> void:
	_open.resize(coarse_res * coarse_res)
	for block: Array in _blocks:
		_open_up(block[0], Vector2(block[2], block[3]) * 0.5 + Vector2(3, 3), deg_to_rad(block[1]))
	for building: Array in _buildings:
		_open_up(building[1], Vector2(13, 13), 0.0)
	for paddock: Array in _paddocks:
		var corners := PackedVector2Array(paddock[0])
		_open_up((corners[0] + corners[2]) * 0.5, Vector2(corners[0].distance_to(corners[1]), corners[1].distance_to(corners[2])) * 0.5, (corners[1] - corners[0]).angle())


func _open_up(middle: Vector2, half: Vector2, angle: float) -> void:
	const SOFT: float = 9.0
	var reach: float = half.length() + SOFT
	for z: int in range(maxi(int((middle.y - reach + middle_pixel) / COARSE), 0), mini(int((middle.y + reach + middle_pixel) / COARSE) + 1, coarse_res - 1) + 1):
		for x: int in range(maxi(int((middle.x - reach + middle_pixel) / COARSE), 0), mini(int((middle.x + reach + middle_pixel) / COARSE) + 1, coarse_res - 1) + 1):
			var away: Vector2 = (Vector2(x * COARSE - middle_pixel, z * COARSE - middle_pixel) - middle).rotated(-angle).abs() - half
			var value: float = 1.0 - smoothstep(0.0, SOFT, away.max(Vector2.ZERO).length())
			_open[z * coarse_res + x] = maxf(_open[z * coarse_res + x], value)


## After the ways are cut: lays strip beside strip and paints the map.
func lay_out() -> void:
	_note_taken()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1352
	for block: Array in _blocks:
		var along: Vector2 = Vector2.from_angle(deg_to_rad(block[1]))
		var across: Vector2 = along.orthogonal()
		var third: FieldsPlan.Third = block[4]
		var plots: bool = third == FieldsPlan.Third.PLOTS
		var wide: Vector2 = FieldsPlan.PLOT_WIDTH if plots else FieldsPlan.STRIP_WIDTH
		var from: float = -float(block[3]) * 0.5
		var last := FieldsPlan.Crop.NONE
		while from < float(block[3]) * 0.5 - wide.x:
			var strip := Strip.new()
			strip.half = rng.randf_range(wide.x, wide.y) * 0.5
			strip.third = third
			strip.luck = rng.randf()
			var sown: Array = FieldsPlan.SOWN[third]
			strip.crop = sown[rng.randi() % sown.size()]
			if strip.crop == last:
				strip.crop = sown[rng.randi() % sown.size()]
			last = strip.crop
			var middle: Vector2 = (block[0] as Vector2) + across * (from + strip.half)
			var long: float = float(block[2]) * rng.randf_range(0.86, 1.05)
			var parts: int = maxi(int(long / STEP), 4)
			var shift: float = rng.randf_range(-3.0, 3.0) if not plots else rng.randf_range(-0.8, 0.8)
			for i: int in parts + 1:
				var t: float = float(i) / parts
				# The plough team begins to turn before the end: a slow S.
				strip.line.append(middle + along * ((t - 0.5) * long + shift) + across * float(block[5]) * (sin(t * TAU) * 0.55 + sin(t * PI) * 0.7))
			strips.append(strip)
			from += strip.half * 2.0 + (BALK if rng.randf() < 0.45 else 0.12) + (0.8 if plots else 0.0)
	pixels.resize(pixels_wide * pixels_wide * 2)
	Ahead.compute(_fit_and_paint, strips.size())
	for strip: Strip in strips:
		_note(strip)
	strips = strips.filter(func(strip: Strip) -> bool: return not strip.line.is_empty())


func _note(strip: Strip) -> void:
	for k: int in range(0, strip.painted.size(), 2):
		pixels[strip.painted[k]] = strip.painted[k + 1] & 255
		pixels[strip.painted[k] + 1] = strip.painted[k + 1] >> 8
		sown_pixels.append(strip.painted[k] >> 1)
	strip.painted.clear()


## The picture of trodden ground without grass on ploughed land.
func without_grass(picture: Image) -> Image:
	var values: PackedByteArray = picture.get_data()
	var side: int = picture.get_width()
	var bare: int = int((1.0 - BARE / Trodden.REACH) * 255.0)
	for spot: int in sown_pixels:
		@warning_ignore("integer_division")
		var first: int = (spot / pixels_wide * side + spot % pixels_wide) * Trodden.PER_METRE * 2
		for i: int in [first, first + 2, first + side * 2, first + side * 2 + 2]:
			values[i] = maxi(values[i], bare)
	return Image.create_from_data(side, side, false, Image.FORMAT_RG8, values)


## One more straight strip, after lay_out(): just this crop just here.
func add_strip(from: Vector2, to: Vector2, half: float, crop: FieldsPlan.Crop) -> void:
	var strip := Strip.new()
	strip.half = half
	strip.crop = crop
	strip.third = FieldsPlan.Third.PLOTS
	strip.luck = 0.5
	var parts: int = maxi(ceili(from.distance_to(to) / STEP), 5)
	for i: int in parts + 1:
		strip.line.append(from.lerp(to, float(i) / parts))
	strips.append(strip)
	_fit_and_paint(strips.size() - 1)
	_note(strip)


## Ways, buildings and fenced yards keep the plough away.
func _note_taken() -> void:
	_taken.resize(pixels_wide * pixels_wide)
	for way: GradedWay in _shape.ways:
		# A point every two metres is enough for such wide circles.
		for i: int in way.line.size():
			_take(way.line[i], way.half + 1.9)
	for building: Array in _buildings:
		_take(building[1], Vector2(building[3], building[4]).length() * 0.5 + 2.8)
	for paddock: Array in _paddocks:
		var corners := PackedVector2Array(paddock[0])
		var middle: Vector2 = (corners[0] + corners[1] + corners[2] + corners[3]) * 0.25
		for k: int in 4:
			corners[k] += (corners[k] - middle).normalized() * 1.6
		var box := Rect2(corners[0], Vector2.ZERO).expand(corners[1]).expand(corners[2]).expand(corners[3])
		for z: int in range(floori(box.position.y), ceili(box.end.y)):
			for x: int in range(floori(box.position.x), ceili(box.end.x)):
				if Geometry2D.is_point_in_polygon(Vector2(x + 0.5, z + 0.5), corners):
					_taken[(z + middle_pixel) * pixels_wide + x + middle_pixel] = 1


func _take(at: Vector2, radius: float) -> void:
	for z: int in range(maxi(floori(at.y - radius) + middle_pixel, 0), mini(ceili(at.y + radius) + middle_pixel, pixels_wide)):
		for x: int in range(maxi(floori(at.x - radius) + middle_pixel, 0), mini(ceili(at.x + radius) + middle_pixel, pixels_wide)):
			if at.distance_squared_to(Vector2(x - middle_pixel + 0.5, z - middle_pixel + 0.5)) < radius * radius:
				_taken[z * pixels_wide + x] = 1


func _is_free(at: Vector2) -> bool:
	if maxf(absf(at.x), absf(at.y)) > TerrainShape.HALF - edge_room or _taken[(floori(at.y) + middle_pixel) * pixels_wide + floori(at.x) + middle_pixel] != 0:
		return false
	return _shape.height_at(at.x, at.y) > _shape.water_line() + wet


## Too steep, or too close to the town?
func _is_good(at: Vector2) -> bool:
	return _shape.normal_at(at.x, at.y).y > STEEPEST and town_distance.call(at) > town_room


## Runs on worker threads. Keeps the longest free piece of a strip.
func _fit_and_paint(index: int) -> void:
	var strip: Strip = strips[index]
	var best := Vector2i.ZERO
	var from: int = 0
	var count: int = strip.line.size()
	for i: int in count + 1:
		var free: bool = i < count
		if free:
			var side: Vector2 = (strip.line[mini(i + 1, count - 1)] - strip.line[maxi(i - 1, 0)]).normalized().orthogonal() * strip.half
			free = _is_free(strip.line[i]) and _is_good(strip.line[i]) and _is_free(strip.line[i] + side) and _is_free(strip.line[i] - side)
		if not free:
			if i - from > best.y - best.x:
				best = Vector2i(from, i)
			from = i + 1
	if best.y - best.x < (SHORTEST if strip.third != FieldsPlan.Third.PLOTS else 5):
		strip.line = PackedVector2Array()
		return
	strip.line = strip.line.slice(best.x, best.y)
	var steps: int = ceili(strip.half * 2.0 / 0.7)
	for i: int in strip.line.size() - 1:
		var along: Vector2 = strip.line[i + 1] - strip.line[i]
		var side: Vector2 = along.normalized().orthogonal() * (strip.half - 0.25)
		for part: float in [0.25, 0.75]:
			for k: int in steps + 1:
				var share: float = float(k) / steps * 2.0 - 1.0
				var at: Vector2 = strip.line[i] + along * part + side * share
				strip.painted.append(((floori(at.y) + middle_pixel) * pixels_wide + floori(at.x) + middle_pixel) * 2)
				strip.painted.append(int(strip.crop) * 20 | int(ridge(share) * 400.0) << 8)


## Height over the furrow; share runs from -1 to 1 across the strip.
static func ridge(share: float) -> float:
	return RIDGE * (1.0 - share * share * 0.75)
