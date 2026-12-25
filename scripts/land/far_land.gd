class_name FarLand
extends Node3D
## The real land from the border of the place to the horizon, in its true size.
## A flat net, coarser with distance, that the shader lifts to the real
## heights. It costs the same everywhere on the map.

## Squares along one side of each net. Each net is twice as wide as the one inside it.
@export var cells: int = 384
@export var tiles: int = 8          ## each net is cut into so many tiles per side, for culling
@export var finest_cell: float = 8.0
@export var nets: int = 8
@export var near_side: float = 12800.0   ## side of the square with the finest relief, metres
@export var near_pixels: int = 4096

const SHADER: Shader = preload("res://shaders/far_land.gdshader")
const TALLEST: float = 4400.0
const SHARP_CELL: float = 8.0       ## metres between two points on a summit, see _sharpen()
const DEEPEST: float = 3500.0       ## far land sinks behind the round earth
const UNDER: float = 50.0           ## so deep it ducks below the place and its lakes

var _shape: TrueShape
var _land: SwissLand
var _material := ShaderMaterial.new()
var _near_wanted: bool = false
## The nets hang here, so that they can follow whoever flies.
var _nets := Node3D.new()
## Swiss coordinates of x = 0, z = 0.
var _zero := Vector2.ZERO
var _net: PlaneMesh
## Tiles of the finest net that the place itself covers.
var _missing := PackedVector2Array()
## Hills that hide what lies behind them, as long as one stands on the ground.
var _hills: LandOccluder
## On a journey the land under the tiles changes.
var _is_aloft: bool = false
## Another land is taking the place of the one shown, see change_land().
var _changing: Tween
## Finer tiles over far summits; they stay where they were built.
var _sharp: Array[MeshInstance3D] = []


func _ready() -> void:
	Ahead.finish(self)
	_paint_reliefs()


func build_ahead() -> void:
	_shape = TerrainShape.shared()
	_land = _shape.land
	_zero = _shape.zero
	var middle: Vector4 = SwissLand.frame(_land.middle, _land.corner, SwissLand.MIDDLE_STEP, _shape.zero)
	var wide: Vector4 = SwissLand.frame(SwissLand.WIDE, SwissLand.WIDE_CORNER, SwissLand.WIDE_STEP, _shape.zero)
	_material.shader = SHADER
	for id: StringName in [&"middle_heights", &"wide_heights", &"middle_lakes", &"wide_lakes"]:
		_material.set_shader_parameter(id, _land.get(id))
	_material.set_shader_parameter(&"has_cover", _land.has_cover)
	_material.set_shader_parameter(&"tree_line", _shape.tree_line)
	_material.set_shader_parameter(&"larches_rule", _shape.larches)
	if _shape.summer_snow > 0.0:
		_material.set_shader_parameter(&"snow_lines", Vector4(395.0, _shape.summer_snow, minf(_shape.summer_snow, 680.0), 330.0))
	if _land.ice != null:
		_material.set_shader_parameter(&"ice_map", ImageTexture.create_from_image(_land.ice))
		_material.set_shader_parameter(&"has_ice", true)
	_material.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	_material.set_shader_parameter(&"pattern_tex", Patterns.stack())
	_material.set_shader_parameter(&"middle_frame", middle)
	_material.set_shader_parameter(&"wide_frame", wide)
	_material.set_shader_parameter(&"pattern_zero", _shape.pattern_zero())
	_material.set_shader_parameter(&"half_place", TerrainShape.HALF)
	if _shape.shores.has_lake:
		_material.set_shader_parameter(&"lakes_dug", ShoreWater.REACH)
		add_child(ShoreWater.new())
	elif not _shape.shores.rivers.is_empty():
		add_child(ShoreWater.new())
	_build_nets()
	# Without a window there is nothing to hide, and the engine complains.
	if DisplayServer.get_name() != "headless":
		_hills = LandOccluder.new()
		_hills.build(_shape)
		add_child(_hills)
	for summit: Array in Regions.find(TerrainShape.place).get("summits", []):
		_sharpen(_shape.from_swiss(Vector2(summit[0], summit[1])), summit[2])


## The finest one is made for each place, the others serve the whole country.
func _paint_reliefs() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var middle: Vector4 = SwissLand.frame(_land.middle, _land.corner, SwissLand.MIDDLE_STEP, _shape.zero)
	var wide: Vector4 = SwissLand.frame(SwissLand.WIDE, SwissLand.WIDE_CORNER, SwissLand.WIDE_STEP, _shape.zero)
	_material.set_shader_parameter(&"near_side", 1.0)  # not before it is there
	_near_wanted = true
	_paint_relief(&"middle_relief", true, middle, _land.middle.get_size(), _land.middle_heights, middle, 25.0)
	_paint_relief(&"wide_relief", true, wide, SwissLand.WIDE.get_size(), _land.wide_heights, wide, 100.0)
	_paint_relief(&"near_relief", false, Vector4(-near_side * 0.5, -near_side * 0.5, near_side, near_side), Vector2i(near_pixels, near_pixels), _land.middle_heights, middle, 25.0, wide if _land.is_big_map() else Vector4.ZERO)


func _paint_relief(id: StringName, keep: bool, square: Vector4, pixels: Vector2i, heights: Texture2D, frame: Vector4, spacing: float, wide := Vector4.ZERO) -> void:
	LandRelief.paint(self, _land, id, keep, square, pixels, heights, frame, spacing, TrueShape.pattern_of(_zero), func(picture: Texture2D) -> void:
		_material.set_shader_parameter(id, picture)
		if id == &"near_relief" and _near_wanted:
			_material.set_shader_parameter(&"near_middle", Vector2.ZERO)
			_material.set_shader_parameter(&"near_side", near_side), wide)


## The fine relief that a flier brings along serves until the own one is painted.
func take_relief(from: FarLand) -> void:
	# Without a window nothing is painted at all.
	var there: Variant = _material.get_shader_parameter(&"near_side")
	var brought: Variant = from.material().get_shader_parameter(&"near_side")
	if there == null or brought == null or from.near_side != near_side or from.zero() != _zero or there >= near_side:
		return
	for id: StringName in [&"near_relief", &"near_middle", &"near_side"]:
		_material.set_shader_parameter(id, from.material().get_shader_parameter(id))


func _build_nets() -> void:
	add_child(_nets)
	@warning_ignore("integer_division")
	var width: int = cells / tiles
	var net := PlaneMesh.new()
	net.size = Vector2(width, width)
	net.subdivide_width = width - 1
	net.subdivide_depth = width - 1
	for level: int in nets:
		var cell: float = finest_cell * pow(2.0, level)
		var side: float = width * cell
		for row: int in tiles:
			for column: int in tiles:
				var at := Vector2(column + 0.5 - tiles * 0.5, row + 0.5 - tiles * 0.5) * side
				# The middle belongs to the finer nets, or to the place itself.
				var hole: float = cells * cell * 0.25 if level > 0 else TerrainShape.HALF - finest_cell
				if maxf(absf(at.x), absf(at.y)) + side * 0.5 > hole:
					_add_tile(net, at, cell)
				elif level == 0:
					_missing.append(at)
	_net = net


## A finer tile over one far summit: a net of 64 metres cuts the tip off a mountain
## like the Matterhorn. It lies over the coarse net, whose chords run inside the ridges.
func _sharpen(summit: Vector2, half: float) -> void:
	var tile := MeshInstance3D.new()
	var net := PlaneMesh.new()
	net.size = Vector2.ONE * 2.0 * half
	net.subdivide_width = int(2.0 * half / SHARP_CELL) - 1
	net.subdivide_depth = net.subdivide_width
	tile.mesh = net
	tile.material_override = _material
	tile.position = Vector3(summit.x, 0.0, summit.y)
	tile.custom_aabb = AABB(Vector3(-half, -DEEPEST, -half), Vector3(2.0 * half, DEEPEST + TALLEST, 2.0 * half))
	tile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tile.set_instance_shader_parameter(&"net", Vector2(SHARP_CELL, 2000000.0))
	add_child(tile)
	_sharp.append(tile)


func _add_tile(net: PlaneMesh, at: Vector2, cell: float) -> void:
	var width: float = net.size.x
	var tile := MeshInstance3D.new()
	tile.mesh = net
	tile.material_override = _material
	tile.position = Vector3(at.x, 0.0, at.y)
	tile.scale = Vector3(cell, 1.0, cell)
	var span: Vector2 = Vector2(-DEEPEST, TALLEST) if _is_aloft else _lowest_and_highest(at, width * cell)
	tile.custom_aabb = AABB(Vector3(-width * 0.5, span.x, -width * 0.5), Vector3(width, span.y - span.x, width))
	tile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tile.set_instance_shader_parameter(&"net", Vector2(cell, cells * cell * 0.5))
	_nets.add_child(tile)


## Of the land in one tile, so that a tile behind a hill need not be drawn.
func _lowest_and_highest(at: Vector2, side: float) -> Vector2:
	const LOOKS: int = 12
	var span := Vector2(INF, -INF)
	for row: int in LOOKS + 1:
		for column: int in LOOKS + 1:
			var x: float = at.x + (float(column) / LOOKS - 0.5) * side
			var z: float = at.y + (float(row) / LOOKS - 0.5) * side
			var height: float = _land.height_at(_shape.zero.x + x, _shape.zero.y - z) - TrueShape.SEA_LEVEL_OF_ZERO
			var sunk: float = (x * x + z * z) * TrueShape.DROP
			span = Vector2(minf(span.x, height - sunk), maxf(span.y, height - sunk))
	# Land between the spots looked at may be higher, as steep as a wall at most.
	var between: float = minf(side / LOOKS * 0.7, 500.0)
	return Vector2(span.x - between - UNDER, span.y + between)


# --- Seen from a journey, high above -------------------------------------------

## The place in the middle is gone: the far land goes on there.
func fill_middle() -> void:
	_is_aloft = true
	if _hills != null:
		_hills.queue_free()
		_hills = null
	for tile: MeshInstance3D in _nets.get_children():
		var box: AABB = tile.custom_aabb
		box.position.y = -DEEPEST
		box.size.y = DEEPEST + TALLEST
		tile.custom_aabb = box
	_material.set_shader_parameter(&"half_place", 0.0)
	close_hole()


## The land goes on below the place too, but ducks away while that stands.
func close_hole() -> void:
	for at: Vector2 in _missing:
		_add_tile(_net, at, finest_cell)
	_missing.clear()


## Does every tile reach from the lowest to the highest land? Else some vanish once the nets have moved.
func fits_everywhere() -> bool:
	return _nets.get_children().all(func(tile: MeshInstance3D) -> bool: return tile.custom_aabb.position.y <= -DEEPEST and tile.custom_aabb.end.y >= TALLEST)


func material() -> ShaderMaterial:
	return _material


func zero() -> Vector2:
	return _zero


func land() -> SwissLand:
	return _land


## The nets follow a flier, in steps of the coarsest cell so that no hill moves.
func follow(at: Vector3) -> void:
	var step: float = finest_cell * pow(2.0, nets - 1)
	var middle := Vector3(roundf(at.x / step) * step, 0.0, roundf(at.z / step) * step)
	if middle != _nets.position:
		_nets.position = middle
		_material.set_shader_parameter(&"net_middle", Vector2(middle.x, middle.z))


## What was set for the one place does not hold for the whole country.
func forget_place() -> void:
	_material.set_shader_parameter(&"has_ice", false)
	_material.set_shader_parameter(&"tree_line", TrueShape.WOODS_END)
	_material.set_shader_parameter(&"larches_rule", 0.0)
	_material.set_shader_parameter(&"snow_lines", null)


## Painted lakes instead of the real water around a place.
func leave_water() -> void:
	_material.set_shader_parameter(&"lakes_dug", 0.0)
	for tile: MeshInstance3D in _sharp:
		tile.queue_free()
	_sharp.clear()
	for child: Node in get_children():
		if child is ShoreWater:
			child.queue_free()


## x = 0, z = 0 becomes another point of the country.
## keeps_near: whoever flies on takes the fine relief along, see StreamRelief.
func move_zero(to: Vector2, keeps_near: bool = false) -> void:
	_zero = to
	if not keeps_near:
		_near_wanted = false
		_material.set_shader_parameter(&"near_side", 1.0)
	_material.set_shader_parameter(&"middle_frame", SwissLand.frame(_land.middle, _land.corner, SwissLand.MIDDLE_STEP, to))
	_material.set_shader_parameter(&"wide_frame", SwissLand.frame(SwissLand.WIDE, SwissLand.WIDE_CORNER, SwissLand.WIDE_STEP, to))
	_material.set_shader_parameter(&"pattern_zero", TrueShape.pattern_of(to))
	leave_water()


## The same for a flier who looks on: the small fine square melts into the wide
## heights, and out of those comes the middle picture of the big map.
func change_land(to: SwissLand, seconds: float) -> void:
	if _changing != null:
		_changing.kill()
	var share: Callable = func(value: float) -> void: _material.set_shader_parameter(&"middle_share", value)
	_changing = create_tween()
	_changing.tween_method(share, 1.0, 0.0, seconds)
	_changing.tween_callback(use_land.bind(to))
	_changing.tween_interval(0.2)
	_changing.tween_method(share, 0.0, 1.0, seconds)


## The big map instead of the small square of one place. Call under a cloud.
func use_land(to: SwissLand) -> void:
	# The relief of the same square in another year stays until the new one is painted.
	var same_square: bool = to.corner == _land.corner
	_land = to
	_near_wanted = false
	_material.set_shader_parameter(&"near_side", 1.0)
	for id: StringName in [&"middle_heights", &"wide_heights", &"middle_lakes", &"wide_lakes"]:
		_material.set_shader_parameter(id, _land.get(id))
	_material.set_shader_parameter(&"has_cover", _land.has_cover)
	forget_place()
	if not same_square:
		_material.set_shader_parameter(&"middle_relief", null)
	var middle: Vector4 = SwissLand.frame(_land.middle, _land.corner, SwissLand.MIDDLE_STEP, _zero)
	_material.set_shader_parameter(&"middle_frame", middle)
	if DisplayServer.get_name() != "headless":
		_paint_relief(&"middle_relief", true, middle, _land.middle.get_size(), _land.middle_heights, middle, 25.0)


## Seen from high above: flat, so that lines and signs lie exactly on it, with
## clearer colours.
func go_aloft() -> void:
	_material.set_shader_parameter(&"round_earth", 0.0)
	_material.set_shader_parameter(&"aloft", 1.0)


## Shadows of small clouds: x, z, half the side, strength.
func shade(puffs: PackedVector4Array) -> void:
	puffs.resize(FlightClouds.MOST)
	_material.set_shader_parameter(&"puffs", puffs)
