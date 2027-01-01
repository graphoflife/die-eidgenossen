class_name RealHouses
extends RefCounted
## Every building of today where it really stands: data/land/buildings.land, made by tools/cover/make_buildings.py
## out of swissTLM3D ((c) swisstopo). The one door to them; any core may ask. Their heights are a guess by kind, size and
## how densely the land around is built. Nobody knows here which of them stood earlier: before FROM_YEAR towns are
## made by rule, see FarTowns.

const FILE: String = "res://data/land/buildings.land"
const FROM_YEAR: int = 2000
const CORNER := Vector2(474000, 306000)

## The numbers of buildings.c.
enum Kind { HOUSE, OPEN, CHURCH, CHAPEL, SPIRE, GLASS, TANK, TOWER, CHIMNEY, HIGH }
## Side of a tile, metres. Level 0 has every house, on 1 and 2 one block stands for all in 80 and in 200 metres.
const SIDES: Array[float] = [2000.0, 4000.0, 16000.0]
const BYTES: int = 13
## distance_at() knows walls no further than this away, metres; beyond, FAR.
const KNOWS: float = 16.0
const FAR: float = 1000.0
const CELL: float = 32.0
## So many tiles with every house stay at hand.
const KEPT: int = 40


class Tile:
	extends RefCounted
	var count: int
	## When it was asked for last.
	var used: int = 0
	## Middle: metres eastwards and southwards from the corner of the tile; y = the ground, metres above the sea.
	var middles := PackedVector3Array()
	## Across the ridge, height, along the ridge.
	var sizes := PackedVector3Array()
	## As a rotation around y.
	var turns := PackedFloat32Array()
	var kinds := PackedByteArray()
	## Cell -> the houses that reach within KNOWS metres of it.
	var cells: Dictionary[Vector2i, PackedInt32Array] = {}

	## The same houses as numbers side by side, six each: middle, cosine and sine of the turn, half across, half along.
	## Many cores ask at once: one array for each question, or they wait for each other.
	var walls: Dictionary[Vector2i, PackedFloat32Array] = {}

	## All that may be within so many metres of a spot, each once.
	func around(at: Vector2, far: float) -> Array[int]:
		var found: Dictionary[int, bool] = {}
		var first := Vector2i(((at - Vector2.ONE * far) / CELL).floor())
		var last := Vector2i(((at + Vector2.ONE * far) / CELL).floor())
		for y: int in range(first.y, last.y + 1):
			for x: int in range(first.x, last.x + 1):
				for i: int in cells.get(Vector2i(x, y), PackedInt32Array()):
					found[i] = true
		return found.keys()


static var _index: Dictionary[Vector3i, PackedInt64Array] = {}
static var _was_read: bool = false
static var _tiles: Dictionary[Vector3i, Tile] = {}
static var _lock := Mutex.new()
## Year -> squares, see is_taken().
static var _taken: Dictionary[int, Array] = {}


## Is this a year in which they stand?
static func stand() -> bool:
	if WorldTime.year < FROM_YEAR:
		return false
	_read()
	return not _index.is_empty()


## x and y of the tile (east, south), z = its level.
static func tile_at(east: float, north: float, level: int) -> Vector3i:
	return Vector3i(floori((east - CORNER.x) / SIDES[level]), floori((CORNER.y - north) / SIDES[level]), level)


## North-west corner of a tile in Swiss coordinates.
static func corner_of(tile: Vector3i) -> Vector2:
	return CORNER + Vector2(tile.x, -tile.y) * SIDES[tile.z]


static func has_tile(tile: Vector3i) -> bool:
	_read()
	return _index.has(tile)


## Are the real houses known here? Not abroad.
static func covers(at: Vector2) -> bool:
	return has_tile(tile_at(at.x, at.y, 1))


## All houses of a tile, or null. From the disk, a few milliseconds.
static func tile(key: Vector3i) -> Tile:
	_read()
	if not _index.has(key):
		return null
	_lock.lock()
	var found: Tile = _tiles.get(key)
	_lock.unlock()
	if found != null:
		found.used = Engine.get_process_frames()
		return found
	found = _unpacked(key)
	if key.z == 0:
		_sort(found)
		_lock.lock()
		found.used = Engine.get_process_frames()
		_tiles[key] = found
		while _tiles.size() > KEPT:
			_tiles.erase(_tiles.keys().reduce(func(one: Vector3i, other: Vector3i) -> Vector3i: return other if _tiles[other].used < _tiles[one].used else one))
		_lock.unlock()
	return found


## A place of another time, or one modelled for every year, has houses of its own: where it stands, none of these.
static func is_taken(at: Vector2) -> bool:
	var year: int = WorldTime.year
	if not _taken.has(year):
		var squares: Array[Rect2] = []
		for region: Dictionary in Regions.standing():
			if region.get("from") == null or Regions.years_away(region, year) > 0:
				var side: float = Regions.side_of(region)
				squares.append(Rect2((region.middle as Vector2) - Vector2.ONE * side * 0.5, Vector2.ONE * side))
		_lock.lock()
		_taken[year] = squares
		_lock.unlock()
	for square: Rect2 in _taken[year]:
		if square.has_point(at):
			return true
	return false


## Metres to the nearest wall, 0 inside, FAR if there is none within KNOWS.
static func distance_at(east: float, north: float) -> float:
	var least: float = FAR
	var here: Vector3i = tile_at(east, north, 0)
	var corner: Vector2 = corner_of(here)
	var spot := Vector2(east - corner.x, corner.y - north)
	var side: float = SIDES[0]
	for down: int in range(-1 if spot.y < KNOWS else 0, 2 if spot.y > side - KNOWS else 1):
		for across: int in range(-1 if spot.x < KNOWS else 0, 2 if spot.x > side - KNOWS else 1):
			var found: Tile = tile(here + Vector3i(across, down, 0))
			if found == null:
				continue
			var at: Vector2 = spot - Vector2(across, down) * side
			var walls: PackedFloat32Array = found.walls.get(Vector2i((at / CELL).floor()), PackedFloat32Array())
			for i: int in range(0, walls.size(), 6):
				var x: float = at.x - walls[i]
				var z: float = at.y - walls[i + 1]
				var out_x: float = absf(x * walls[i + 2] - z * walls[i + 3]) - walls[i + 4]
				var out_z: float = absf(x * walls[i + 3] + z * walls[i + 2]) - walls[i + 5]
				if out_x < least and out_z < least:
					least = minf(least, Vector2(maxf(out_x, 0.0), maxf(out_z, 0.0)).length())
	return least if least < KNOWS and not is_taken(Vector2(east, north)) else FAR


static func _read() -> void:
	if _was_read:
		return
	_lock.lock()
	if not _was_read:
		var file: FileAccess = FileAccess.open(FILE, FileAccess.READ)
		if file != null and file.get_buffer(4).get_string_from_ascii() == "BLD1":
			var count: int = file.get_32()
			var head: PackedByteArray = file.get_buffer(count * 24)
			if head.size() == count * 24:
				for i: int in count:
					var at: int = i * 24
					_index[Vector3i(head.decode_s32(at + 4), head.decode_s32(at + 8), head.decode_s32(at))] = \
							PackedInt64Array([head.decode_s32(at + 12), head.decode_u32(at + 16), head.decode_u32(at + 20)])
		_was_read = true
	_lock.unlock()


static func _unpacked(key: Vector3i) -> Tile:
	var made := Tile.new()
	var about: PackedInt64Array = _index[key]
	var file: FileAccess = FileAccess.open(FILE, FileAccess.READ)
	file.seek(about[1])
	var data: PackedByteArray = file.get_buffer(about[2]).decompress(about[0] * BYTES, FileAccess.COMPRESSION_ZSTD)
	if data.size() != about[0] * BYTES:
		push_error("A tile of the houses cannot be read: %s" % key)
		return made
	var n: int = about[0]
	var unit: float = SIDES[key.z] / 40000.0
	made.count = n
	made.middles.resize(n)
	made.sizes.resize(n)
	made.turns.resize(n)
	made.kinds = data.slice(n * 12)
	for i: int in n:
		var at: int = i * 2
		made.middles[i] = Vector3(data.decode_u16(at) * unit, data.decode_u16(n * 4 + at) * 0.1, data.decode_u16(n * 2 + at) * unit)
		made.sizes[i] = Vector3(data.decode_u16(n * 6 + at) * 0.1, data[n * 11 + i] * 0.5, data.decode_u16(n * 8 + at) * 0.1)
		# There 0 = the ridge runs eastwards and it turns towards north; here z is the ridge and it turns the same way.
		made.turns[i] = data[n * 10 + i] * PI / 256.0 + PI * 0.5
	return made


static func _sort(made: Tile) -> void:
	for i: int in made.count:
		var reach: float = Vector2(made.sizes[i].x, made.sizes[i].z).length() * 0.5 + KNOWS
		var middle := Vector2(made.middles[i].x, made.middles[i].z)
		var wall := PackedFloat32Array([middle.x, middle.y, cos(made.turns[i]), sin(made.turns[i]), made.sizes[i].x * 0.5, made.sizes[i].z * 0.5])
		var first := Vector2i(((middle - Vector2.ONE * reach) / CELL).floor())
		var last := Vector2i(((middle + Vector2.ONE * reach) / CELL).floor())
		for y: int in range(first.y, last.y + 1):
			for x: int in range(first.x, last.x + 1):
				var cell := Vector2i(x, y)
				if not made.cells.has(cell):
					made.cells[cell] = PackedInt32Array()
					made.walls[cell] = PackedFloat32Array()
				made.cells[cell].append(i)
				made.walls[cell].append_array(wall)
