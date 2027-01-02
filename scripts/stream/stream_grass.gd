class_name StreamGrass
extends "res://scripts/world/grass.gd"
## The grass of a place, on the simple land outside of it: it travels along with whoever walks, drives or lands
## there. Hangs below StreamGround and stands on its squares, which are laid out around everybody anyway, so its
## heights cost nothing new. What grows where is worked out once for each square, by one worker.

const SIDE: float = StreamGround.SIDE
const CELLS: int = StreamGround.CELLS
## So many squares to each side are in the pictures for the shader. The outer ones lie farther than any grass.
const WINDOW: int = 5
## Woods and bare land, metres from point to point.
const COVER_STEP: float = 8.0
const COVER_CELLS: int = int(SIDE / COVER_STEP)
const COVER_IN_CELLS: int = int(COVER_STEP / StreamGround.CELL)
## Water stands so far over its bed in the picture, metres: nothing grows there.
const OVER_BED: float = 5.0
## A square of tiles counts as bare land from here on, 0-1. As the shader, which leaves two in a hundred.
const BARE_FROM: float = 0.55
## On a long way old cells are forgotten.
const REMEMBERS: int = 4000
const ALONG: StringName = &"grass_along"

## What the shader reads of one square.
class Part:
	var heights: Image
	var water: Image
	var cover: Image

var _ground: StreamGround
## Square -> its pictures.
var _parts: Dictionary[Vector2i, Part] = {}
var _tile_task: int = -1
var _tile: Vector2i
var _made: Part
var _first := Vector2i(99999, 99999)
var _hole: float = 0.0
## Squares across the end of a place that has gone: their old grass stays until the new pictures are there.
var _stale: Dictionary[Vector2i, float] = {}
var _is_late: bool = false
var _heights: Image
var _water: Image
var _cover: Image
var _height_tex: ImageTexture
var _water_tex: ImageTexture
var _cover_tex: ImageTexture
## Comes up out of the ground around the viewer, see NewGrowth. 0 = nothing is seen.
var _risen: float = 0.0


func _init(ground: StreamGround) -> void:
	name = "StreamGrass"
	add_to_group(ALONG)
	_ground = ground
	_shape = ground.shape
	_hole = ground.hole
	visible = false


func _read_land(material: ShaderMaterial) -> void:
	var points: int = WINDOW * CELLS + 1
	_heights = Image.create_empty(points, points, false, Image.FORMAT_RF)
	_water = Image.create_empty(points, points, false, Image.FORMAT_RF)
	_cover = Image.create_empty(WINDOW * COVER_CELLS, WINDOW * COVER_CELLS, false, Image.FORMAT_RGB8)
	_height_tex = ImageTexture.create_from_image(_heights)
	_water_tex = ImageTexture.create_from_image(_water)
	_cover_tex = ImageTexture.create_from_image(_cover)
	material.set_shader_parameter(&"height_tex", _height_tex)
	material.set_shader_parameter(&"pieces_tex", _one_pixel(Image.FORMAT_RF))
	# One net everywhere, that of StreamGround and of the finest far land.
	material.set_shader_parameter(&"reaches", Vector2(1e6, 2e6))
	material.set_shader_parameter(&"land_step", StreamGround.CELL)
	material.set_shader_parameter(&"outside", 1.0)
	material.set_shader_parameter(&"pattern_zero", _shape.pattern_zero())
	material.set_shader_parameter(&"tree_line", TrueShape.WOODS_END)
	material.set_shader_parameter(&"forest_tex", _cover_tex)
	material.set_shader_parameter(&"water_tex", _water_tex)
	material.set_shader_parameter(&"trodden_tex", _one_pixel(Image.FORMAT_R8))
	material.set_shader_parameter(&"tended", 0.0)
	material.set_shader_parameter(&"reed_line", 0.001)
	material.set_shader_parameter(&"land_pixels", float(points))


static func _one_pixel(format: Image.Format) -> ImageTexture:
	return ImageTexture.create_from_image(Image.create_empty(1, 1, false, format))


## Does it stand all around the viewer just now?
static func stands_in(tree: SceneTree) -> bool:
	return tree.get_nodes_in_group(ALONG).any(func(one: Node) -> bool: return (one as StreamGrass).visible and (one as StreamGrass)._risen >= (one as StreamGrass).reach)


## Where the next place is seen already its own grass stands.
func end() -> void:
	set_process(false)
	visible = false


func _process(delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var eye: Vector3 = camera.global_position - global_position
	_take_in()
	if _hole != _ground.hole:
		_forget_cut_ones()
	# Too quick for blades, and too high: nothing is laid out, and later all of it comes up softly.
	if Passing.is_on(get_tree()) or eye.y - _shape.height_at(eye.x, eye.z) > reach + tile_size:
		_risen = 0.0
		visible = false
		return
	_lay_window(Vector2i((Vector2(eye.x, eye.z) / SIDE).floor()))
	_ask_for_next(Vector2(eye.x, eye.z))
	if _risen < reach:
		if _risen == 0.0 and _parts.is_empty():
			return
		_risen = maxf(_risen, NewGrowth.FROM) * pow(NewGrowth.QUICKER, minf(delta, 0.05))
		grow_to(_risen if _risen < reach else INF)
	visible = true
	_follow(eye)


## The picture of the land moves by whole squares, so that nothing in it shifts.
func _lay_window(middle: Vector2i) -> void:
	@warning_ignore("integer_division")
	var first: Vector2i = middle - Vector2i.ONE * (WINDOW / 2)
	if first != _first:
		_first = first
		if _spans.size() > REMEMBERS:
			_spans.clear()
			_wooded.clear()
			_green.clear()
			_center = Vector2i(99999, 99999)
		for tile: Vector2i in _parts.keys():
			if not _in_window(tile):
				_parts.erase(tile)
				_stale.erase(tile)
			else:
				_paint(tile)
		_is_late = true
	# Also when only the numbers of the world have changed.
	var at: Vector2 = (Vector2(_first) + Vector2.ONE * WINDOW * 0.5) * SIDE + Vector2(global_position.x, global_position.z)
	_material.set_shader_parameter(&"land_middle", at)
	_material.set_shader_parameter(&"pattern_zero", _shape.pattern_zero() - Vector2(global_position.x, global_position.z))
	if _is_late:
		_is_late = false
		_height_tex.update(_heights)
		_water_tex.update(_water)
		_cover_tex.update(_cover)


func _in_window(tile: Vector2i) -> bool:
	return Rect2i(_first, Vector2i.ONE * WINDOW).has_point(tile)


func _paint(tile: Vector2i) -> void:
	var part: Part = _parts[tile]
	var at: Vector2i = (tile - _first) * CELLS
	var all := Rect2i(0, 0, CELLS + 1, CELLS + 1)
	_heights.blit_rect(part.heights, all, at)
	_water.blit_rect(part.water, all, at)
	_cover.blit_rect(part.cover, Rect2i(0, 0, COVER_CELLS, COVER_CELLS), (tile - _first) * COVER_CELLS)
	_is_late = true


## The nearest square that has its ground but no pictures yet.
func _ask_for_next(at: Vector2) -> void:
	if _tile_task >= 0:
		return
	var nearest: float = reach + tile_size * 2.0
	var found: bool = false
	for z: int in WINDOW:
		for x: int in WINDOW:
			var tile: Vector2i = _first + Vector2i(x, z)
			if _parts.has(tile) and not _stale.has(tile):
				continue
			var corner: Vector2 = Vector2(tile) * SIDE
			var away: float = at.distance_to(at.clamp(corner, corner + Vector2.ONE * SIDE))
			if away < nearest and _ground.has_heights(tile):
				nearest = away
				_tile = tile
				found = true
	if found:
		_tile_task = Ahead.add(_work.bind(_tile, _ground.heights_of(_tile), _ground.place), false, "grass outside")


func _take_in() -> void:
	if _tile_task < 0 or not WorkerThreadPool.is_task_completed(_tile_task):
		return
	WorkerThreadPool.wait_for_task_completion(_tile_task)
	_tile_task = -1
	# The place has gone meanwhile, or somebody is long past.
	if _made == null or _hole != _ground.hole or not _in_window(_tile):
		_made = null
		return
	_parts[_tile] = _made
	_stale.erase(_tile)
	_made = null
	_paint(_tile)
	_look_again_at(_tile)


func _look_again_at(tile: Vector2i) -> void:
	var low := Vector2i((Vector2(tile) * SIDE / tile_size).floor()) - Vector2i.ONE
	var high := Vector2i((Vector2(tile + Vector2i.ONE) * SIDE / tile_size).ceil()) + Vector2i.ONE
	for z: int in range(low.y, high.y):
		for x: int in range(low.x, high.x):
			var cell := Vector2i(x, z)
			_spans.erase(cell)
			_wooded.erase(cell)
			_green.erase(cell)
	_center = Vector2i(99999, 99999)


## A square across the end of the place had its ground in part from there.
func _forget_cut_ones() -> void:
	for tile: Vector2i in _parts.keys():
		var middle: Vector2 = ((Vector2(tile) + Vector2(0.5, 0.5)) * SIDE).abs()
		if maxf(middle.x, middle.y) - SIDE * 0.5 < _hole:
			_stale[tile] = _hole
	_hole = _ground.hole


## On another core.
func _work(tile: Vector2i, points: PackedFloat32Array, inner: TrueShape) -> void:
	# Knows nothing of the place inside, which may go at any moment.
	var land: SquareLand = SquareLand.like(_shape as StreamShape)
	var water := PackedFloat32Array()
	water.resize(points.size())
	var corner: Vector2 = Vector2(tile) * SIDE
	var i: int = 0
	for z: int in CELLS + 1:
		for x: int in CELLS + 1:
			var at: Vector2 = corner + Vector2(x, z) * StreamGround.CELL
			# There the place has its own ground, and its own grass.
			points[i] = (land if inner == null else inner).height_at(at.x, at.y) if is_nan(points[i]) else points[i] * StreamGround.CELL
			water[i] = points[i] + (OVER_BED if land.is_wet(at.x, at.y) else -OVER_BED)
			i += 1
	var cover := PackedByteArray()
	var middle: Vector2 = land.to_swiss(corner.x + SIDE * 0.5, corner.y + SIDE * 0.5)
	var places: Array[PlaceTrees] = PlaceTrees.touching(Rect2(middle, Vector2.ZERO).grow(SIDE * 0.5))
	for z: int in COVER_CELLS:
		for x: int in COVER_CELLS:
			var at: Vector2 = corner + Vector2(x + 0.5, z + 0.5) * COVER_STEP
			var height: float = points[(z * COVER_IN_CELLS + (COVER_IN_CELLS >> 1)) * (CELLS + 1) + x * COVER_IN_CELLS + (COVER_IN_CELLS >> 1)]
			var wood: float = land.wood_at(at.x, at.y, height)
			# In the square of a modelled place its own trees are seen from outside too, and their shade counts.
			for place: PlaceTrees in places:
				var point: Vector2 = land.to_swiss(at.x, at.y)
				wood = place.wood_at(point) if place.box.has_point(point) else wood
			cover.append(int(clampf(wood, 0.0, 1.0) * 255.0))
			cover.append(int(clampf(land.bare_at(at.x, at.y), 0.0, 1.0) * 255.0))
			cover.append(int((0.5 + 0.5 * (land.mapped_dry(at.x, at.y) - land.mapped_bog(at.x, at.y))) * 255.0))
	var part := Part.new()
	part.heights = Image.create_from_data(CELLS + 1, CELLS + 1, false, Image.FORMAT_RF, points.to_byte_array())
	part.water = Image.create_from_data(CELLS + 1, CELLS + 1, false, Image.FORMAT_RF, water.to_byte_array())
	part.cover = Image.create_from_data(COVER_CELLS, COVER_CELLS, false, Image.FORMAT_RGB8, cover)
	_made = part


## Every square that the cell touches has its pictures.
func _is_laid(cell: Vector2i) -> bool:
	var low := Vector2i((Vector2(cell) * tile_size / SIDE).floor())
	var high := Vector2i(((Vector2(cell + Vector2i.ONE) * tile_size) / SIDE).floor())
	for z: int in range(low.y, high.y + 1):
		for x: int in range(low.x, high.x + 1):
			if not _parts.has(Vector2i(x, z)):
				return false
	return true


func _on_land(corner: Vector2) -> bool:
	var middle: Vector2 = (corner + Vector2.ONE * tile_size * 0.5).abs()
	var tile := Vector2i(((corner + Vector2.ONE * tile_size * 0.5) / SIDE).floor())
	return maxf(middle.x, middle.y) >= _stale.get(tile, _hole) and _is_laid(Vector2i((corner / tile_size).round()))


func _place_tile(i: int, cell: Vector2i) -> void:
	if not _spans.has(cell):
		var span: Vector2 = _lowest_and_highest(Vector2(cell) * tile_size) if _is_laid(cell) else Vector2.ZERO
		_spans[cell] = Vector3(span.x, span.y, 0.0)
	super(i, cell)


func _lowest_and_highest(corner: Vector2) -> Vector2:
	var span := Vector2(INF, -INF)
	for z: int in 3:
		for x: int in 3:
			var at: Vector2 = corner + Vector2(x, z) * tile_size * 0.5 - Vector2(_first) * SIDE
			var y: float = _heights.get_pixelv(Vector2i((at / StreamGround.CELL).round()).clamp(Vector2i.ZERO, _heights.get_size() - Vector2i.ONE)).r
			span = Vector2(minf(span.x, y), maxf(span.y, y))
	return span


func _is_wooded(cell: Vector2i) -> bool:
	if not _wooded.has(cell):
		_wooded[cell] = _is_laid(cell) and _pixels_of(cell).all(func(spot: Color) -> bool: return spot.r >= DEEP_WOOD)
	return _wooded[cell]


func _is_green(cell: Vector2i) -> bool:
	if not _green.has(cell):
		_green[cell] = _is_laid(cell) and _pixels_of(cell).any(func(spot: Color) -> bool: return spot.g < BARE_FROM)
	return _green[cell]


## All points of the cover that count anywhere in the cell.
func _pixels_of(cell: Vector2i) -> Array[Color]:
	var last: Vector2i = _cover.get_size() - Vector2i.ONE
	var from: Vector2 = Vector2(cell) * tile_size - Vector2(_first) * SIDE
	var low := Vector2i((from / COVER_STEP - Vector2.ONE * 0.5).floor())
	var high := Vector2i(((from + Vector2.ONE * tile_size) / COVER_STEP + Vector2.ONE * 0.5).floor())
	var found: Array[Color] = []
	for y: int in range(low.y, high.y + 1):
		for x: int in range(low.x, high.x + 1):
			found.append(_cover.get_pixelv(Vector2i(x, y).clamp(Vector2i.ZERO, last)))
	return found


## Is this spot in the world a meadow with grass on it, or one where none has to be? For tests.
func is_green_at(at: Vector2) -> bool:
	var spot: Vector2 = at - Vector2(global_position.x, global_position.z)
	return visible and _risen >= reach and _is_laid(Vector2i((spot / tile_size).floor()))


func is_idle() -> bool:
	return super() and (_tile_task < 0 or WorkerThreadPool.is_task_completed(_tile_task))


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _tile_task >= 0:
		Ahead.wait_for(_tile_task)
		_tile_task = -1
