class_name TrueHeights
extends RefCounted
## The measured heights of the whole country, every 2 m where the land needs it (swissALTI3D,
## (c) swisstopo), and of the Alps abroad every 32 m (Copernicus GLO-30). The one door to them: height_at(), raster(), has(). Any core may ask.
##
## The files in FOLDER are made by tools/alti/thin_blocks.py and are not in git. Where they are
## missing has() says no and the game uses its coarser heights, as before.
##
## How they are stored: a tile has 500 x 500 points and 6 more on each side. Level 0 has a point
## every 2 m (1 km), level 5 every 64 m (32 km). A finer tile is worked out from the coarser one:
## a rounded surface through its points, and corrections only where that surface is off by more
## than the tolerance. So smooth meadows cost nothing, and every ridge is there.

## With a slash at the end.
const FOLDER: String = "res://data/land/alti/"
const POINTS: int = 500          ## of a tile along one side
const BORDER: int = 6            ## more points on each side
const SIDE: int = POINTS + 2 * BORDER
const LEVELS: int = 6
const BLOCK: int = 3             ## tiles of this level stand alone, one per file; finer ones need them
## North-west corner of the net of tiles in Swiss coordinates (LV03). The first point of a tile lies half a step inside.
const CORNER := Vector2(474000.0, 306000.0)
const SMALLEST: int = 32         ## points along one side of the coarsest step of a tile
## So many tiles stay in memory, 1 MB each.
const KEEPS: int = 90

## false = as if there were no files, to compare.
static var is_wanted: bool = true
static var _shared: TrueHeights
static var _is_known: bool = false

## The files there are; what one holds is read when somebody first asks for one of its tiles, for
## the whole country has 700 of them. name -> has it been read?
var _files: Dictionary[String, bool] = {}
## What the files hold: tile -> [file, offset, bytes packed, bytes unpacked, step]. Ask about().
var _index: Dictionary[Vector3i, Array] = {}
var _tiles: Dictionary[Vector3i, PackedFloat32Array] = {}
var _asked: Dictionary[Vector3i, int] = {}
## The few tiles with a reservoir that was empty when it was measured, as measured: the finer ones are worked out of these.
var _measured: Dictionary[Vector3i, PackedFloat32Array] = {}
var _year: int = WorldTime.year
var _clock: int = 0
var _lock := Mutex.new()
var _index_lock := Mutex.new()


## null if there are no files.
static func shared() -> TrueHeights:
	if not _is_known:
		_is_known = true
		var found := TrueHeights.new()
		_shared = found if not found._files.is_empty() else null
	return _shared if is_wanted else null


func _init() -> void:
	# Without the fine heights the game keeps the coarse ones.
	if not DirAccess.dir_exists_absolute(FOLDER):
		return
	for file: String in DirAccess.get_files_at(FOLDER):
		if file.ends_with(".land"):
			_files[file] = false


## Where a tile lies in the files; empty if there is none.
func about(tile: Vector3i) -> Array:
	var block := Vector2i(tile.x >> maxi(BLOCK - tile.z, 0), tile.y >> maxi(BLOCK - tile.z, 0))
	var name: String = "far_%d.land" % tile.z if tile.z > BLOCK else "%d_%d.land" % [block.x, block.y]
	_index_lock.lock()
	if _files.has(name) and not _files[name]:
		_files[name] = true
		_read_head(FOLDER + name)
	var found: Array = _index.get(tile, [])
	_index_lock.unlock()
	return found


func _read_head(path: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() < 12 or file.get_buffer(4).get_string_from_ascii() != "ALT1":
		return
	var count: int = file.get_32()
	var step: float = file.get_float()
	if 12 + count * 24 > file.get_length():
		return
	for i: int in count:
		var head: PackedByteArray = file.get_buffer(24)
		var tile := Vector3i(head.decode_s32(4), head.decode_s32(8), head.decode_s32(0))
		if head.decode_u32(12) + head.decode_u32(16) <= file.get_length():
			_index[tile] = [path, head.decode_u32(12), head.decode_u32(16), head.decode_u32(20), step]


## Metres along one side of a tile.
static func side_of(level: int) -> float:
	return 1000.0 * (1 << level)


## x and y of the tile (east, south), z = its level.
static func tile_at(east: float, north: float, level: int) -> Vector3i:
	var side: float = side_of(level)
	return Vector3i(floori((east - CORNER.x) / side), floori((CORNER.y - north) / side), level)


func has_tile(tile: Vector3i) -> bool:
	return not about(tile).is_empty()


## Every 2 m, that is: in Switzerland.
func has(east: float, north: float) -> bool:
	return has_tile(tile_at(east, north, 0))


## This tile, or the finest there is of the land it lies in: abroad only the coarse levels exist.
func at_least(tile: Vector3i) -> Vector3i:
	if tile.z < BLOCK and not has_tile(Vector3i(tile.x >> (BLOCK - tile.z), tile.y >> (BLOCK - tile.z), BLOCK)):
		tile = Vector3i(tile.x >> (BLOCK - tile.z), tile.y >> (BLOCK - tile.z), BLOCK)
	while tile.z < LEVELS - 1 and not has_tile(tile):
		tile = Vector3i(tile.x >> 1, tile.y >> 1, tile.z + 1)
	return tile


## Metres above the sea, from this level or the finest there is; NAN where nothing is measured.
func height_at(east: float, north: float, level: int = 0) -> float:
	var tile: Vector3i = at_least(tile_at(east, north, level))
	var points: PackedFloat32Array = raster(tile)
	return NAN if points.is_empty() else read(points, tile, east, north)


## The best height that is in memory already, never waits for the disk; NAN if there is none.
func height_if_there(east: float, north: float) -> float:
	for level: int in LEVELS:
		var tile: Vector3i = tile_at(east, north, level)
		_lock.lock()
		var points: PackedFloat32Array = _tiles.get(tile, PackedFloat32Array())
		if not points.is_empty():
			# In use: not one of those to be forgotten next.
			_clock += 1
			_asked[tile] = _clock
		_lock.unlock()
		if not points.is_empty():
			return read(points, tile, east, north)
	return NAN


## For the land one walks and builds on: on another core the finest height, on the main thread
## what is there. NAN where nothing is measured.
func ground_at(east: float, north: float) -> float:
	return height_if_there(east, north) if OS.get_thread_caller_id() == OS.get_main_thread_id() else height_at(east, north)


## Straight lines between the points of a tile, SIDE x SIDE of them.
static func read(points: PackedFloat32Array, tile: Vector3i, east: float, north: float) -> float:
	var step: float = 2.0 * (1 << tile.z)
	var side: float = side_of(tile.z)
	var column: float = (east - CORNER.x - tile.x * side ) / step - 0.5 + BORDER
	var row: float = (CORNER.y - north - tile.y * side ) / step - 0.5 + BORDER
	var i: int = int(row) * SIDE + int(column)
	var right: float = column - int(column)
	return lerpf(lerpf(points[i], points[i + 1], right), lerpf(points[i + SIDE], points[i + SIDE + 1], right), row - int(row))


## All points of a tile, north-west first, in metres above the sea; empty if there is none.
func raster(tile: Vector3i) -> PackedFloat32Array:
	_lock.lock()
	if _year != WorldTime.year:
		_year = WorldTime.year
		for other: Vector3i in _measured:
			_tiles.erase(other)
		_measured.clear()
	var found: PackedFloat32Array = _tiles.get(tile, PackedFloat32Array())
	_clock += 1
	_asked[tile] = _clock
	_lock.unlock()
	if not found.is_empty() or not has_tile(tile):
		return found
	found = _alone(tile) if tile.z >= BLOCK else _from_parent(tile)
	var full: PackedFloat32Array = StandingWater.filled_up(found, tile)
	_lock.lock()
	if not full.is_empty():
		_measured[tile] = found
		found = full
	_tiles[tile] = found
	if _tiles.size() > KEEPS:
		_forget_oldest()
	_lock.unlock()
	return found


func _forget_oldest() -> void:
	var ages: Array = _tiles.keys().map(func(tile: Vector3i) -> int: return _asked.get(tile, 0))
	ages.sort()
	var limit: int = ages[floori(ages.size() * 0.2)]
	for tile: Vector3i in _tiles.keys():
		if _asked.get(tile, 0) <= limit:
			_tiles.erase(tile)
			_asked.erase(tile)
			_measured.erase(tile)


func _unpacked(tile: Vector3i) -> PackedByteArray:
	var place: Array = about(tile)
	if place.is_empty():
		return PackedByteArray()
	var file: FileAccess = FileAccess.open(place[0], FileAccess.READ)
	if file == null:
		return PackedByteArray()
	file.seek(place[1])
	return file.get_buffer(place[2]).decompress(place[3], FileAccess.COMPRESSION_ZSTD)


func _from_parent(tile: Vector3i) -> PackedFloat32Array:
	@warning_ignore("integer_division")
	var parent: PackedFloat32Array = raster(Vector3i(tile.x / 2, tile.y / 2, tile.z + 1))
	if parent.is_empty():
		return parent
	_lock.lock()
	@warning_ignore("integer_division")
	parent = _measured.get(Vector3i(tile.x / 2, tile.y / 2, tile.z + 1), parent)
	_lock.unlock()
	var whole: Image = Image.create_from_data(SIDE, SIDE, false, Image.FORMAT_RF, parent.to_byte_array())
	@warning_ignore("integer_division")
	var part: Image = whole.get_region(Rect2i(tile.x % 2 * (POINTS / 2) + 1, tile.y % 2 * (POINTS / 2) + 1, 260, 260))
	part.resize(520, 520, Image.INTERPOLATE_CUBIC)
	var points: PackedFloat32Array = part.get_region(Rect2i(4, 4, SIDE, SIDE)).get_data().to_float32_array()
	var bytes: PackedByteArray = _unpacked(tile)
	_mend(points, bytes, 0, about(tile)[4])
	return points


## A tile without a coarser one: first 32 x 32 points, then twice as many again and again.
func _alone(tile: Vector3i) -> PackedFloat32Array:
	var bytes: PackedByteArray = _unpacked(tile)
	if bytes.size() < 12 + SMALLEST * SMALLEST * 2:
		return PackedFloat32Array()
	var points := PackedFloat32Array()
	points.resize(SMALLEST * SMALLEST)
	for i: int in points.size():
		points[i] = bytes.decode_s16(12 + i * 2)
	var at: int = 12 + SMALLEST * SMALLEST * 2
	var side: int = SMALLEST
	while side < SIDE:
		var image: Image = Image.create_from_data(side, side, false, Image.FORMAT_RF, points.to_byte_array())
		points = _twice(image, side)
		side *= 2
		at = _mend(points, bytes, at, about(tile)[4])
	return points


## The engine weighs the very first row and column wrongly (they do not add up to one), so
## one more of each goes before them and is cut off again.
static func _twice(image: Image, side: int) -> PackedFloat32Array:
	var wider: Image = Image.create_empty(side + 1, side + 1, false, Image.FORMAT_RF)
	var all := Rect2i(0, 0, side, side)
	wider.blit_rect(image, all, Vector2i(0, 0))
	wider.blit_rect(image, all, Vector2i(1, 0))
	wider.blit_rect(image, all, Vector2i(0, 1))
	wider.blit_rect(image, all, Vector2i(1, 1))
	wider.resize(side * 2 + 2, side * 2 + 2, Image.INTERPOLATE_CUBIC)
	return wider.get_region(Rect2i(2, 2, side * 2, side * 2)).get_data().to_float32_array()


## Adds the corrections. Returns where the next ones begin.
static func _mend(points: PackedFloat32Array, bytes: PackedByteArray, from: int, step: float) -> int:
	if bytes.size() < from + 12:
		return from
	var gaps: int = from + 12
	var values: int = gaps + bytes.decode_u32(from)
	var wide: int = values + bytes.decode_u32(from + 4)
	var end: int = wide + bytes.decode_u32(from + 8)
	if end > bytes.size():
		return from
	var at: int = -1
	var amounts: PackedByteArray = bytes.slice(values, wide)
	var k: int = 0
	var count: int = points.size()
	for gap: int in bytes.slice(gaps, values):
		at += gap
		if gap == 255:
			continue
		at += 1
		if at >= count:
			break
		var amount: int = amounts[k]
		k += 1
		if amount == 0:
			points[at] += bytes.decode_s16(wide) * step
			wide += 2
		else:
			points[at] += (amount - 128) * step
	return end
