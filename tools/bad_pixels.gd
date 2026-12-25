class_name BadPixels
extends CompositorEffect
## Looks at the picture before it is squeezed to the screen and counts, on the
## graphics chip, the pixels that are infinite or not a number. One of these sits
## at each stage of drawing, see BadPixels.all(). For tests only: asking the chip
## for the answer is slow.

const STAGES: Dictionary[StringName, int] = {
	&"opaque": EFFECT_CALLBACK_TYPE_POST_OPAQUE, &"sky": EFFECT_CALLBACK_TYPE_POST_SKY,
	&"transparent": EFFECT_CALLBACK_TYPE_POST_TRANSPARENT}
## All bits of the exponent set = infinite or not a number.
const CODE: String = """#version 450
layout(local_size_x = 8, local_size_y = 8) in;
layout(set = 0, binding = 0) uniform sampler2D picture;
layout(set = 0, binding = 1, std430) buffer Found { uint bad; uint left; uint top; uint seen; } found;
void main() {
	ivec2 at = ivec2(gl_GlobalInvocationID.xy);
	if (any(greaterThanEqual(at, textureSize(picture, 0)))) return;
	uvec3 bits = floatBitsToUint(texelFetch(picture, at, 0).rgb) & 0x7F800000u;
	atomicAdd(found.seen, 1u);
	if (any(equal(bits, uvec3(0x7F800000u)))) {
		atomicAdd(found.bad, 1u);
		atomicMin(found.left, uint(at.x));
		atomicMin(found.top, uint(at.y));
	}
}
"""

var stage: StringName
## Of the last look; -1 = not looked yet.
var bad: int = -1
var seen: int = 0
## Left and upper edge of the damage, pixels.
var corner := Vector2i(-1, -1)
var _shader: RID
var _pipeline: RID
var _sampler: RID
var _answer: RID


static func all() -> Compositor:
	var made := Compositor.new()
	var effects: Array[CompositorEffect] = []
	for id: StringName in STAGES:
		var one := BadPixels.new()
		one.stage = id
		one.effect_callback_type = STAGES[id] as EffectCallbackType
		effects.append(one)
	made.compositor_effects = effects
	return made


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		var device: RenderingDevice = RenderingServer.get_rendering_device()
		for one: RID in [_answer, _sampler, _shader]:
			if one.is_valid():
				device.free_rid(one)


func _prepare(device: RenderingDevice) -> void:
	var source := RDShaderSource.new()
	source.source_compute = CODE
	var made: RDShaderSPIRV = device.shader_compile_spirv_from_source(source)
	if made.compile_error_compute != "":
		push_error(made.compile_error_compute)
	_shader = device.shader_create_from_spirv(made)
	_pipeline = device.compute_pipeline_create(_shader)
	_sampler = device.sampler_create(RDSamplerState.new())
	_answer = device.storage_buffer_create(16)


func _render_callback(_type: int, data: RenderData) -> void:
	var buffers := data.get_render_scene_buffers() as RenderSceneBuffersRD
	if buffers == null or buffers.get_internal_size().x == 0:
		return
	var device: RenderingDevice = RenderingServer.get_rendering_device()
	if not _pipeline.is_valid():
		_prepare(device)
	device.buffer_update(_answer, 0, 16, PackedInt32Array([0, -1, -1, 0]).to_byte_array())
	var picture := RDUniform.new()
	picture.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
	picture.add_id(_sampler)
	picture.add_id(buffers.get_color_layer(0))
	var answer := RDUniform.new()
	answer.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
	answer.binding = 1
	answer.add_id(_answer)
	var bound: RID = UniformSetCacheRD.get_cache(_shader, 0, [picture, answer])
	var list: int = device.compute_list_begin()
	device.compute_list_bind_compute_pipeline(list, _pipeline)
	device.compute_list_bind_uniform_set(list, bound, 0)
	var size: Vector2i = buffers.get_internal_size()
	device.compute_list_dispatch(list, ceili(size.x / 8.0), ceili(size.y / 8.0), 1)
	device.compute_list_end()
	var said: PackedInt32Array = device.buffer_get_data(_answer).to_int32_array()
	bad = said[0]
	corner = Vector2i(said[1], said[2])
	seen = said[3]


## The same for a picture already fetched, half floats, three or four to a pixel.
## Looks at up to 128 x 128 places of it. -1 = another kind of picture.
static func in_picture(picture: Image) -> int:
	if picture == null or not picture.get_format() in [Image.FORMAT_RGBH, Image.FORMAT_RGBAH]:
		return -1
	var wide: int = 6 if picture.get_format() == Image.FORMAT_RGBH else 8
	var values: PackedByteArray = picture.get_data()
	var hop: int = maxi(picture.get_width() >> 7, 1)
	var sum: int = 0
	for y: int in range(0, picture.get_height(), hop):
		for x: int in range(0, picture.get_width(), hop):
			var at: int = (y * picture.get_width() + x) * wide
			for i: int in 3:
				if (values.decode_u16(at + i * 2) & 0x7C00) == 0x7C00:
					sum += 1
					break
	return sum
