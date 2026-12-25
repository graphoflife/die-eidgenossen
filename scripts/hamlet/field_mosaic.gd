class_name FieldMosaic
extends RefCounted
## The farmed land of a hamlet: pastures, hay meadows and a few small fields.
## Each piece grows from a point until it meets its neighbours, so all of them
## fit together like land that was divided long ago. Hay and grain are cut into
## long strips, one for each household. Along chosen borders stands a hedge. Terrain and grass read the picture, see tended.gdshaderinc.

enum Kind { PASTURE, HAY, GRAIN }

## Metres per pixel of the picture.
const STEP: float = 1.0
## Pieces end at the latest here, metres from their point: straight edges, no circles.
const REACH: float = 47.0
## Rough grass along the borders of pieces, half its width.
const BALK: float = 1.7
## The same between two strips.
const STRIP_BALK: float = 0.9
const STRIP_WIDTH := Vector2(10.0, 17.0)
const HEDGE_STEP: float = 1.7
## Borders wind by so many metres.
const WINDING: float = 2.6
## Pieces are looked up in squares of this size, metres.
const TILE: float = 32.0

## Point of each piece, and what grows there.
var spots := PackedVector2Array()
var kinds: Array[Kind] = []
## Numbers of two neighbours with a hedge between them.
var hedged: Array[Vector2i] = []
## The way the ploughs go, and how much longer than wide the pieces are.
var along := Vector2(0.0, 1.0)
var stretch: float = 1.45

var _winding := FastNoiseLite.new()
var _side: int = 0
var _rows: Array[PackedByteArray] = []
## The points in a land that is turned and pressed together, so pieces come out long.
var _pressed := PackedVector2Array()
var _tiles: Array[PackedInt32Array] = []


func _init() -> void:
	_winding.seed = 1433
	_winding.frequency = 0.017


## Red: grazed. Green: hay. Blue: grain. Alpha: tone of the strip, 0-0.45 where
## the furrows follow `along`, 0.55-1 where they cross it.
func paint() -> Image:
	_prepare()
	_side = int(TerrainShape.SIZE / STEP)
	_rows.resize(_side)
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(_paint_row, _side))
	var bytes := PackedByteArray()
	for row: PackedByteArray in _rows:
		bytes.append_array(row)
	_rows.clear()
	return Image.create_from_data(_side, _side, false, Image.FORMAT_RGBA8, bytes)


func _press(at: Vector2) -> Vector2:
	return Vector2(at.dot(along.orthogonal()), at.dot(along) / stretch)


func _unpress(at: Vector2) -> Vector2:
	return along.orthogonal() * at.x + along * at.y * stretch


## For each tile the points that can matter there.
func _prepare() -> void:
	if not _pressed.is_empty():
		return
	for spot: Vector2 in spots:
		_pressed.append(_press(spot))
	var count: int = int(TerrainShape.SIZE / TILE)
	for tile: int in count * count:
		@warning_ignore("integer_division")
		var middle: Vector2 = (Vector2(tile % count, tile / count) + Vector2.ONE * 0.5) * TILE - Vector2.ONE * TerrainShape.HALF
		var near := PackedInt32Array()
		for i: int in spots.size():
			if spots[i].distance_to(middle) < REACH * stretch * 2.0 + TILE:
				near.append(i)
		_tiles.append(near)


func _paint_row(row: int) -> void:
	var bytes := PackedByteArray()
	bytes.resize(_side * 4)
	for column: int in _side:
		var at: Vector2 = (Vector2(column, row) + Vector2.ONE * 0.5) * STEP - Vector2.ONE * TerrainShape.HALF
		var here: Vector3 = _nearest_two(at)
		if here.x < 0.0:
			continue
		var piece: int = int(here.x)
		var share: float = smoothstep(REACH, REACH - BALK, here.y) * smoothstep(0.0, BALK, here.z)
		var crosses: bool = piece % 3 == 1
		var tone: float = _luck(piece, 0)
		if kinds[piece] != Kind.PASTURE and share > 0.0:
			at += _wind(at)
			var wide: float = lerpf(STRIP_WIDTH.x, STRIP_WIDTH.y, _luck(piece, 1))
			var across: float = (at - spots[piece]).dot(along if crosses else along.orthogonal()) / wide + 100.5
			# Three tones in turn, so that neighbours always differ.
			tone = [0.0, 1.0, 0.5][(int(across) + piece) % 3]
			share *= smoothstep(0.0, STRIP_BALK, (0.5 - absf(fposmod(across, 1.0) - 0.5)) * wide)
		if share > 0.0:
			bytes[column * 4 + int(kinds[piece])] = int(share * 255.0)
			bytes[column * 4 + 3] = int((tone * 0.45 + (0.55 if crosses else 0.0)) * 255.0)
	_rows[row] = bytes


## Always the same number 0-1 for the same strip.
func _luck(piece: int, strip: int) -> float:
	return fposmod(sin(piece * 12.9898 + strip * 78.233) * 43758.5453, 1.0)


## Number of the piece (-1 = none), metres to its point along the longer side,
## and metres to its border.
func _nearest_two(at: Vector2) -> Vector3:
	var count: int = int(TerrainShape.SIZE / TILE)
	var tile := Vector2i(((at + Vector2.ONE * TerrainShape.HALF) / TILE).clampf(0.0, count - 1.0))
	at = _press(at + _wind(at))
	var first: int = -1
	var second: int = -1
	var near: float = INF
	var next: float = INF
	for i: int in _tiles[tile.y * count + tile.x]:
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


## Where the bushes of all hedges stand.
func hedges() -> PackedVector2Array:
	_prepare()
	var found := PackedVector2Array()
	for pair: Vector2i in hedged:
		var a: Vector2 = _pressed[pair.x]
		var b: Vector2 = _pressed[pair.y]
		var way: Vector2 = _unpress((b - a).orthogonal()).normalized()
		for i: int in range(-45, 46):
			var straight: Vector2 = _unpress((a + b) * 0.5) + way * (i * HEDGE_STEP)
			# Back to where the winding border really runs.
			var at: Vector2 = straight
			for turn: int in 3:
				at = straight - _wind(at)
			var here: Vector3 = _nearest_two(at)
			if here.z < 0.7 and (int(here.x) == pair.x or int(here.x) == pair.y) and here.y < REACH:
				found.append(at)
	return found
