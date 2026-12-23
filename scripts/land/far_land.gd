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
const RELIEF_SHADER: Shader = preload("res://shaders/land_relief.gdshader")
const TALLEST: float = 4400.0
const DEEPEST: float = 3500.0       ## far land sinks behind the round earth

var _shape: TrueShape
var _land: SwissLand
var _material := ShaderMaterial.new()


func _ready() -> void:
	_shape = TerrainShape.shared()
	_land = _shape.land
	var middle: Vector4 = SwissLand.frame(SwissLand.MIDDLE, SwissLand.MIDDLE_CORNER, SwissLand.MIDDLE_STEP, _shape.zero)
	var wide: Vector4 = SwissLand.frame(SwissLand.WIDE, SwissLand.WIDE_CORNER, SwissLand.WIDE_STEP, _shape.zero)
	_material.shader = SHADER
	for id: StringName in [&"middle_heights", &"wide_heights", &"middle_lakes", &"wide_lakes"]:
		_material.set_shader_parameter(id, _land.get(id))
	_material.set_shader_parameter(&"has_cover", _land.has_cover)
	_material.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	_material.set_shader_parameter(&"pattern_tex", Patterns.stack())
	_material.set_shader_parameter(&"middle_frame", middle)
	_material.set_shader_parameter(&"wide_frame", wide)
	_material.set_shader_parameter(&"pattern_zero", _shape.pattern_zero())
	_material.set_shader_parameter(&"near_side", near_side)
	_material.set_shader_parameter(&"half_place", TerrainShape.HALF)
	if _shape.shores.has_lake:
		_material.set_shader_parameter(&"lakes_dug", ShoreWater.REACH)
		add_child(ShoreWater.new())
	elif not _shape.shores.rivers.is_empty():
		add_child(ShoreWater.new())
	_build_nets()
	if DisplayServer.get_name() != "headless":
		_paint_relief(&"near_relief", Vector4(-near_side * 0.5, -near_side * 0.5, near_side, near_side), Vector2i(near_pixels, near_pixels), _land.middle_heights, middle, 25.0)
		_paint_relief(&"middle_relief", middle, SwissLand.MIDDLE.get_size(), _land.middle_heights, middle, 25.0)
		_paint_relief(&"wide_relief", wide, SwissLand.WIDE.get_size(), _land.wide_heights, wide, 100.0)


func _build_nets() -> void:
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
				if maxf(absf(at.x), absf(at.y)) + side * 0.5 <= hole:
					continue
				var tile := MeshInstance3D.new()
				tile.mesh = net
				tile.material_override = _material
				tile.position = Vector3(at.x, 0.0, at.y)
				tile.scale = Vector3(cell, 1.0, cell)
				tile.custom_aabb = AABB(Vector3(-width * 0.5, -DEEPEST, -width * 0.5), Vector3(width, DEEPEST + TALLEST, width))
				tile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				tile.set_instance_shader_parameter(&"net", Vector2(cell, cells * cell * 0.5))
				add_child(tile)


## Lets the graphics card carve gullies into the real slopes, once, and keeps
## the picture. With mipmaps, so that far slopes never flicker.
func _paint_relief(id: StringName, square: Vector4, pixels: Vector2i, heights: Texture2D, frame: Vector4, spacing: float) -> void:
	var material := ShaderMaterial.new()
	material.shader = RELIEF_SHADER
	material.set_shader_parameter(&"heights", heights)
	material.set_shader_parameter(&"square", square)
	material.set_shader_parameter(&"frame", frame)
	material.set_shader_parameter(&"spacing", spacing)
	material.set_shader_parameter(&"pattern_zero", _shape.pattern_zero())
	var canvas := ColorRect.new()
	canvas.size = Vector2(pixels)
	canvas.material = material
	var view := SubViewport.new()
	view.size = pixels
	view.disable_3d = true
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	view.add_child(canvas)
	add_child(view)
	_material.set_shader_parameter(id, view.get_texture())
	await RenderingServer.frame_post_draw
	var image: Image = view.get_texture().get_image()
	if image != null:
		image.generate_mipmaps()
		_material.set_shader_parameter(id, ImageTexture.create_from_image(image))
		view.queue_free()
