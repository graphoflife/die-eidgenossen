class_name StreamNet
extends RefCounted
## All rivers and streams of the country, in the channels they really run in: data/land/streams.land, made by
## tools/cover/make_streams.py ((c) swisstopo). The one door to them; any core may ask. Those of today, in every
## year; canals only since people dug them. The few rivers of rivers.json (Rivers) are left to that file.

const FILE: String = "res://data/land/streams.land"
const LONGEST: float = 2500.0     ## metres of one piece, as there
const CELL: float = 5000.0        ## pieces are sorted by their first point into squares of this size
const CANALS_FROM: int = 1800     ## roughly: hardly any ditch of the map is older

## Bits of the kind of a piece.
const DUG: int = 1
const LAKE_AXIS: int = 2          ## through a lake that does not stand in every year
const IN_RIVERS: int = 4          ## rivers.json has it

## Pictures for the paint of the far land, tiles and steps as in CoverMap: each value knows the nearest river within
## NEAR metres. Red = metres to its middle in steps of 0.25, green = the way there (a full circle, 0 = east, turning
## south), blue = half its width, see WIDE, alpha = there is one.
const NEAR: float = 40.0
const WIDE: float = 8.2           ## half the width is the square of blue (0-1) times this
const TILE_PAINT: int = 4
## A line does not go on further than this past its end, metres.
const PAST: float = 14.0


class Piece:
	var name: int
	var width: float
	var kind: int
	var points: PackedVector2Array   ## metres east and north, LV03, downstream


static var names := PackedStringArray()
static var _data := PackedByteArray()
## Square -> places of its pieces in _data.
static var _cells: Dictionary[Vector2i, PackedInt32Array] = {}
static var _is_read: bool = false
static var _lock := Mutex.new()


static func _read() -> void:
	_lock.lock()
	if not _is_read:
		_data = FileAccess.get_file_as_bytes(FILE)
		if _data.size() > 12:
			var at: int = 8
			for i: int in _data.decode_u32(4):
				names.append(_data.slice(at + 1, at + 1 + _data[at]).get_string_from_utf8())
				at += 1 + _data[at]
			var count: int = _data.decode_u32(at)
			at += 4
			for i: int in count:
				var cell := Vector2i(floori(_data.decode_s32(at + 6) * 0.5 / CELL), floori(_data.decode_s32(at + 10) * 0.5 / CELL))
				if not _cells.has(cell):
					_cells[cell] = PackedInt32Array()
				_cells[cell].append(at)
				at += 14 + (_data[at + 5] - 1) * 4
		_is_read = true
	_lock.unlock()


## Everything that touches this square of Swiss coordinates in the current year, in the order of the file: the
## pieces of one stream follow each other.
static func pieces_in(area: Rect2, without: int = IN_RIVERS) -> Array[Piece]:
	_read()
	if WorldTime.year < CANALS_FROM:
		without |= DUG
	var found: Array[Piece] = []
	var wide: Rect2 = area.grow(LONGEST)
	var places := PackedInt32Array()
	for row: int in range(floori(wide.position.y / CELL), floori(wide.end.y / CELL) + 1):
		for column: int in range(floori(wide.position.x / CELL), floori(wide.end.x / CELL) + 1):
			places.append_array(_cells.get(Vector2i(column, row), PackedInt32Array()))
	places.sort()
	for at: int in places:
		if _data[at + 4] & without:
			continue
		var first := Vector2(_data.decode_s32(at + 6), _data.decode_s32(at + 10))
		if not wide.has_point(first * 0.5):
			continue
		var one := Piece.new()
		one.points.resize(_data[at + 5])
		one.points[0] = first * 0.5
		var box := Rect2(one.points[0], Vector2.ZERO)
		for i: int in range(1, one.points.size()):
			first += Vector2(_data.decode_s16(at + 10 + i * 4), _data.decode_s16(at + 12 + i * 4))
			one.points[i] = first * 0.5
			box = box.expand(one.points[i])
		if not box.intersects(area):
			continue
		one.name = _data.decode_u16(at)
		one.width = _data.decode_u16(at + 2) * 0.1
		one.kind = _data[at + 4]
		if one.kind & LAKE_AXIS and StandingWater.metres_at(one.points[one.points.size() >> 1].x, one.points[one.points.size() >> 1].y) > 0.0:
			continue
		found.append(one)
	return found


# --- For the ground of a place ------------------------------------------------------

const LAID_EVERY: float = 9.0     ## metres between two points of a stream on the ground

## The streams of a square as Rivers, on the ground that height_at(east, north) tells and never uphill.
static func rivers_in(area: Rect2, height_at: Callable) -> Array[Rivers]:
	var found: Array[Rivers] = []
	var run := PackedVector2Array()
	var last: Piece
	for piece: Piece in pieces_in(area) + [null]:
		if last != null and piece != null and piece.name == last.name and piece.width == last.width and piece.points[0] == run[run.size() - 1]:
			run.append_array(piece.points.slice(1))
			last = piece
			continue
		if last != null:
			_lay(found, names[last.name], last.width, run, area, height_at)
		if piece != null:
			run = piece.points.duplicate()
		last = piece
	return found


static func depth_of(width: float) -> float:
	return minf(0.22 + width * 0.05, 2.6)


static func _lay(found: Array[Rivers], called: String, width: float, run: PackedVector2Array, area: Rect2, height_at: Callable) -> void:
	var points: Array[Array] = []
	var level: float = INF
	for i: int in run.size() - 1:
		var parts: int = maxi(ceili(run[i].distance_to(run[i + 1]) / LAID_EVERY), 1)
		for k: int in parts + int(i == run.size() - 2):
			var at: Vector2 = run[i].lerp(run[i + 1], float(k) / parts)
			if area.has_point(at):
				# A little under the lowest of the ground around, or the water would lie on it like a carpet.
				level = minf(level, minf(height_at.call(at.x, at.y), height_at.call(at.x + 2.0, at.y - 2.0)) - 0.1)
				points.append([at.x, at.y, level])
			elif not points.is_empty():
				_add(found, called, width, points)
				points = []
				level = INF
	_add(found, called, width, points)


static func _add(found: Array[Rivers], called: String, width: float, points: Array[Array]) -> void:
	if points.size() > 1:
		found.append(Rivers.new({"name": called, "width": width, "depth": depth_of(width), "points": points}))


# --- For the paint from the air -----------------------------------------------------

## One picture in the current year, or null where no river runs.
static func picture(tile: Vector2i) -> Image:
	if not Rect2i(0, 0, CoverMap.COLUMNS, CoverMap.ROWS).has_point(tile):
		return null
	var side: float = CoverMap.TILE * CoverMap.STEP
	var corner := Vector2(TrueHeights.CORNER.x + tile.x * side, TrueHeights.CORNER.y - tile.y * side)
	var area: Rect2 = Rect2(corner.x, corner.y - side, side, side).grow(NEAR)
	var bytes := PackedByteArray()
	bytes.resize(CoverMap.TILE * CoverMap.TILE * TILE_PAINT)
	var nearest := PackedFloat32Array()
	nearest.resize(CoverMap.TILE * CoverMap.TILE)
	nearest.fill(INF)
	var is_empty: bool = true
	for piece: Piece in pieces_in(area):
		is_empty = false
		_paint(bytes, nearest, corner, piece.points, piece.width)
	for river: Rivers in Rivers.valid():
		if river.box.grow(NEAR).intersects(area):
			is_empty = false
			_paint(bytes, nearest, corner, river.points, river.width)
	return null if is_empty else Image.create_from_data(CoverMap.TILE, CoverMap.TILE, false, Image.FORMAT_RGBA8, bytes)


static func _paint(bytes: PackedByteArray, nearest: PackedFloat32Array, corner: Vector2, points: PackedVector2Array, width: float) -> void:
	const SIDE: int = CoverMap.TILE
	const STEP: float = CoverMap.STEP
	var half: float = width * 0.5
	var blue: int = roundi(sqrt(half) / WIDE * 255.0)
	var last: int = points.size() - 2
	for i: int in last + 1:
		# In metres from the corner, to the south, and counted from the middle of the first value.
		var ax: float = points[i].x - corner.x - STEP * 0.5
		var ay: float = corner.y - points[i].y - STEP * 0.5
		var dx: float = points[i + 1].x - points[i].x
		var dy: float = points[i].y - points[i + 1].y
		var length: float = sqrt(dx * dx + dy * dy)
		if length < 0.01:
			continue
		dx /= length
		dy /= length
		var least: float = -PAST if i == 0 else -NEAR
		var most: float = length + (PAST if i == last else NEAR)
		var first_row: int = maxi(ceili((minf(ay, ay + dy * length) - NEAR) / STEP), 0)
		var last_row: int = mini(floori((maxf(ay, ay + dy * length) + NEAR) / STEP), SIDE - 1)
		var first_column: int = maxi(ceili((minf(ax, ax + dx * length) - NEAR) / STEP), 0)
		var last_column: int = mini(floori((maxf(ax, ax + dx * length) + NEAR) / STEP), SIDE - 1)
		for row: int in range(first_row, last_row + 1):
			var y: float = row * STEP - ay
			for column: int in range(first_column, last_column + 1):
				var x: float = column * STEP - ax
				var along: float = x * dx + y * dy
				if along < least or along > most:
					continue
				var across: float = y * dx - x * dy
				var beside: float = along - clampf(along, 0.0, length)
				var away: float = sqrt(across * across + beside * beside) - half
				var at: int = row * SIDE + column
				if away < nearest[at] and away < NEAR:
					nearest[at] = away
					# The way from here to the line: straight across it.
					var turn: float = atan2(-dx, dy) if across > 0.0 else atan2(dx, -dy)
					bytes[at * 4] = mini(roundi(absf(across) * 4.0), 255)
					bytes[at * 4 + 1] = posmod(roundi(turn / TAU * 256.0), 256)
					bytes[at * 4 + 2] = blue
					bytes[at * 4 + 3] = 255
