class_name CoverMap
extends RefCounted
## What lies where in the country, from the maps of today (swissTLMRegio, (c) swisstopo): the one
## door to them. kind_at() and share_at() from any core. The maps give the large shapes; the ragged
## edges, ledges and single trees between them are made by rules, here and in cover_map.gdshaderinc.
## Pictures made by tools/cover/make_cover.py.

enum Kind { OPEN, WOOD, ROCK, SCREE, ICE, BOG, ORCHARD, VINES, SETTLED, TOWN, LAKE, RESERVOIR }

const FOLDER: String = "res://data/land/cover/"
const TILE: int = 1024          ## values along one side of a picture
const STEP: float = 25.0        ## metres between two values
const COLUMNS: int = 15
const ROWS: int = 10
const KEEPS: int = 24           ## pictures in memory, 1 MB each
## Edges wander by so many metres, as WANDER in cover_map.gdshaderinc.
const WANDER: float = 60.0
## They also fold over themselves so far, so that groups of trees stand before a wood; as FRAY there.
const FRAY: float = 190.0

## false = only the old rules, to compare.
static var is_wanted: bool = true
static var _tiles: Dictionary[Vector3i, PackedByteArray] = {}
static var _order: Array[Vector3i] = []
static var _lock := Mutex.new()


static func has(east: float, north: float) -> bool:
	return Rect2i(0, 0, COLUMNS, ROWS).has_point(tile_at(east, north))


## Column and row of the picture for a point in Swiss coordinates (LV03).
static func tile_at(east: float, north: float) -> Vector2i:
	return Vector2i(((Vector2(east, -north) - Vector2(TrueHeights.CORNER.x, -TrueHeights.CORNER.y)) / (TILE * STEP)).floor())


## The picture itself in the current year, one byte per value; empty outside of the map.
static func picture(tile: Vector2i) -> Image:
	var path: String = FOLDER + "today_%d_%d.png" % [tile.x, tile.y]
	if not Rect2i(0, 0, COLUMNS, ROWS).has_point(tile) or not ResourceLoader.exists(path):
		return null
	var image: Image = (load(path) as Image).duplicate()
	image.convert(Image.FORMAT_L8)
	var kinds: PackedByteArray = image.get_data()
	StandingWater.dry_out(tile, kinds)
	return Image.create_from_data(TILE, TILE, false, Image.FORMAT_L8, kinds)


static func _values(tile: Vector2i) -> PackedByteArray:
	var key := Vector3i(tile.x, tile.y, WorldTime.year)
	_lock.lock()
	var found: PackedByteArray = _tiles.get(key, PackedByteArray())
	_lock.unlock()
	if not found.is_empty():
		return found
	var image: Image = picture(tile)
	if image == null:
		return found
	found = image.get_data()
	_lock.lock()
	if not _tiles.has(key):
		_tiles[key] = found
		_order.append(key)
		if _order.size() > KEEPS:
			_tiles.erase(_order.pop_front())
	_lock.unlock()
	return found


static func _value(column: int, row: int) -> int:
	var tile := Vector2i(floori(column / float(TILE)), floori(row / float(TILE)))
	var values: PackedByteArray = _values(tile)
	return Kind.OPEN if values.is_empty() else values[(row - tile.y * TILE) * TILE + column - tile.x * TILE]


## The kind the map gives for the nearest value.
static func kind_at(east: float, north: float) -> int:
	return _value(floori((east - TrueHeights.CORNER.x) / STEP), floori((TrueHeights.CORNER.y - north) / STEP))


## 0-1: how much of the land around this point is of this kind.
static func share_at(east: float, north: float, kind: Kind) -> float:
	return share_of(east, north, 1 << kind)


## The same for several kinds together, kinds = one bit for each. All four values nearly always lie in one picture.
static func share_of(east: float, north: float, kinds: int) -> float:
	var column: float = (east - TrueHeights.CORNER.x) / STEP - 0.5
	var row: float = (TrueHeights.CORNER.y - north) / STEP - 0.5
	var x: int = floori(column)
	var y: int = floori(row)
	var tile := Vector2i(floori(x / float(TILE)), floori(y / float(TILE)))
	var at := Vector2i(x - tile.x * TILE, y - tile.y * TILE)
	var first: int
	var second: int
	var third: int
	var fourth: int
	if at.x < TILE - 1 and at.y < TILE - 1:
		var values: PackedByteArray = _values(tile)
		if values.is_empty():
			return float(kinds & 1)
		var i: int = at.y * TILE + at.x
		first = values[i]
		second = values[i + 1]
		third = values[i + TILE]
		fourth = values[i + TILE + 1]
	else:
		first = _value(x, y)
		second = _value(x + 1, y)
		third = _value(x, y + 1)
		fourth = _value(x + 1, y + 1)
	var a: float = lerpf(float(kinds >> first & 1), float(kinds >> second & 1), column - x)
	var b: float = lerpf(float(kinds >> third & 1), float(kinds >> fourth & 1), column - x)
	return lerpf(a, b, row - y)
