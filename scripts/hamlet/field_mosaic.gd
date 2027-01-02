class_name FieldMosaic
extends RefCounted
## The farmed land of a hamlet: pastures, hay meadows and a few small fields.
## Each piece grows from a point until it meets its neighbours, so all of them
## fit together like land that was divided long ago. Hay is cut into long strips,
## one for each household. Terrain and grass read the picture, see tended.gdshaderinc.
## Which piece carries what: FarmRule.

## WILD belongs to nobody: wood, rock, gravel, bog, and grass too far from any farm.
enum Kind { PASTURE, HAY, GRAIN, WILD }

## Metres per pixel of the picture.
const STEP: float = 1.0
## Pieces end at the latest here, metres from their point: straight edges, no circles.
const REACH: float = 47.0
## Rough grass along the borders of pieces, half its width.
const BALK: float = 1.7
## The same between two strips.
const STRIP_BALK: float = 0.9
const STRIP_WIDTH := Vector2(10.0, 17.0)
## Metres between two points along a border.
const BORDER_STEP: float = 1.7
## Borders wind by so many metres.
const WINDING: float = 2.6
## Pieces are looked up in squares of this size, metres.
const TILE: float = 32.0
## Around a ploughed field the grass stands as on a headland: a little of a hay meadow.
const HEADLAND: float = 0.45

## Point of each piece, and what grows there.
var spots := PackedVector2Array()
var kinds: Array[Kind] = []
## 1 = the strips of this piece run across `along`.
var turned := PackedByteArray()
## Numbers of two neighbours with a hedge or a rail fence between them.
var hedged: Array[Vector2i] = []
var fenced: Array[Vector2i] = []
## The way most strips go, and how much longer than wide the pieces are.
var along := Vector2(0.0, 1.0)
var stretch: float = 1.45

var _winding := FastNoiseLite.new()
var _side: int = 0
var _rows: Array[PackedByteArray] = []
## The points in a land that is turned and pressed together, so pieces come out long.
var _pressed := PackedVector2Array()
## For each tile the points that can be nearest or second there, and is any of them farmed?
var _tiles: Array[PackedInt32Array] = []
var _farmed := PackedByteArray()


func _init() -> void:
	_winding.seed = 1433
	_winding.frequency = 0.017


func add(spot: Vector2, kind: Kind, across: bool) -> void:
	spots.append(spot)
	kinds.append(kind)
	turned.append(int(across))


func count() -> int:
	return spots.size()


## The way the strips of a piece run.
func strips_along(piece: int) -> Vector2:
	return along.orthogonal() if turned[piece] == 1 else along


## Red: grazed. Green: hay. Blue: ploughed. Alpha: tone of the strip.
func paint() -> Image:
	_side = int(TerrainShape.SIZE / STEP)
	_rows.resize(_side)
	Ahead.compute(_paint_row, _side)
	var bytes := PackedByteArray()
	for row: PackedByteArray in _rows:
		bytes.append_array(row)
	_rows.clear()
	return Image.create_from_data(_side, _side, false, Image.FORMAT_RGBA8, bytes)


func press(at: Vector2) -> Vector2:
	return Vector2(at.dot(along.orthogonal()), at.dot(along) / stretch)


func unpress(at: Vector2) -> Vector2:
	return along.orthogonal() * at.x + along * at.y * stretch


## Call when all points are known: now nearest_two() can be asked, from any core.
func settle() -> void:
	_pressed.clear()
	for spot: Vector2 in spots:
		_pressed.append(press(spot))
	var wide: int = int(TerrainShape.SIZE / TILE)
	_tiles.clear()
	_tiles.resize(wide * wide)
	Ahead.compute(_list_tiles.bind(wide), wide)
	note_kinds()


## Call again when a kind has changed.
func note_kinds() -> void:
	_farmed.resize(_tiles.size())
	for tile: int in _tiles.size():
		_farmed[tile] = 0
		for i: int in _tiles[tile]:
			if kinds[i] != Kind.WILD:
				_farmed[tile] = 1
				break


func _list_tiles(row: int, wide: int) -> void:
	const AROUND: float = TILE * 0.71 + WINDING * 1.5
	for column: int in wide:
		var middle: Vector2 = press((Vector2(column, row) + Vector2.ONE * 0.5) * TILE - Vector2.ONE * TerrainShape.HALF)
		var near: float = INF
		var next: float = INF
		for at: Vector2 in _pressed:
			var off: float = at.distance_to(middle)
			if off < near:
				next = near
				near = off
			elif off < next:
				next = off
		var found := PackedInt32Array()
		for i: int in _pressed.size():
			if _pressed[i].distance_to(middle) <= next + AROUND * 2.0:
				found.append(i)
		_tiles[row * wide + column] = found


func _paint_row(row: int) -> void:
	var bytes := PackedByteArray()
	bytes.resize(_side * 4)
	var wide: int = int(TerrainShape.SIZE / TILE)
	@warning_ignore("integer_division")
	var first_tile: int = mini(int(row * STEP / TILE), wide - 1) * wide
	for column: int in _side:
		if _farmed[first_tile + mini(int(column * STEP / TILE), wide - 1)] == 0:
			continue
		var at: Vector2 = (Vector2(column, row) + Vector2.ONE * 0.5) * STEP - Vector2.ONE * TerrainShape.HALF
		var here: Vector3 = nearest_two(at)
		if here.x < 0.0 or kinds[int(here.x)] == Kind.WILD:
			continue
		var piece: int = int(here.x)
		var share: float = smoothstep(REACH, REACH - BALK, here.y) * smoothstep(0.0, BALK, here.z)
		if share <= 0.0:
			continue
		var tone: float = _luck(piece, 0)
		if kinds[piece] == Kind.HAY:
			var strip: Vector2 = hay_strip(piece, at)
			tone = hay_tone(piece, strip.x)
			share *= smoothstep(0.0, STRIP_BALK, strip.y)
		elif kinds[piece] == Kind.GRAIN:
			bytes[column * 4 + 2] = int(share * 255.0)
			share *= HEADLAND
			tone = 0.5
		bytes[column * 4 + (0 if kinds[piece] == Kind.PASTURE else 1)] = int(share * 255.0)
		bytes[column * 4 + 3] = int(tone * 255.0)
	_rows[row] = bytes


## Number of the hay strip at a spot, and metres to its edge.
func hay_strip(piece: int, at: Vector2) -> Vector2:
	var wide: float = lerpf(STRIP_WIDTH.x, STRIP_WIDTH.y, _luck(piece, 1))
	var across: float = (at + _wind(at) - spots[piece]).dot(strips_along(piece).orthogonal()) / wide + 100.5
	return Vector2(floorf(across), (0.5 - absf(fposmod(across, 1.0) - 0.5)) * wide)


## Three tones in turn, so that neighbours always differ: 0 = stands high, 1 = mown.
func hay_tone(piece: int, strip: float) -> float:
	return [0.0, 1.0, 0.5][(int(strip) + piece) % 3]


## Always the same number 0-1 for the same strip.
func _luck(piece: int, strip: int) -> float:
	return fposmod(sin(piece * 12.9898 + strip * 78.233) * 43758.5453, 1.0)


## Number of the piece (-1 = none), metres to its point along the longer side,
## and metres to its border.
func nearest_two(at: Vector2) -> Vector3:
	var wide: int = int(TerrainShape.SIZE / TILE)
	var tile := Vector2i(((at + Vector2.ONE * TerrainShape.HALF) / TILE).clampf(0.0, wide - 1.0))
	at = press(at + _wind(at))
	var first: int = -1
	var second: int = -1
	var near: float = INF
	var next: float = INF
	for i: int in _tiles[tile.y * wide + tile.x]:
		var off: float = at.distance_squared_to(_pressed[i])
		if off < near:
			next = near
			second = first
			near = off
			first = i
		elif off < next:
			next = off
			second = i
	if first < 0:
		return Vector3(-1.0, INF, 0.0)
	var border: float = INF if second < 0 else (next - near) * 0.5 / maxf(_pressed[first].distance_to(_pressed[second]), 0.1)
	var aside: Vector2 = (at - _pressed[first]).abs()
	return Vector3(first, maxf(aside.x, aside.y), border)


func _wind(at: Vector2) -> Vector2:
	return Vector2(_winding.get_noise_2d(at.x, at.y), _winding.get_noise_2d(at.x + 400.0, at.y - 300.0)) * WINDING


## Pairs of pieces with a real border between them, the smaller number first.
func neighbours() -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for a: int in spots.size():
		for b: int in range(a + 1, spots.size()):
			var between: float = _pressed[a].distance_squared_to(_pressed[b])
			if between > REACH * REACH * 4.0:
				continue
			var middle: Vector2 = (_pressed[a] + _pressed[b]) * 0.5
			var alone: bool = true
			for i: int in _pressed.size():
				if i != a and i != b and _pressed[i].distance_squared_to(middle) < between * 0.25:
					alone = false
					break
			if alone:
				found.append(Vector2i(a, b))
	return found


## Points along the winding border between two pieces, BORDER_STEP apart.
func border_line(pair: Vector2i) -> PackedVector2Array:
	var found := PackedVector2Array()
	var a: Vector2 = _pressed[pair.x]
	var b: Vector2 = _pressed[pair.y]
	var way: Vector2 = unpress((b - a).orthogonal()).normalized()
	for i: int in range(-45, 46):
		var straight: Vector2 = unpress((a + b) * 0.5) + way * (i * BORDER_STEP)
		# Back to where the winding border really runs.
		var at: Vector2 = straight
		for turn: int in 3:
			at = straight - _wind(at)
		var here: Vector3 = nearest_two(at)
		if here.z < 0.7 and (int(here.x) == pair.x or int(here.x) == pair.y) and here.y < REACH:
			found.append(at)
	return found
