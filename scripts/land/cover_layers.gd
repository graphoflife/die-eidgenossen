class_name CoverLayers
extends RefCounted
## Brings the cover maps (CoverMap) around a flier to a shader with cover_map.gdshaderinc: nine
## pictures of 25.6 km, loaded on another core, one per frame handed over.

const ACROSS: int = 3
const NOWHERE := Vector2i(-99, -99)

static var _far: ImageTexture

@export var fade_seconds: float = 1.5

var _picture: LayerStack
var _water: LayerStack
var _streams: LayerStack
var _none: Image
var _no_stream: Image
## Lakes come and go with the years.
var _year: int = WorldTime.year
var _there: Array[Vector2i] = []
var _task: int = -1
var _asked := NOWHERE
## The pictures of the tile that was asked for, once the task is done: cover, water, streams.
var _made: Array[Image] = []
var _counts: float = 0.0
## What the material was told last; telling it again every frame is dear.
var _told: Array = []


func _init() -> void:
	_there.resize(ACROSS * ACROSS)
	_there.fill(NOWHERE)


func _notification(what: int) -> void:
	# Own functions can no longer be called here.
	if what == NOTIFICATION_PREDELETE and _task >= 0:
		Ahead.wait_for(_task)


## zero: Swiss coordinates of x = 0, z = 0. Every frame.
func follow(at: Vector3, zero: Vector2, materials: Array[ShaderMaterial], delta: float) -> void:
	if _picture == null:
		_picture = LayerStack.make(CoverMap.TILE, ACROSS * ACROSS, Image.FORMAT_L8)
		_water = LayerStack.make(CoverMap.TILE, ACROSS * ACROSS, Image.FORMAT_L8)
		_streams = LayerStack.make(CoverMap.TILE, ACROSS * ACROSS, Image.FORMAT_RGBA8)
		_task = Ahead.add(_begin)
		return
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task):
			return
		Ahead.wait_for(_task)
		_task = -1
		if _asked != NOWHERE:
			var layer: int = _asked.x % ACROSS + ACROSS * (_asked.y % ACROSS)
			_picture.put(_made[0] if _made[0] != null else _none, layer)
			_water.put(_made[1] if _made[0] != null and _made[1] != null else _none, layer)
			_streams.put(_made[2] if _made[2] != null else _no_stream, layer)
			_there[layer] = _asked
			_asked = NOWHERE
	if _year != WorldTime.year:
		_year = WorldTime.year
		_there.fill(NOWHERE)
	var middle: Vector2i = CoverMap.tile_at(zero.x + at.x, zero.y - at.z)
	for off: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
		var tile: Vector2i = middle + off
		if tile.x < 0 or tile.y < 0 or tile.x >= CoverMap.COLUMNS or tile.y >= CoverMap.ROWS or _there.has(tile):
			continue
		_asked = tile
		_made = []
		_task = Ahead.add(CoverLayers._paint.bind(tile, _made))
		break
	if _there.has(middle) or not Rect2i(0, 0, CoverMap.COLUMNS, CoverMap.ROWS).has_point(middle):
		_counts = move_toward(_counts, 1.0, delta / fade_seconds)
	_tell(materials, zero, middle)


## Another land goes on with it, which knows nothing of it yet.
func hand_over() -> CoverLayers:
	_told = []
	return self


func is_complete() -> bool:
	return _counts >= 1.0 and _task < 0


## RULE: a task of the pool never holds a RefCounted that waits for it at its own end (no lambda with own variables in it).
## The pool keeps the task until somebody has waited, so that end never came, and at the end of the game it crashed.
static func _paint(tile: Vector2i, into: Array[Image]) -> void:
	into.assign([CoverMap.picture(tile), StandingWater.picture(tile), StreamNet.picture(tile)])


func _begin() -> void:
	_none = Image.create_empty(CoverMap.TILE, CoverMap.TILE, false, Image.FORMAT_L8)
	_no_stream = Image.create_empty(CoverMap.TILE, CoverMap.TILE, false, Image.FORMAT_RGBA8)
	if _far == null:
		var far: Image = (load(CoverMap.FOLDER + "today_far.png") as Image).duplicate()
		far.convert(Image.FORMAT_L8)
		_far = ImageTexture.create_from_image(far)


func _tell(materials: Array[ShaderMaterial], zero: Vector2, middle: Vector2i) -> void:
	# Counted from a corner near by; the shader finds the layer by the rest of a division by ACROSS.
	var first := Vector2i(floori((middle.x - 1) / float(ACROSS)), floori((middle.y - 1) / float(ACROSS))) * ACROSS
	var there := PackedVector2Array()
	for tile: Vector2i in _there:
		there.append(Vector2(tile - first))
	var side: float = CoverMap.TILE * CoverMap.STEP
	if not _told.is_empty() and _told[0] == there and _told[1] == first and _told[2] == zero and _told[3] == _counts and _told[4] == materials.size():
		return
	_told = [there, first, zero, _counts, materials.size()]
	var corner := Vector2(TrueHeights.CORNER.x + first.x * side - zero.x, zero.y - TrueHeights.CORNER.y + first.y * side)
	for material: ShaderMaterial in materials:
		material.set_shader_parameter(&"cover_tiles", _picture)
		material.set_shader_parameter(&"water_tiles", _water)
		material.set_shader_parameter(&"stream_tiles", _streams)
		material.set_shader_parameter(&"cover_far", _far)
		material.set_shader_parameter(&"cover_there", there)
		material.set_shader_parameter(&"cover_first", Vector2(first))
		material.set_shader_parameter(&"cover_corner", corner)
		material.set_shader_parameter(&"cover_counts", _counts)
