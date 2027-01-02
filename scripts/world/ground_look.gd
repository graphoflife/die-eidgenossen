class_name GroundLook
extends RefCounted
## How much of terrain.gdshader a piece of ground needs. Away from the border, where a place becomes the land around it,
## a part can be left out, and without rock, scree and ice of the maps another one. The picture stays the same, but
## what is left out saves a good third of the time. In doubt a piece gets the full shader.

enum Kind { FULL, INNER, PLAIN }

## Up to this rise (metres for each metre) there is surely no rock: the shader begins at about 0.8, depending on its noise.
const STEEPEST: float = 0.75
## Metres between the points at which the maps are asked, and how far around a piece: their edges wander.
const MAP_STEP: float = 25.0
const MAP_AROUND: float = (CoverMap.WANDER + CoverMap.FRAY) * 0.5 + 40.0
const STONY: Array[CoverMap.Kind] = [CoverMap.Kind.ROCK, CoverMap.Kind.SCREE, CoverMap.Kind.ICE]
const FULL: Shader = preload("res://shaders/terrain.gdshader")

## false = the full shader everywhere, to compare.
static var is_wanted: bool = true
## By Kind; the full one is the file itself.
static var _made: Dictionary[Kind, Shader] = {}
static var _lock := Mutex.new()

var _shape: TerrainShape
var _piece: float
## Pieces near rock, scree or ice of the maps, as column and row.
var _stony: Dictionary[Vector2i, bool] = {}


func _init(shape: TerrainShape, piece: int) -> void:
	_shape = shape
	_piece = piece
	if shape is OpenShape:
		_ask_maps()


## The same file with one word more, so both always stay alike.
static func shader(kind: Kind) -> Shader:
	if kind == Kind.FULL:
		return FULL
	_lock.lock()
	if not _made.has(kind):
		var words: String = "shader_type spatial;\n#define NO_BORDER" + ("\n#define NO_STONE" if kind == Kind.PLAIN else "")
		var made := Shader.new()
		made.code = FULL.code.replace("#include \"include/", "#include \"res://shaders/include/").replace("shader_type spatial;", words)
		_made[kind] = made
	_lock.unlock()
	return _made[kind]


func kind_of(column: int, row: int) -> Kind:
	if not is_wanted:
		return Kind.FULL
	if not _shape.is_true_size():
		return Kind.PLAIN  # no maps, and no border to melt into
	var first := Vector2(column, row) * _piece - Vector2.ONE * TerrainShape.HALF
	var outermost: Vector2 = first.abs().max((first + Vector2.ONE * _piece).abs())
	if maxf(outermost.x, outermost.y) > TerrainShape.HALF - TrueShape.MELT:
		return Kind.FULL
	return Kind.INNER if _stony.has(Vector2i(column, row)) or _is_steep(column, row) else Kind.PLAIN


func _ask_maps() -> void:
	var zero: Vector2 = (_shape as OpenShape).zero
	var around: int = ceili(MAP_AROUND / _piece)
	var reach: float = TerrainShape.HALF + MAP_AROUND
	var found: Dictionary[Vector2i, bool] = {}
	for z: float in range(-reach, reach + MAP_STEP, MAP_STEP):
		for x: float in range(-reach, reach + MAP_STEP, MAP_STEP):
			if STONY.has(CoverMap.kind_at(zero.x + x, zero.y - z)):
				found[Vector2i(((Vector2(x, z) + Vector2.ONE * TerrainShape.HALF) / _piece).floor())] = true
	for cell: Vector2i in found:
		for row: int in range(-around, around + 1):
			for column: int in range(-around, around + 1):
				_stony[cell + Vector2i(column, row)] = true


## Looks at every second point; between two of them only if they lie far apart.
func _is_steep(column: int, row: int) -> bool:
	var width: int = int(_piece)
	var heights: PackedFloat32Array = _shape.heights
	var res: int = TerrainShape.RES
	for z: int in range(0, width, 2):
		var start: int = (row * width + z) * res + column * width
		for at: int in range(start, start + width, 2):
			var here: float = heights[at]
			var east: float = absf(heights[at + 2] - here)
			var south: float = absf(heights[at + 2 * res] - here)
			if east + south <= STEEPEST:
				continue
			east = maxf(absf(heights[at + 1] - here), absf(heights[at + 2] - heights[at + 1]))
			south = maxf(absf(heights[at + res] - here), absf(heights[at + 2 * res] - heights[at + res]))
			if east * east + south * south > STEEPEST * STEEPEST:
				return true
	return false
