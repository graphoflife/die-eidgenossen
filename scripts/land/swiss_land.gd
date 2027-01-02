class_name SwissLand
extends RefCounted
## The real heights of all of Switzerland in the current year, the ground of the
## one big map: today's measurements with LandPatches over them.
## Written by tools/make_land.py. Places are given in Swiss coordinates (LV03):
## x = metres east, y = metres north. Heights in metres above the sea.

const MIDDLE: Image = preload("res://data/land/middle.png")   ## every 25 m around Lake Lucerne
const WIDE: Image = preload("res://data/land/wide.png")       ## every 100 m, everything
const UNIT: float = 0.25          ## metres per stored step
## The first value in the north-west, and the metres between two values.
const MIDDLE_CORNER := Vector2(608800, 256200)
const MIDDLE_STEP: float = 25.0
const RIVER_LEAST: float = 28.0  ## metres: a narrower line would fall into pieces between the points
const RIVER_SHORE: float = 0.43  ## share of water at the shore, as in far_land.gdshader
const WIDE_CORNER := Vector2(480037.5, 301962.5)
const WIDE_STEP: float = 100.0
## The fine picture hands over to the wide one within so many metres.
const SEAM: float = 1500.0
## Regions outside the middle picture bring a small square of their own, named in
## their field "fine"; see tools/make_land_squares.py.
const FINE_FOLDER: String = "res://data/land/squares/"
const RIVER_SEEN_FROM: float = 18.0   ## width in metres
const BY_RULE: int = 128              ## ground cover that no patch has changed

## The small square of the present place, if it has one.
static var _shared: SwissLand
static var _shared_fine: String = ""
## The big map, once for everybody: it takes 87 MB, and 107 MB of the graphics chip.
static var _big: SwissLand
## Being read on another core, see warm_up(): the task, and what it made.
static var _warming: int = -1
static var _warm: SwissLand
static var _lock := Mutex.new()

## The year it shows.
var year: int = WorldTime.year
## The picture every 25 m that is in use, and its first value in the north-west.
var middle: Image = MIDDLE
var corner: Vector2 = MIDDLE_CORNER
## Flow lines and shores of a glacier in the square in use, from tools/make_ice.py; mostly null.
var ice: Image

## Heights as 0-1 = 0-65535 steps, and lakes: 1 = water. If has_cover, the
## green of middle_lakes is the ground cover, see LandPatches.
var middle_heights: ImageTexture
var wide_heights: ImageTexture
var middle_lakes: ImageTexture
var wide_lakes: ImageTexture

## 0 = as if only the heights every 100 metres were known, to compare; see tools/stream_look.gd.
var middle_counts: float = 1.0

var rivers: Array[Rivers] = []
## Has any patch of this year its own ground cover?
var has_cover: bool = false

var _middle := PackedByteArray()
var _wide := PackedByteArray()
var _middle_lakes := PackedByteArray()
var _cover := PackedByteArray()
var _wide_lakes := PackedByteArray()


## After the year has changed.
static func forget() -> void:
	Ahead.take(_lock)
	_take_warm()
	_shared = null
	if _big != null and _big.year != WorldTime.year:
		_big = null
	_lock.unlock()


## A place without the big map does not need it, but whoever opens the map there or sets off
## wants it at once: read on another core while the game goes on.
static func warm_up(urgent: bool = false) -> void:
	if not _lock.try_lock():
		return
	if _warming < 0 and (_big == null or _big.year != WorldTime.year):
		_warming = Ahead.add(SwissLand._read_warm, urgent, "the big map")
	_lock.unlock()


static func _read_warm() -> void:
	_warm = SwissLand.new()


static func _take_warm() -> void:
	if _warming < 0:
		return
	Ahead.wait_for(_warming)
	_warming = -1
	_big = _warm
	_warm = null


## The big map of this year, null if nobody has read it yet. Never waits.
static func big_now() -> SwissLand:
	if not _lock.try_lock():
		return null
	if _warming >= 0 and WorkerThreadPool.is_task_completed(_warming):
		_take_warm()
	var found: SwissLand = _big if _big != null and _big.year == WorldTime.year else null
	_lock.unlock()
	return found


## The same, read now if need be: may take seconds.
static func big() -> SwissLand:
	Ahead.take(_lock)
	_take_warm()
	if _big == null or _big.year != WorldTime.year:
		_big = SwissLand.new()
	var found: SwissLand = _big
	_lock.unlock()
	return found


static func shared() -> SwissLand:
	var fine: String = Regions.find(TerrainShape.place).get("fine", "")
	if fine == "":
		_shared = null
		return big()
	if _shared == null or fine != _shared_fine:
		_shared_fine = fine
		_shared = SwissLand.new(fine)
	return _shared


## Is this the big map, not the small square of one place?
func is_big_map() -> bool:
	return middle == MIDDLE


func _init(fine: String = "") -> void:
	if fine != "":
		var square: Dictionary = (load(FINE_FOLDER + fine + ".json") as JSON).data
		middle = load(FINE_FOLDER + String(square.picture))
		corner = Vector2(square.corner[0], square.corner[1])
		if square.has("ice"):
			ice = load(FINE_FOLDER + String(square.ice))
	AlpsLand.read()
	_middle = _heights_of(middle)
	_wide = _heights_of(WIDE)
	_middle_lakes = _lakes_of(middle)
	var wide_marks: PackedByteArray = _lakes_of(WIDE)
	for patch: Dictionary in LandPatches.valid():
		if patch.has("cover") and fine == "":
			_add_cover(patch)
		if not patch.has("picture"):
			continue
		if patch.over == "wide":
			LandPatches.lay(patch, _wide, wide_marks, WIDE.get_width(), WIDE_CORNER, WIDE_STEP)
		elif fine == "":
			LandPatches.lay(patch, _middle, _middle_lakes, middle.get_width(), corner, MIDDLE_STEP)
	middle_heights = _texture(_middle, middle.get_size(), Image.FORMAT_R16, false)
	wide_heights = _texture(_wide, WIDE.get_size(), Image.FORMAT_R16, false)
	_wide_lakes = wide_marks
	StandingWater.mark(_wide_lakes, WIDE.get_width(), "wide")
	wide_lakes = _texture(_wide_lakes, WIDE.get_size(), Image.FORMAT_R8, true)
	# Broad rivers show from afar.
	var middle_marks: PackedByteArray = _middle_lakes.duplicate()
	if fine == "":
		StandingWater.mark(middle_marks, middle.get_width(), "near")
	rivers = Rivers.valid()
	for river: Rivers in rivers:
		if river.width >= RIVER_SEEN_FROM:
			_mark(middle_marks, river)
	middle_lakes = _with_cover(middle_marks) if has_cover else _texture(middle_marks, middle.get_size(), Image.FORMAT_R8, true)


func _add_cover(patch: Dictionary) -> void:
	if not has_cover:
		has_cover = true
		_cover.resize(middle.get_width() * middle.get_height())
		_cover.fill(BY_RULE)
	LandPatches.lay_cover(patch, _cover, middle.get_width(), corner, MIDDLE_STEP)


## Lakes and cover side by side in one picture, so the shader reads both at
## once. 16 million points: shared out among all processor cores.
func _with_cover(marks: PackedByteArray) -> ImageTexture:
	var across: int = middle.get_width()
	var rows: Array[PackedByteArray] = []
	rows.resize(middle.get_height())
	var weave: Callable = func(row: int) -> void:
		var lakes: PackedByteArray = marks.slice(row * across, (row + 1) * across)
		var cover: PackedByteArray = _cover.slice(row * across, (row + 1) * across)
		var line := PackedByteArray()
		line.resize(across * 2)
		for i: int in across:
			line[i * 2] = lakes[i]
			line[i * 2 + 1] = cover[i]
		rows[row] = line
	# This often is a task of the pool itself, so not with the pool.
	Ahead.share_out(weave, rows.size())
	var bytes := PackedByteArray()
	for line: PackedByteArray in rows:
		bytes.append_array(line)
	return _texture(bytes, middle.get_size(), Image.FORMAT_RG8, true)


## What a patch says about the ground: -1 = bare, -0.5 = cleared, 0 = by rule, 1 = wood.
func cover_at(east: float, north: float) -> float:
	if not has_cover or not has_fine(east, north):
		return 0.0
	var column: float = (east - corner.x) / MIDDLE_STEP
	var row: float = (corner.y - north) / MIDDLE_STEP
	var i: int = int(row) * middle.get_width() + int(column)
	var below: int = i + middle.get_width()
	var right: float = column - int(column)
	return (lerpf(lerpf(_cover[i], _cover[i + 1], right), lerpf(_cover[below], _cover[below + 1], right), row - int(row)) - BY_RULE) / float(BY_RULE)


func _texture(bytes: PackedByteArray, size: Vector2i, format: Image.Format, smaller: bool) -> ImageTexture:
	var image: Image = Image.create_from_data(size.x, size.y, false, format, bytes)
	if smaller:
		image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


## As wide as the river is, with a soft edge: far_land.gdshader draws the shore where the picture passes RIVER_SHORE.
func _mark(marks: PackedByteArray, river: Rivers) -> void:
	var across: int = middle.get_width()
	var half: float = maxf(river.width, RIVER_LEAST) * 0.5 / MIDDLE_STEP
	var reach: float = half + RIVER_SHORE
	for i: int in river.points.size() - 1:
		if not has_fine(river.points[i].x, river.points[i].y):
			continue
		var from := Vector2(river.points[i].x - corner.x, corner.y - river.points[i].y) / MIDDLE_STEP
		var to := Vector2(river.points[i + 1].x - corner.x, corner.y - river.points[i + 1].y) / MIDDLE_STEP
		for row: int in range(maxi(ceili(minf(from.y, to.y) - reach), 0), mini(floori(maxf(from.y, to.y) + reach), middle.get_height() - 1) + 1):
			for column: int in range(maxi(ceili(minf(from.x, to.x) - reach), 0), mini(floori(maxf(from.x, to.x) + reach), across - 1) + 1):
				var cell := Vector2(column, row)
				var away: float = cell.distance_to(Geometry2D.get_closest_point_to_segment(cell, from, to))
				var wet: int = clampi(roundi((RIVER_SHORE + half - away) * 255.0), 0, 255)
				if wet > marks[row * across + column]:
					marks[row * across + column] = wet


func _nearest(east: float, north: float) -> int:
	return roundi((corner.y - north) / MIDDLE_STEP) * middle.get_width() + roundi((east - corner.x) / MIDDLE_STEP)


## How far beyond the end of the Swiss heights, 0-1: there AlpsLand goes on. As beyond_frame() in alps_land.gdshaderinc.
static func abroad_share(east: float, north: float) -> float:
	var half: float = WIDE_STEP * 0.5
	var west: float = WIDE_CORNER.x - half
	var top: float = WIDE_CORNER.y + half
	var over: float = maxf(maxf(west - east, east - west - WIDE.get_width() * WIDE_STEP), maxf(north - top, top - WIDE.get_height() * WIDE_STEP - north))
	return smoothstep(-2500.0, -200.0, over)


## Straight lines between the stored heights: quick, for land far away.
func height_at(east: float, north: float) -> float:
	var abroad: float = abroad_share(east, north)
	if abroad >= 1.0:
		return AlpsLand.height_at(east, north)
	var here: float = _swiss_height_at(east, north)
	return here if abroad <= 0.0 else lerpf(here, AlpsLand.height_at(east, north), abroad)


func _swiss_height_at(east: float, north: float) -> float:
	var close: bool = has_fine(east, north)
	var data: PackedByteArray = _middle if close else _wide
	var from: Vector2 = corner if close else WIDE_CORNER
	var step: float = MIDDLE_STEP if close else WIDE_STEP
	var across: int = middle.get_width() if close else WIDE.get_width()
	var down: int = middle.get_height() if close else WIDE.get_height()
	var column: float = clampf((east - from.x) / step, 0.0, across - 1.001)
	var row: float = clampf((from.y - north) / step, 0.0, down - 1.001)
	var i: int = (int(row) * across + int(column)) * 2
	var below: int = i + across * 2
	var right: float = column - int(column)
	return lerpf(lerpf(data.decode_u16(i), data.decode_u16(i + 2), right), lerpf(data.decode_u16(below), data.decode_u16(below + 2), right), row - int(row)) * UNIT


## Rounded between the stored heights, for land one walks on. far_land.gdshader does the same.
func smooth_height_at(east: float, north: float) -> float:
	if not has_fine(east, north):
		return height_at(east, north)
	var across: int = middle.get_width()
	var column: float = (east - corner.x) / MIDDLE_STEP
	var row: float = (corner.y - north) / MIDDLE_STEP
	var right: float = column - int(column)
	var lines := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	for k: int in 4:
		var i: int = ((int(row) + k - 1) * across + int(column) - 1) * 2
		lines[k] = cubic_interpolate(_middle.decode_u16(i + 2), _middle.decode_u16(i + 4), _middle.decode_u16(i), _middle.decode_u16(i + 6), right)
	return cubic_interpolate(lines[1], lines[2], lines[0], lines[3], row - int(row)) * UNIT


## Every 100 metres, also where finer heights are known: straight lines or rounded.
func wide_height_at(east: float, north: float, rounded: bool) -> float:
	var abroad: float = abroad_share(east, north)
	if abroad >= 1.0:
		return AlpsLand.height_at(east, north)
	var here: float = _swiss_wide_height_at(east, north, rounded)
	return here if abroad <= 0.0 else lerpf(here, AlpsLand.height_at(east, north), abroad)


func _swiss_wide_height_at(east: float, north: float, rounded: bool) -> float:
	var across: int = WIDE.get_width()
	var column: float = clampf((east - WIDE_CORNER.x) / WIDE_STEP, 1.0, across - 3.001)
	var row: float = clampf((WIDE_CORNER.y - north) / WIDE_STEP, 1.0, WIDE.get_height() - 3.001)
	var right: float = column - int(column)
	var i: int = (int(row) * across + int(column)) * 2
	if not rounded:
		return lerpf(lerpf(_wide.decode_u16(i), _wide.decode_u16(i + 2), right), lerpf(_wide.decode_u16(i + across * 2), _wide.decode_u16(i + across * 2 + 2), right), row - int(row)) * UNIT
	var lines := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	for k: int in 4:
		var j: int = i + (k - 1) * across * 2
		lines[k] = cubic_interpolate(_wide.decode_u16(j), _wide.decode_u16(j + 2), _wide.decode_u16(j - 2), _wide.decode_u16(j + 4), right)
	return cubic_interpolate(lines[1], lines[2], lines[0], lines[3], row - int(row)) * UNIT


## How much the fine picture counts here, 0-1, as fine_share() in far_land.gdshader.
func fine_share(east: float, north: float) -> float:
	var half: float = MIDDLE_STEP * 0.5
	var inside: float = minf(minf(east - corner.x + half, corner.y + half - north),
			minf(corner.x - half + middle.get_width() * MIDDLE_STEP - east, north - (corner.y + half - middle.get_height() * MIDDLE_STEP)))
	return smoothstep(100.0, SEAM, inside) * middle_counts


func is_lake(east: float, north: float) -> bool:
	if not has_fine(east, north):
		return false
	return _middle_lakes[_nearest(east, north)] == 255


## Pieces of the picture in which is_lake() can be true, one row high and at most so wide, Swiss coordinates. Whole dry
## rows are passed over at once.
func lake_rows(area: Rect2, wide: float) -> Array[Rect2]:
	var found: Array[Rect2] = []
	var across: int = middle.get_width()
	var from: int = clampi(floori((area.position.x - corner.x) / MIDDLE_STEP), 0, across)
	var to: int = clampi(ceili((area.end.x - corner.x) / MIDDLE_STEP) + 1, 0, across)
	var piece: int = maxi(int(wide / MIDDLE_STEP), 1)
	for row: int in range(clampi(floori((corner.y - area.end.y) / MIDDLE_STEP), 0, middle.get_height()), clampi(ceili((corner.y - area.position.y) / MIDDLE_STEP) + 1, 0, middle.get_height())):
		if not _middle_lakes.slice(row * across + from, row * across + to).has(255):
			continue
		for first: int in range(from, to, piece):
			var last: int = mini(first + piece, to)
			if _middle_lakes.slice(row * across + first, row * across + last).has(255):
				found.append(Rect2(corner.x + (first - 0.5) * MIDDLE_STEP, corner.y - (row + 0.5) * MIDDLE_STEP, (last - first) * MIDDLE_STEP, MIDDLE_STEP))
	return found


## Surface of the lake at a point where is_lake() is true. Never blended with the
## slope beside it, as height_at() does: water lies level up to the rock.
func lake_level_at(east: float, north: float) -> float:
	return _middle.decode_u16(_nearest(east, north) * 2) * UNIT


## Any standing water in the current year, down to the ponds: the marks above and StandingWater. Inside a modelled
## place only is_lake() counts, for its ground was made for that.
func is_water(east: float, north: float) -> bool:
	if not CoverMap.has(east, north):
		return AlpsLand.is_water(east, north)
	return is_lake(east, north) or StandingWater.metres_at(east, north) > 0.0


## Its surface where is_water() is true.
func water_level_at(east: float, north: float) -> float:
	if is_lake(east, north):
		return lake_level_at(east, north)
	var level: float = StandingWater.level_at(east, north)
	return height_at(east, north) if is_nan(level) else level


## Everywhere in the country, but only to 100 metres. For routes seen from high above.
func is_lake_roughly(east: float, north: float) -> bool:
	var column: int = clampi(roundi((east - WIDE_CORNER.x) / WIDE_STEP), 0, WIDE.get_width() - 1)
	var row: int = clampi(roundi((WIDE_CORNER.y - north) / WIDE_STEP), 0, WIDE.get_height() - 1)
	return _wide_lakes[row * WIDE.get_width() + column] == 255


func has_fine(east: float, north: float) -> bool:
	var inwards := Vector2(east - corner.x, corner.y - north) / MIDDLE_STEP
	return inwards.x > 2.0 and inwards.y > 2.0 and inwards.x < middle.get_width() - 3.0 and inwards.y < middle.get_height() - 3.0


## Where a picture lies seen from a zero point: x and z of its corner, width, depth.
static func frame(of: Image, first: Vector2, step: float, zero: Vector2) -> Vector4:
	return Vector4(first.x - zero.x - step * 0.5, zero.y - first.y - step * 0.5, of.get_width() * step, of.get_height() * step)


## Red and green of a picture are the low and the high byte of one number.
func _heights_of(source: Image) -> PackedByteArray:
	var image: Image = source.duplicate()
	image.convert(Image.FORMAT_RG8)
	return image.get_data()


func _lakes_of(source: Image) -> PackedByteArray:
	var bytes: PackedByteArray = source.get_data()
	var marks := PackedByteArray()
	@warning_ignore("integer_division")
	marks.resize(bytes.size() / 3)
	for i: int in marks.size():
		marks[i] = 255 if bytes[i * 3 + 2] == 255 else 0
	return marks
