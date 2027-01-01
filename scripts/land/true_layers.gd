class_name TrueLayers
extends Node
## Brings the measured heights (TrueHeights) around a flier onto the graphics card, for
## shaders/include/true_land.gdshaderinc: up to 3 x 3 tiles of each level. Other cores work the
## tiles out, one per frame is handed over, and each fades in, so nothing jumps.
## Hangs below FarLand, which calls follow().

const ACROSS: int = 3
const LAYERS: int = TrueHeights.LEVELS * ACROSS * ACROSS
const NOTHING := Vector4(-9999.0, -9999.0, 0.0, 0.0)

## A tile of a level is wanted when it is nearer than this, metres; level 0 (every 2 m) first.
@export var reach: PackedFloat32Array = [650.0, 1400.0, 4000.0, 8000.0, 16000.0, 32000.0]
@export var ahead_seconds: float = 2.5
@export var fade_seconds: float = 0.6
@export var tasks_at_once: int = 2

## Counts the tiles of the middle levels that have come in: then the relief is worth painting again.
var stamp: int = 0
## Milliseconds of the main thread in the longest frame, for tests.
var longest_ms: float = 0.0

var _heights: TrueHeights = TrueHeights.shared()
var _picture: LayerStack
## Material -> its zero in Swiss coordinates; INF = the one of the flier, which moves.
var _materials: Dictionary[ShaderMaterial, Vector2] = {}
## What lies in each layer, and how far it has faded in (z).
var _table: Array[Vector4] = []
var _tasks: Dictionary[Vector3i, int] = {}
var _done: Array[Array] = []
var _lock := Mutex.new()
var _counts: float = 0.0
var _leaving: bool = false
var _zero := Vector2.ZERO
var _is_complete: bool = false
## What each material was told last: telling it again costs the engine more than all the rest here.
var _told: Dictionary[ShaderMaterial, Array] = {}


## Is there anything to show, and a card to show it?
static func are_there() -> bool:
	return TrueHeights.shared() != null and DisplayServer.get_name() != "headless"


func _init() -> void:
	_table.resize(LAYERS)
	_table.fill(NOTHING)


func _exit_tree() -> void:
	for tile: Vector3i in _tasks:
		Ahead.wait_for(_tasks[tile])
	_tasks.clear()


## This material shows the heights from now on.
func serve(material: ShaderMaterial, zero: Vector2 = Vector2.INF) -> void:
	_materials[material] = zero
	_tell(material)


func leave_out(material: ShaderMaterial) -> void:
	_materials.erase(material)
	_told.erase(material)


## All tiles that are wanted here lie on the card.
func is_complete() -> bool:
	return _is_complete and _counts >= 1.0


func has_faded_in() -> bool:
	return _counts >= 1.0


## The coarser heights come back softly.
func leave() -> void:
	_leaving = true


## at in the world, zero in Swiss coordinates; every frame.
func follow(at: Vector3, velocity: Vector3, zero: Vector2, delta: float) -> void:
	var began: int = Time.get_ticks_usec()
	if _picture == null:
		_picture = LayerStack.make(TrueHeights.SIDE, LAYERS, Image.FORMAT_RF)
	_zero = zero
	_put_up()
	var next: Vector3 = at + velocity * ahead_seconds
	_want(Vector2(zero.x + at.x, zero.y - at.z), Vector2(zero.x + next.x, zero.y - next.z), at.y + TrueShape.SEA_LEVEL_OF_ZERO)
	for i: int in LAYERS:
		if _table[i].w > 0.0 and _table[i].z < 1.0:
			_table[i].z = minf(_table[i].z + delta / fade_seconds, 1.0)
	_counts = move_toward(_counts, 0.0 if _leaving or not _has_ground(at, zero) else 1.0, delta / 1.2)
	for material: ShaderMaterial in _materials:
		_tell(material)
	longest_ms = maxf(longest_ms, (Time.get_ticks_usec() - began) / 1000.0)


## The first tiles fade in together, not one by one.
func _has_ground(at: Vector3, zero: Vector2) -> bool:
	if _counts > 0.0:
		return true
	var tile: Vector3i = TrueHeights.tile_at(zero.x + at.x, zero.y - at.z, TrueHeights.BLOCK)
	return not _heights.has_tile(tile) or _lies(tile)


static func _layer_of(tile: Vector3i) -> int:
	return tile.z * ACROSS * ACROSS + posmod(tile.x, ACROSS) + ACROSS * posmod(tile.y, ACROSS)


func _lies(tile: Vector3i) -> bool:
	var there: Vector4 = _table[_layer_of(tile)]
	return there.w > 0.0 and there.x == tile.x and there.y == tile.y


## Metres from a point to a tile, 0 inside.
static func _away(tile: Vector3i, point: Vector2) -> float:
	var side: float = TrueHeights.side_of(tile.z)
	var low := Vector2(TrueHeights.CORNER.x + tile.x * side, TrueHeights.CORNER.y - (tile.y + 1) * side)
	return point.distance_to(point.clamp(low, low + Vector2(side, side)))


## Coarse tiles first: without them the finer ones cannot be worked out.
func _want(here: Vector2, next: Vector2, height: float) -> void:
	_is_complete = true
	var ground: float = _heights.height_if_there(here.x, here.y)
	var up: float = maxf(height - ground, 0.0) if not is_nan(ground) else 0.0
	for level: int in range(TrueHeights.LEVELS - 1, -1, -1):
		if level < TrueHeights.LEVELS - 1 and up > reach[level]:
			break
		var middle: Vector3i = TrueHeights.tile_at(next.x, next.y, level)
		for y: int in range(-1, 2):
			for x: int in range(-1, 2):
				var tile: Vector3i = middle + Vector3i(x, y, 0)
				if _lies(tile) or not _heights.has_tile(tile) or minf(_away(tile, here), _away(tile, next)) > reach[level]:
					continue
				_is_complete = false
				if _tasks.size() < tasks_at_once and not _tasks.has(tile):
					_tasks[tile] = Ahead.add(_work_out.bind(tile), true, "true heights")


## On another core.
func _work_out(tile: Vector3i) -> void:
	var points: PackedFloat32Array = _heights.raster(tile)
	var image: Image = null
	if points.size() == TrueHeights.SIDE * TrueHeights.SIDE:
		image = Image.create_from_data(TrueHeights.SIDE, TrueHeights.SIDE, false, Image.FORMAT_RF, points.to_byte_array())
	_lock.lock()
	_done.append([tile, image])
	_lock.unlock()


func _put_up() -> void:
	_lock.lock()
	var one: Array = _done.pop_front() if not _done.is_empty() else []
	_lock.unlock()
	if one.is_empty():
		return
	var tile: Vector3i = one[0]
	# Handed over to the land of the next place it has waited for all of them already.
	if _tasks.has(tile):
		Ahead.wait_for(_tasks[tile])
		_tasks.erase(tile)
	if one[1] == null:
		return
	var layer: int = _layer_of(tile)
	_picture.put(one[1], layer)
	_table[layer] = Vector4(tile.x, tile.y, 0.0, 1.0)
	if tile.z == 2 or tile.z == 3:
		stamp += 1


func _tell(material: ShaderMaterial) -> void:
	if _picture == null:
		return
	var zero: Vector2 = _zero if _materials[material] == Vector2.INF else _materials[material]
	# Counted from a corner near by, or the numbers get coarse.
	var far: int = TrueHeights.LEVELS - 1
	var base: Vector3i = TrueHeights.tile_at(zero.x, zero.y, far)
	# The shader finds the layer by the rest of a division by ACROSS.
	base -= Vector3i(posmod(base.x, ACROSS), posmod(base.y, ACROSS), 0)
	var side: float = TrueHeights.side_of(far)
	var tiles := PackedVector4Array()
	tiles.resize(LAYERS)
	for i: int in LAYERS:
		@warning_ignore("integer_division")
		var times: int = 1 << (far - i / (ACROSS * ACROSS))
		var there: Vector4 = _table[i]
		tiles[i] = Vector4(there.x - base.x * times, there.y - base.y * times, there.z * there.w, 0.0)
	var corner := Vector2(TrueHeights.CORNER.x + base.x * side - zero.x, zero.y - TrueHeights.CORNER.y + base.y * side)
	var counts: float = smoothstep(0.0, 1.0, _counts)
	var told: Array = _told.get(material, [])
	if told.is_empty() or told[1] != corner:
		var squares: PackedVector3Array = ModelledSquares.around(zero)
		material.set_shader_parameter(&"modelled_count", squares.size())
		squares.resize(ModelledSquares.MOST)
		material.set_shader_parameter(&"modelled", squares)
	if told.is_empty():
		material.set_shader_parameter(&"true_layers", _picture)
	elif told[0] == tiles and told[1] == corner and told[2] == counts:
		return
	_told[material] = [tiles, corner, counts]
	material.set_shader_parameter(&"true_tiles", tiles)
	material.set_shader_parameter(&"true_corner", corner)
	material.set_shader_parameter(&"true_counts", counts)
