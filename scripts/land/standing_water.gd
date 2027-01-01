class_name StandingWater
extends RefCounted
## All lakes, reservoirs and ponds of the country from about 35 m across, with their measured shores and
## levels ((c) swisstopo), in the current year: the one door to them. Any core may ask.
##
## Pictures as in CoverMap, a value every 25 m: 128 = shore, one more = STEP metres further out on the water,
## 0 = no water near. Lakes with a beginning (lake_years.json) lie beside them and are put in when their year has
## come. Made by tools/cover/make_waters.py. The 46 lakes that SwissLand marks itself are missing here where its
## fine picture counts, see SwissLand.is_water().

const FOLDER: String = "res://data/land/water/"
const SHORE: int = 128
const STEP: float = 0.5
const KEEPS: int = 16                ## pictures in memory, 1 MB each
const CELL: float = 2000.0           ## the lakes are sorted into squares of this size
const REACH: float = 70.0            ## metres beside a lake where one still asks for its level
## Where a reservoir will be: patches of so many values of the map, some of them bog. A guess.
const PATCH: int = 5
const BOGS: int = 3                  ## of eight

static var _tiles: Dictionary[Vector3i, PackedByteArray] = {}
static var _order: Array[Vector3i] = []
static var _lakes: Array = []
static var _filled: Array[Dictionary] = []
static var _cells: Dictionary[Vector2i, PackedInt32Array] = {}
static var _lock := Mutex.new()
static var _reading := Mutex.new()


## name, level, ha, middle [east, north], box [west, south, east, north] in LV03; from = its first year, if it has one.
static func lakes() -> Array:
	_reading.lock()
	if _lakes.is_empty() and ResourceLoader.exists(FOLDER + "lakes.json"):
		var found: Array = (load(FOLDER + "lakes.json") as JSON).data
		for i: int in found.size():
			var box: Array = found[i].box
			for row: int in range(floori((box[1] - REACH) / CELL), floori((box[3] + REACH) / CELL) + 1):
				for column: int in range(floori((box[0] - REACH) / CELL), floori((box[2] + REACH) / CELL) + 1):
					var cell := Vector2i(column, row)
					if not _cells.has(cell):
						_cells[cell] = PackedInt32Array()
					_cells[cell].append(i)
			if found[i].has("filled"):
				_filled.append(found[i])
		_lakes = found
	_reading.unlock()
	return _lakes


static func stands(lake: Dictionary) -> bool:
	return WorldTime.year >= int(lake.get("from", -100000))


## Metres to the shore, above 0 on the water, up to 63; -64 = no water near.
static func metres_at(east: float, north: float) -> float:
	var column: float = (east - TrueHeights.CORNER.x) / CoverMap.STEP - 0.5
	var row: float = (TrueHeights.CORNER.y - north) / CoverMap.STEP - 0.5
	var x: int = floori(column)
	var y: int = floori(row)
	var tile := Vector2i(floori(x / float(CoverMap.TILE)), floori(y / float(CoverMap.TILE)))
	var values: PackedByteArray = _values(tile)
	if values.is_empty():
		return -SHORE * STEP
	# As the graphics card reads it: at the border of a picture its last values count.
	var a: int = clampi(x - tile.x * CoverMap.TILE, 0, CoverMap.TILE - 1)
	var b: int = mini(x - tile.x * CoverMap.TILE + 1, CoverMap.TILE - 1)
	var top: int = clampi(y - tile.y * CoverMap.TILE, 0, CoverMap.TILE - 1) * CoverMap.TILE
	var low: int = mini(y - tile.y * CoverMap.TILE + 1, CoverMap.TILE - 1) * CoverMap.TILE
	var right: float = column - x
	return (lerpf(lerpf(values[top + a], values[top + b], right), lerpf(values[low + a], values[low + b], right), row - y) - SHORE) * STEP


## Surface of the lake at or beside a point, metres above the sea; NAN if there is none.
static func level_at(east: float, north: float) -> float:
	var known: Array = lakes()
	var best: float = NAN
	var nearest: float = INF
	var ground: float = NAN
	for i: int in _cells.get(Vector2i(floori(east / CELL), floori(north / CELL)), PackedInt32Array()):
		var lake: Dictionary = known[i]
		var box: Array = lake.box
		var beside: float = maxf(maxf(box[0] - east, east - box[2]), maxf(box[1] - north, north - box[3]))
		if beside > REACH or not stands(lake):
			continue
		if is_nan(best):
			best = lake.level
			nearest = maxf(beside, 0.0)
			continue
		# Two boxes over one another: the measured ground knows which lake it is.
		if is_nan(ground):
			var heights: TrueHeights = TrueHeights.shared()
			ground = heights.ground_at(east, north) if heights != null else NAN
		var closer: bool = maxf(beside, 0.0) < nearest if is_nan(ground) or metres_at(east, north) <= 0.0 else absf(float(lake.level) - ground) < absf(best - ground)
		if closer:
			best = lake.level
			nearest = maxf(beside, 0.0)
	return best


## One picture in the current year, one byte per value; null where there is no water.
static func picture(tile: Vector2i) -> Image:
	var values: PackedByteArray = _values(tile)
	return null if values.is_empty() else Image.create_from_data(CoverMap.TILE, CoverMap.TILE, false, Image.FORMAT_L8, values)


static func _values(tile: Vector2i) -> PackedByteArray:
	var key := Vector3i(tile.x, tile.y, WorldTime.year)
	_lock.lock()
	var is_known: bool = _tiles.has(key)
	var found: PackedByteArray = _tiles.get(key, PackedByteArray())
	_lock.unlock()
	if is_known:
		return found
	found = _read(tile)
	_lock.lock()
	if not _tiles.has(key):
		_tiles[key] = found
		_order.append(key)
		if _order.size() > KEEPS:
			_tiles.erase(_order.pop_front())
	_lock.unlock()
	return found


static func _read(tile: Vector2i) -> PackedByteArray:
	var values := PackedByteArray()
	if not Rect2i(0, 0, CoverMap.COLUMNS, CoverMap.ROWS).has_point(tile):
		return values
	var path: String = FOLDER + "water_%d_%d.png" % [tile.x, tile.y]
	if ResourceLoader.exists(path):
		var image: Image = (load(path) as Image).duplicate()
		image.convert(Image.FORMAT_L8)
		values = image.get_data()
	for lake: Dictionary in _dated(tile, true):
		if values.is_empty():
			values.resize(CoverMap.TILE * CoverMap.TILE)
		for piece: Array in _within(lake.shore, tile):
			var bytes: PackedByteArray = piece[1]
			for i: int in bytes.size():
				var at: int = piece[0] + i
				if bytes[i] > values[at]:
					values[at] = bytes[i]
	return values


## The maps show the land of today. Where a reservoir is still to come lies meadow and bog instead of water:
## changes the values of a picture of CoverMap.
static func dry_out(tile: Vector2i, kinds: PackedByteArray) -> void:
	for lake: Dictionary in _dated(tile, false):
		for piece: Array in _within(lake.shore, tile):
			var bytes: PackedByteArray = piece[1]
			for i: int in bytes.size():
				var at: int = piece[0] + i
				if kinds[at] == CoverMap.Kind.RESERVOIR or kinds[at] == CoverMap.Kind.LAKE:
					@warning_ignore("integer_division")
					var patch := Vector2i(at % CoverMap.TILE / PATCH, at / CoverMap.TILE / PATCH)
					kinds[at] = CoverMap.Kind.BOG if hash(patch) % 8 < BOGS else CoverMap.Kind.OPEN


## A tile of TrueHeights with the reservoirs filled that stood empty when they were measured; empty if there is none.
static func filled_up(points: PackedFloat32Array, tile: Vector3i) -> PackedFloat32Array:
	var side: float = TrueHeights.side_of(tile.z)
	var corner := Vector2(TrueHeights.CORNER.x + tile.x * side, TrueHeights.CORNER.y - tile.y * side)
	var step: float = side / TrueHeights.POINTS
	var area: Rect2 = Rect2(corner.x, corner.y - side, side, side).grow(TrueHeights.BORDER * step)
	var full := PackedFloat32Array()
	lakes()
	for lake: Dictionary in _filled:
		var box := Rect2(lake.box[0], lake.box[1], lake.box[2] - lake.box[0], lake.box[3] - lake.box[1])
		if not stands(lake) or not area.intersects(box):
			continue
		if full.is_empty():
			full = points.duplicate()
		for row: int in TrueHeights.SIDE:
			var north: float = corner.y - (row + 0.5 - TrueHeights.BORDER) * step
			if north < lake.box[1] or north > lake.box[3]:
				continue
			for column: int in TrueHeights.SIDE:
				var east: float = corner.x + (column + 0.5 - TrueHeights.BORDER) * step
				var i: int = row * TrueHeights.SIDE + column
				# A little over the shore, so that no pit is left between the water and the slope.
				if full[i] < lake.level and east > lake.box[0] and east < lake.box[2] and metres_at(east, north) > -6.0:
					full[i] = lake.level
	return full


static func _dated(tile: Vector2i, standing: bool) -> Array[Dictionary]:
	var side: float = CoverMap.TILE * CoverMap.STEP
	var area := Rect2(TrueHeights.CORNER.x + tile.x * side, TrueHeights.CORNER.y - (tile.y + 1) * side, side, side).grow(REACH)
	var found: Array[Dictionary] = []
	for lake: Dictionary in lakes():
		if lake.has("shore") and stands(lake) == standing \
				and area.intersects(Rect2(lake.box[0], lake.box[1], lake.box[2] - lake.box[0], lake.box[3] - lake.box[1])):
			found.append(lake)
	return found


## Pieces of rows that lie in this picture: [first value, bytes].
static func _within(text: String, tile: Vector2i) -> Array[Array]:
	var found: Array[Array] = []
	for piece: Array in _pieces(text):
		var row: int = piece[0] - tile.y * CoverMap.TILE
		var column: int = piece[1] - tile.x * CoverMap.TILE
		var bytes: PackedByteArray = piece[2]
		var first: int = maxi(-column, 0)
		var last: int = mini(CoverMap.TILE - column, bytes.size())
		if row >= 0 and row < CoverMap.TILE and first < last:
			found.append([row * CoverMap.TILE + column + first, bytes.slice(first, last)])
	return found


## Row, column and bytes of each piece.
static func _pieces(text: String) -> Array[Array]:
	var found: Array[Array] = []
	var data: PackedByteArray = Marshalls.base64_to_raw(text)
	var at: int = 0
	while at + 6 <= data.size():
		var count: int = data.decode_u16(at + 4)
		found.append([data.decode_u16(at), data.decode_u16(at + 2), data.slice(at + 6, at + 6 + count)])
		at += 6 + count
	return found


## Puts the lakes of the year into the marks of SwissLand, for the far view and the map: which = "near" for the
## picture every 25 m, "wide" for the one every 100 m.
static func mark(marks: PackedByteArray, across: int, which: String) -> void:
	for lake: Dictionary in lakes():
		if not lake.has(which) or not stands(lake):
			continue
		for piece: Array in _pieces(lake[which]):
			var first: int = piece[0] * across + piece[1]
			var bytes: PackedByteArray = piece[2]
			for i: int in bytes.size():
				if bytes[i] > marks[first + i]:
					marks[first + i] = bytes[i]
