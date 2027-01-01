class_name CloudEffect
extends CompositorEffect
## Draws the clouds that stand in space, on the graphics card, right after the sky and before rain,
## water and glass: walk along some rays at a part of the full size, settle over the last pictures,
## lay over the picture. Runs on the thread of the renderer. What it draws comes from Clouds.

## How many numbers clouds.gd hands over, see `look`.
const LOOK_FLOATS: int = 52
const STEPS: Array[RDShaderFile] = [
	preload("res://shaders/clouds_march.glsl"), preload("res://shaders/clouds_settle.glsl"), preload("res://shaders/clouds_lay.glsl")]
const CONTEXT: StringName = &"clouds"
const HALF: int = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
const VEIL_FORMAT: int = RenderingDevice.DATA_FORMAT_R16G16_SFLOAT
const USED: int = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
const GROUP: int = 8
## One ray for so many pixels of cloud each way, and whose turn it is. Also in cloud_data.glslinc.
const BLOCK: int = 2
const TURNS: Array[Vector2] = [Vector2(0, 0), Vector2(1, 1), Vector2(1, 0), Vector2(0, 1)]

## Is there anything to draw? The memory of older pictures is forgotten when not.
var is_drawn: bool = false
## One pixel of cloud for so many pixels of the picture, each way.
var pixel_size: int = 2
## The end of the data block of cloud_data.glslinc, from `turn` on.
var look := PackedFloat32Array()
## Kilometres: where the point zero of the scene lies among the clouds (x, height, z).
var zero_among_clouds: Array[float] = [0.0, 0.0, 0.0]
var pictures: Array[Texture] = []
## The view whose veil all shaders read, and the call that hands it over: veil(texture).
var main_target: RID
var give_veil: Callable

var _card: RenderingDevice
## Made once for all places: making them again would stop the picture at each arrival.
static var _programs: Array[RID] = []
static var _pipelines: Array[RID] = []
var _smooth: RID
var _smooth_tiled: RID
var _sharp: RID
var _data: RID
var _veil: RID
var _old_veil: RID
var _veil_size := Vector2i.ZERO
var _beat: int = 0
## What each view remembers of its last picture: [before, eye, newest].
var _past: Dictionary[RID, Array] = {}


func _init() -> void:
	effect_callback_type = CompositorEffect.EFFECT_CALLBACK_TYPE_POST_SKY
	access_resolved_depth = true
	_card = RenderingServer.get_rendering_device()
	if _card != null:
		RenderingServer.call_on_render_thread(_set_up)


func _set_up() -> void:
	for file: RDShaderFile in STEPS if _programs.is_empty() else [] as Array[RDShaderFile]:
		var program: RID = _card.shader_create_from_spirv(file.get_spirv())
		_programs.append(program)
		_pipelines.append(_card.compute_pipeline_create(program))
	_smooth = _sampler(RenderingDevice.SAMPLER_FILTER_LINEAR, RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE)
	_smooth_tiled = _sampler(RenderingDevice.SAMPLER_FILTER_LINEAR, RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT)
	_sharp = _sampler(RenderingDevice.SAMPLER_FILTER_NEAREST, RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE)
	_data = _card.uniform_buffer_create((16 * 3 + 12 + LOOK_FLOATS) * 4)


func _sampler(filter: int, repeat: int) -> RID:
	var state := RDSamplerState.new()
	state.min_filter = filter as RenderingDevice.SamplerFilter
	state.mag_filter = filter as RenderingDevice.SamplerFilter
	state.mip_filter = filter as RenderingDevice.SamplerFilter
	state.repeat_u = repeat as RenderingDevice.SamplerRepeatMode
	state.repeat_v = repeat as RenderingDevice.SamplerRepeatMode
	state.repeat_w = repeat as RenderingDevice.SamplerRepeatMode
	return _card.sampler_create(state)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _card != null:
		var mine: Array[RID] = [_smooth, _smooth_tiled, _sharp, _data, _veil, _old_veil]
		RenderingServer.call_on_render_thread(_clean_up.bind(_card, mine))


static func _clean_up(card: RenderingDevice, mine: Array[RID]) -> void:
	for one: RID in mine:
		if one.is_valid():
			card.free_rid(one)


func _render_callback(_type: int, render_data: RenderData) -> void:
	var buffers: RenderSceneBuffersRD = render_data.get_render_scene_buffers()
	if buffers == null or _pipelines.is_empty() or look.size() != LOOK_FLOATS:
		return
	var size: Vector2i = buffers.get_internal_size()
	var view: RenderSceneData = render_data.get_render_scene_data()
	if size.x < 16 or size.y < 16:
		return
	var id: RID = buffers.get_render_target()
	var is_main: bool = id == main_target
	if is_main:
		_fit_veil(size)
	var projection: Projection = view.get_cam_projection()
	if not is_drawn or projection.is_orthogonal():
		_past.erase(id)
		if is_main:
			_card.texture_clear(_veil, Color(0, 0, 0, 0), 0, 1, 0, 1)
		return
	@warning_ignore("integer_division")
	var small: Vector2i = (size + Vector2i.ONE * (pixel_size - 1)) / pixel_size
	@warning_ignore("integer_division")
	var rays: Vector2i = (small + Vector2i.ONE * (BLOCK - 1)) / BLOCK
	if buffers.has_texture(CONTEXT, &"kept_0") and buffers.get_texture_slice_size(CONTEXT, &"kept_0", 0) != small:
		buffers.clear_context(CONTEXT)
		_past.erase(id)
	for part: StringName in [&"now", &"now_way", &"kept_0", &"kept_1", &"kept_way_0", &"kept_way_1"] as Array[StringName]:
		if not buffers.has_texture(CONTEXT, part):
			_past.erase(id)
			buffers.create_texture(CONTEXT, part, HALF as RenderingDevice.DataFormat, USED, RenderingDevice.TEXTURE_SAMPLES_1, rays if String(part).begins_with("now") else small, 1, 1, true, false)
	if not is_main and not buffers.has_texture(CONTEXT, &"veil"):
		buffers.create_texture(CONTEXT, &"veil", VEIL_FORMAT as RenderingDevice.DataFormat, USED, RenderingDevice.TEXTURE_SAMPLES_1, size, 1, 1, true, false)
	var newest: int = 1 - int(_past[id][2]) if _past.has(id) else 0
	_tell(id, view.get_cam_transform(), projection, small, size, newest)
	var depth: RID = buffers.get_depth_layer(0)
	var kept: RID = _part(buffers, "kept_%d" % newest)
	var kept_way: RID = _part(buffers, "kept_way_%d" % newest)
	var noise: Array[RID] = []
	for picture: Texture in pictures:
		noise.append(RenderingServer.texture_get_rd_texture(picture.get_rid()))
		if not noise[-1].is_valid():
			return
	_card.draw_command_begin_label("Clouds", Color.WHITE)
	_run(0, rays, [[_sharp, depth], [_smooth_tiled, noise[0]], [_smooth_tiled, noise[1]], [_smooth_tiled, noise[2]], [_smooth_tiled, noise[3]], [_smooth, noise[4]],
			[_part(buffers, "now")], [_part(buffers, "now_way")]])
	_run(1, small, [[_sharp, _part(buffers, "now")], [_sharp, _part(buffers, "now_way")], [_smooth, _part(buffers, "kept_%d" % (1 - newest))], [_smooth, _part(buffers, "kept_way_%d" % (1 - newest))], [_sharp, depth],
			[kept], [kept_way]])
	_run(2, size, [[_sharp, depth], [_sharp, kept], [_sharp, kept_way], [buffers.get_color_layer(0)], [_veil if is_main else _part(buffers, "veil")]])
	_card.draw_command_end_label()


func _part(buffers: RenderSceneBuffersRD, part: String) -> RID:
	return buffers.get_texture(CONTEXT, part)


## One step over a picture of this size. Each entry: [sampler, texture] to read or [texture] to write.
func _run(step: int, size: Vector2i, entries: Array[Array]) -> void:
	var data := RDUniform.new()
	data.uniform_type = RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER
	data.binding = 0
	data.add_id(_data)
	var uniforms: Array[RDUniform] = [data]
	for i: int in entries.size():
		var one := RDUniform.new()
		one.binding = i + 1
		one.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE if entries[i].size() == 2 else RenderingDevice.UNIFORM_TYPE_IMAGE
		for id: RID in entries[i]:
			one.add_id(id)
		uniforms.append(one)
	var list: int = _card.compute_list_begin()
	_card.compute_list_bind_compute_pipeline(list, _pipelines[step])
	_card.compute_list_bind_uniform_set(list, UniformSetCacheRD.get_cache(_programs[step], 0, uniforms), 0)
	@warning_ignore("integer_division")
	_card.compute_list_dispatch(list, (size.x + GROUP - 1) / GROUP, (size.y + GROUP - 1) / GROUP, 1)
	_card.compute_list_end()


## Fills the block of cloud_data.glslinc and remembers this picture for the next one.
func _tell(id: RID, camera: Transform3D, projection: Projection, small: Vector2i, size: Vector2i, newest: int) -> void:
	_beat = (_beat + 1) % 1024
	# Numbers of 64 bits: far from the point zero a Vector3 would tremble.
	var eye: Array[float] = [zero_among_clouds[0] + camera.origin.x * 0.001, zero_among_clouds[1] + camera.origin.y * 0.001, zero_among_clouds[2] + camera.origin.z * 0.001]
	var has_past: bool = _past.has(id)
	var last: Array = _past[id] if has_past else [Projection.IDENTITY, eye, 0]
	var gone: Array[float] = [eye[0] - last[1][0], eye[1] - last[1][1], eye[2] - last[1][2]]
	# A leap to somewhere else: nothing of the old picture is true.
	if absf(gone[0]) + absf(gone[1]) + absf(gone[2]) > 0.4:
		has_past = false
	var turn := Transform3D(camera.basis.orthonormalized(), Vector3.ZERO)
	var values := PackedFloat32Array()
	_add(values, projection.inverse())
	_add(values, Projection(turn))
	_add(values, last[0])
	values.append_array([eye[0], eye[1], eye[2], float(_beat), gone[0], gone[1], gone[2], 1.0 if has_past else 0.0,
			small.x, small.y, size.x, size.y])
	values.append_array(look)
	values[16 * 3 + 12] = TURNS[_beat % 4].x
	values[16 * 3 + 13] = TURNS[_beat % 4].y
	var bytes: PackedByteArray = values.to_byte_array()
	_card.buffer_update(_data, 0, bytes.size(), bytes)
	_past[id] = [projection * Projection(turn.inverse()), eye, newest]


func _add(values: PackedFloat32Array, matrix: Projection) -> void:
	for column: Vector4 in [matrix.x, matrix.y, matrix.z, matrix.w] as Array[Vector4]:
		values.append_array([column.x, column.y, column.z, column.w])


## The veil of the view one plays in: as large as its picture.
func _fit_veil(size: Vector2i) -> void:
	if size == _veil_size:
		return
	_veil_size = size
	if _old_veil.is_valid():
		_card.free_rid(_old_veil)
	# Until all shaders have the new one the old one is still read.
	_old_veil = _veil
	var format := RDTextureFormat.new()
	format.format = VEIL_FORMAT as RenderingDevice.DataFormat
	format.width = size.x
	format.height = size.y
	format.usage_bits = USED
	_veil = _card.texture_create(format, RDTextureView.new())
	_card.texture_clear(_veil, Color(0, 0, 0, 0), 0, 1, 0, 1)
	give_veil.call_deferred(_veil)
