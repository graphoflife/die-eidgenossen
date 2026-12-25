class_name DrawnGround
extends RefCounted
## Tells plant shaders which mesh terrain.gd shows where, so that roots stand
## exactly on the drawn ground. Belongs to shaders/include/drawn_ground.gdshaderinc.

## The same as chunk_size, reaches and skirt_depth in terrain.gd.
const PIECE_SIZE: int = 64
const REACHES := Vector2(125.0, 300.0)
const SKIRT: float = 8.0

static var _table: ImageTexture
static var _table_of: TerrainShape
static var _lock := Mutex.new()


static func use(material: ShaderMaterial, shape: TerrainShape) -> void:
	_lock.lock()
	if _table_of != shape:
		_table = _make_table(shape)
		_table_of = shape
	var table: ImageTexture = _table
	_lock.unlock()
	material.set_shader_parameter(&"height_tex", shape.height_texture)
	material.set_shader_parameter(&"pieces_tex", table)
	material.set_shader_parameter(&"reaches", REACHES)


## Called when the world leaves, so nothing is left over at the end.
static func forget() -> void:
	_table = null
	_table_of = null


## Height of the finest net, which shows near the player. Lying things follow
## its triangles.
static func near_height(shape: TerrainShape, at: Vector2) -> float:
	var last: float = TerrainShape.RES - 1.001
	var grid: Vector2 = (at + Vector2.ONE * TerrainShape.HALF).clamp(Vector2.ZERO, Vector2(last, last))
	var part: Vector2 = grid - grid.floor()
	var i: int = int(grid.y) * TerrainShape.RES + int(grid.x)
	var right: float = shape.heights[i + 1]
	var below: float = shape.heights[i + TerrainShape.RES]
	if part.x + part.y < 1.0:
		var here: float = shape.heights[i]
		return here + (right - here) * part.x + (below - here) * part.y
	var far: float = shape.heights[i + TerrainShape.RES + 1]
	return far + (below - far) * (1.0 - part.x) + (right - far) * (1.0 - part.y)


static func _make_table(shape: TerrainShape) -> ImageTexture:
	var pieces: int = roundi(TerrainShape.SIZE / PIECE_SIZE)
	var image: Image = Image.create_empty(pieces, pieces, false, Image.FORMAT_RF)
	for row: int in pieces:
		for column: int in pieces:
			image.set_pixel(column, row, Color(_middle_height(shape, column, row), 0.0, 0.0))
	return ImageTexture.create_from_image(image)


## Middle of the box of a piece, from where terrain.gd measures its distance.
static func _middle_height(shape: TerrainShape, column: int, row: int) -> float:
	var low: float = INF
	var high: float = -INF
	for z: int in range(0, PIECE_SIZE + 1, 2):
		var start: int = (row * PIECE_SIZE + z) * TerrainShape.RES + column * PIECE_SIZE
		for x: int in range(0, PIECE_SIZE + 1, 2):
			var y: float = shape.heights[start + x]
			low = minf(low, y)
			high = maxf(high, y)
	return (low + high - SKIRT) * 0.5
