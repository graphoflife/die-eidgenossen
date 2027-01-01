extends SubViewport
## Keeps the map of mountain shadows up to date while sun or moon moves, and
## lays the shadows of drifting clouds over it. Its third channel shows water the clouds.

## Half the side of the mapped square, metres.
@export var reach: float = 3584.0
@export var map_pixels: int = 384
@export var height_pixels: int = 384
## The map is redrawn when the light has moved this far, degrees.
@export var redraw_angle: float = 0.05
## Share of the light that a thick fair-weather cloud takes away.
@export_range(0.0, 1.0) var cloud_strength: float = 0.55
## Clouds drift slowly, so their shadows are redrawn only every few frames.
@export var cloud_frames: int = 5

## The same for the whole view of a place on the big map, half the side in metres.
@export var wide_reach: float = 60000.0
@export var wide_pixels: int = 1024

## However much land the wide map shows, its clouds for the mirror of the water always cover so much, half the side in metres.
const SKY_REACH: float = 60000.0

const MAP_SHADER: Shader = preload("res://shaders/mountain_shadow_map.gdshader")
const CLOUD_SHADER: Shader = preload("res://shaders/cloud_shadow.gdshader")

var _material := ShaderMaterial.new()
var _drawn_for := Vector3.ZERO
## The same canvas for all places, see LastingPicture.
var _cloud_map: SubViewport
var _cloud_material := ShaderMaterial.new()
var _rows: Array[PackedFloat32Array] = []
## On the big map a second, coarser one of these covers the whole view.
var _is_wide: bool = false
var _wide: SubViewport
## Stands in until the map has really been drawn: light everywhere. A fresh picture on
## the graphics card holds whatever was in that memory before, also infinite values,
## and one of those in the light makes all land black with white seams.
var _blank: ImageTexture
## The map was asked for in this many pictures. After the second one mountains and clouds are in it.
var _draws: int = 0
var _asked: bool = false
## Another place is still seen, see take_over_light().
var _waits: bool = false
var _heights: ImageTexture
var _heights_image: Image


func _ready() -> void:
	Ahead.finish(self)
	var light := Image.create_empty(2, 2, false, Image.FORMAT_RGBAF)
	light.fill(Color(-0.7, 1.0, 0.0))
	_blank = ImageTexture.create_from_image(light)
	if Ahead.old_is_seen:
		_waits = true
		return
	_cloud_material.set_shader_parameter(&"nothing_yet", true)
	var is_first: bool = not LastingPicture.is_given(_id())
	_cloud_map = LastingPicture.canvas(_id(), get_tree(), Vector2i(map_pixels, map_pixels), _cloud_material)
	_cloud_map.render_target_update_mode = SubViewport.UPDATE_ONCE
	if is_first:
		LastingPicture.give(_id(), _blank)
	_tell_shaders()
	RenderingServer.frame_post_draw.connect(_count_draws)


## The place was put up beside another one and is seen from now on. Its mountains have been
## drawn meanwhile, so no picture passes without their shadows.
func take_over_light() -> void:
	if not _waits:
		return
	_waits = false
	_draws = 2
	_cloud_map = LastingPicture.canvas(_id(), get_tree(), Vector2i(map_pixels, map_pixels), _cloud_material)
	_cloud_map.render_target_update_mode = SubViewport.UPDATE_ONCE
	LastingPicture.give(_id(), _cloud_map.get_texture())
	_tell_shaders()


func _tell_shaders() -> void:
	RenderingServer.global_shader_parameter_set(_id() + "_reach", reach)
	if _is_wide:
		return
	LastingPicture.give_image(&"mountain_heights", _heights_image)
	_heights_image = null
	if _wide == null:
		RenderingServer.global_shader_parameter_set(&"mountain_shadow_wide_reach", 0.0)


func _id() -> String:
	return "mountain_shadow_wide" if _is_wide else "mountain_shadow"


func _count_draws() -> void:
	if not _asked or _drawn_for == Vector3.ZERO:
		return
	_asked = false
	_draws += 1
	if _draws >= 2:
		RenderingServer.frame_post_draw.disconnect(_count_draws)
		_cloud_material.set_shader_parameter(&"nothing_yet", false)
		_cloud_map.render_target_update_mode = SubViewport.UPDATE_ONCE
		LastingPicture.give(_id(), _cloud_map.get_texture())


func build_ahead() -> void:
	size = Vector2i(map_pixels, map_pixels)
	disable_3d = true
	use_hdr_2d = true  # heights need more than 8 bits
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	_material.shader = MAP_SHADER
	if _is_wide:
		_heights = _stored_heights(_material, "land")
	else:
		_heights = _make_height_texture()
	_material.set_shader_parameter(&"land_height", _heights)
	_material.set_shader_parameter(&"reach", reach)
	var canvas := ColorRect.new()
	canvas.size = Vector2(size)
	canvas.material = _material
	add_child(canvas)
	_mix_clouds()
	if not _is_wide and TerrainShape.shared().is_true_size():
		_add_wide_map()


func _add_wide_map() -> void:
	_wide = (get_script() as GDScript).new()
	_wide.set(&"_is_wide", true)
	_wide.set(&"reach", wide_reach)
	_wide.set(&"map_pixels", wide_pixels)
	_wide.set(&"height_pixels", wide_pixels)
	add_child(_wide)
	# Looks further apart, up to 60 kilometres away.
	(_wide.get(&"_material") as ShaderMaterial).set_shader_parameter(&"hop", 60.0)
	(_wide.get(&"_material") as ShaderMaterial).set_shader_parameter(&"hop_growth", 0.075)
	_material.set_shader_parameter(&"hop_growth", 0.085)
	_material.set_shader_parameter(&"wide_height", _stored_heights(_material, "wide"))
	_material.set_shader_parameter(&"wide_reach", wide_reach)


func follow_light(towards: Vector3) -> void:
	if _wide != null:
		_wide.call(&"follow_light", towards)
	if _drawn_for != Vector3.ZERO and rad_to_deg(towards.angle_to(_drawn_for)) < redraw_angle:
		return
	_drawn_for = towards
	var flat := Vector2(towards.x, towards.z)
	_material.set_shader_parameter(&"step_dir", flat.normalized())
	_material.set_shader_parameter(&"light_slope", maxf(towards.y / maxf(flat.length(), 0.001), 0.002))
	render_target_update_mode = SubViewport.UPDATE_ONCE


## Clouds as the sky shows them: cover of the heaps and of the closed cover, 0-1.
func follow_clouds(cover: float, closed: float, clouds: Clouds, towards: Vector3) -> void:
	if _wide != null:
		_wide.call(&"follow_clouds", cover, closed, clouds, towards)
	# The two maps are redrawn in different frames.
	if _draws >= 2 and Engine.get_process_frames() % cloud_frames != (1 if _is_wide else 0):
		return
	# A very low sun would throw the shadows too far.
	_cloud_material.set_shader_parameter(&"to_light", Vector2(towards.x, towards.z) / maxf(towards.y, 0.25))
	_cloud_material.set_shader_parameter(&"cloud_travel", clouds.travel())
	_cloud_material.set_shader_parameter(&"cloud_drift", clouds.drift)
	_cloud_material.set_shader_parameter(&"floor_map", clouds.floor_map().texture)
	_cloud_material.set_shader_parameter(&"floor_frame", clouds.floor_map().frame)
	_cloud_material.set_shader_parameter(&"cloud_cover", cover)
	_cloud_material.set_shader_parameter(&"layered", Weather.current.layered)
	_cloud_material.set_shader_parameter(&"fleece", Weather.current.fleece)
	# Under a closed cover the whole land is grey, without single shadows.
	_cloud_material.set_shader_parameter(&"strength", cloud_strength * (1.0 - closed))
	if _waits:
		return
	_cloud_map.render_target_update_mode = SubViewport.UPDATE_ONCE
	_asked = true


func _mix_clouds() -> void:
	_cloud_material.shader = CLOUD_SHADER
	_cloud_material.set_shader_parameter(&"mountains", get_texture())
	_cloud_material.set_shader_parameter(&"cloud_map", CloudMap.shared())
	_cloud_material.set_shader_parameter(&"cell_tex", CloudCells.shared())
	_cloud_material.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	_cloud_material.set_shader_parameter(&"reach", reach)
	if _is_wide:
		_cloud_material.set_shader_parameter(&"sky_wider", SKY_REACH / reach)
	_cloud_material.set_shader_parameter(&"land_height", _heights)
	for part: StringName in [&"land_frame", &"land_scale", &"alps_heights", &"alps_frame"]:
		var stored: Variant = _material.get_shader_parameter(part)
		if stored != null:
			_cloud_material.set_shader_parameter(part, stored)


## For a journey high above: x = 0, z = 0 becomes another point of the country, and the
## coarse map covers everything. half = half its side, metres.
func move_zero(zero: Vector2, half: float) -> void:
	if _wide == null:
		return
	RenderingServer.global_shader_parameter_set(&"mountain_shadow_reach", 1.0)
	RenderingServer.global_shader_parameter_set(&"mountain_shadow_wide_reach", half)
	for material: ShaderMaterial in [_wide.get(&"_material"), _wide.get(&"_cloud_material")]:
		material.set_shader_parameter(&"reach", half)
		material.set_shader_parameter(&"land_frame", SwissLand.frame(SwissLand.WIDE, SwissLand.WIDE_CORNER, SwissLand.WIDE_STEP, zero))
		AlpsLand.give(material, zero)
	(_wide.get(&"_cloud_material") as ShaderMaterial).set_shader_parameter(&"sky_wider", SKY_REACH / half)
	_wide.set(&"_drawn_for", Vector3.ZERO)


## The heights of the whole country are on the graphics card already.
func _stored_heights(material: ShaderMaterial, name_of: String) -> ImageTexture:
	var shape: TrueShape = TerrainShape.shared()
	material.set_shader_parameter(name_of + "_frame", SwissLand.frame(SwissLand.WIDE, SwissLand.WIDE_CORNER, SwissLand.WIDE_STEP, shape.zero))
	material.set_shader_parameter(name_of + "_scale", Vector2(65535.0 * SwissLand.UNIT, -TrueShape.SEA_LEVEL_OF_ZERO))
	AlpsLand.give(material, shape.zero)
	return shape.land.wide_heights


func _make_height_texture() -> ImageTexture:
	# Calculated land is kept on disk. Measured land is quick to read, and while one flies
	# it is not the land of the place.
	var heights: PackedFloat32Array
	if TerrainShape.shared().is_true_size():
		heights = _compute_heights()
	else:
		var store: LandStore = LandStore.open(["mountain shadow", TerrainShape.place, WorldTime.year, reach, height_pixels])
		heights = store.recall(&"heights", _compute_heights)
		store.close()
	_heights_image = Image.create_from_data(height_pixels, height_pixels, false, Image.FORMAT_RF, heights.to_byte_array())
	return ImageTexture.create_from_image(_heights_image)


func _compute_heights() -> PackedFloat32Array:
	_rows.resize(height_pixels)
	# The sky of the lab is a task of the pool itself, so not with the pool.
	Ahead.share_out(_compute_row, height_pixels)
	var heights := PackedFloat32Array()
	for row: PackedFloat32Array in _rows:
		heights.append_array(row)
	_rows.clear()
	return heights


func _compute_row(row: int) -> void:
	var shape: TerrainShape = TerrainShape.shared()
	var line := PackedFloat32Array()
	line.resize(height_pixels)
	var z: float = ((row + 0.5) / height_pixels * 2.0 - 1.0) * reach
	for i: int in height_pixels:
		line[i] = shape.compute_height(((i + 0.5) / height_pixels * 2.0 - 1.0) * reach, z)
	_rows[row] = line
