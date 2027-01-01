class_name WaterRipples
extends Node
## Rings and wakes on the water round the player: small waves calculated on the
## graphics card. Wading makes them here; a boat calls touch(). Without a
## graphics card (headless) nothing happens.

@export var cells: int = 256
@export var square: float = 30.0            ## metres the waves can run in
@export var wave_speed: float = 1.7         ## m/s
@export var steps_per_second: float = 60.0
@export var kept_per_second: float = 0.52   ## height left after one second
@export var foam_per_second: float = 0.62
@export var wading_push: float = 0.007
## Seconds without a touch until the calculation rests.
@export var rest_after: float = 9.0

const SHADER: RDShaderFile = preload("res://shaders/water_ripples.glsl")
const MOST_TOUCHES: int = 5                 ## fits into the 128 bytes of a push constant

static var _touches: Array[Vector4] = []

var material: ShaderMaterial

var _shape: TerrainShape = TerrainShape.shared()
var _device: RenderingDevice
var _program: RID
var _pipeline: RID
var _pictures: Array[RID] = []
var _reading: Array[RID] = []
var _writing: Array[RID] = []
var _shown := Texture2DRD.new()
var _middle := Vector2i.ZERO
var _newest: int = 0
var _owed: float = 0.0
var _still_for: float = 1000.0
var _stride: float = 0.0


## Pushes the water up (or down) by some metres. Call it every physics frame
## for something that moves, once for a splash.
static func touch(at: Vector3, radius: float, push: float) -> void:
	if _touches.size() < 24:
		_touches.append(Vector4(at.x, at.z, radius, push))


## Not _ready: the stream takes a place out of the tree and hangs it in again.
func _enter_tree() -> void:
	_touches.clear()
	_device = RenderingServer.get_rendering_device()
	if _device == null:
		set_physics_process(false)
		set_process(false)
		return
	RenderingServer.call_on_render_thread(_set_up)


func _exit_tree() -> void:
	if _device != null:
		_shown.texture_rd_rid = RID()
		RenderingServer.call_on_render_thread(_clean_up.bind(_device, [_pipeline, _program] + _pictures))
		_pictures = []
		_reading.clear()
		_writing.clear()
		_device = null


func _physics_process(delta: float) -> void:
	var player: CharacterBody3D = get_tree().get_first_node_in_group(&"player")
	if player == null or not player.is_physics_processing():
		return
	var at: Vector3 = player.global_position
	var depth: float = _shape.water_depth_at(at.x, at.z)
	if depth < 0.06 or at.y > _shape.water_level_at(at.x, at.z):
		return
	var speed: float = Vector2(player.velocity.x, player.velocity.z).length()
	if speed < 0.2:
		return
	# The legs push in turn.
	_stride += speed * delta * 2.4
	var side: Vector3 = player.velocity.normalized().cross(Vector3.UP) * 0.17 * signf(sin(_stride))
	touch(at + side + player.velocity.normalized() * 0.15, 0.22, wading_push * minf(speed, 3.0) * absf(sin(_stride)))


func _process(delta: float) -> void:
	_still_for = 0.0 if not _touches.is_empty() else _still_for + delta
	if _pictures.is_empty() or _still_for > rest_after:
		material.set_shader_parameter(&"ripple_area", Vector4.ZERO)
		return
	_owed = minf(_owed + delta * steps_per_second, 4.0)
	var steps: int = int(_owed)
	if steps == 0:
		return
	_owed -= steps
	var player: Node3D = get_tree().get_first_node_in_group(&"player")
	var metres: float = square / cells
	var middle: Vector2i = _middle
	if player != null:
		middle = Vector2i((Vector2(player.global_position.x, player.global_position.z) / metres).round())
	for i: int in steps:
		var bytes: PackedByteArray = _step_values(middle, metres, steps)
		RenderingServer.call_on_render_thread(_calculate.bind(_newest, bytes))
		_newest = 1 - _newest
		_middle = middle
	_touches.clear()
	_shown.texture_rd_rid = _pictures[_newest]
	material.set_shader_parameter(&"ripple_tex", _shown)
	material.set_shader_parameter(&"ripple_area", Vector4(middle.x * metres, middle.y * metres, square, 1.0 - smoothstep(rest_after - 3.0, rest_after, _still_for)))


## The push constant of water_ripples.glsl.
func _step_values(middle: Vector2i, metres: float, steps: int) -> PackedByteArray:
	var moved: Vector2i = middle - _middle
	var count: int = mini(_touches.size(), MOST_TOUCHES)
	var bytes: PackedByteArray = PackedInt32Array([moved.x, moved.y]).to_byte_array()
	bytes.append_array(PackedFloat32Array([pow(wave_speed / steps_per_second / metres, 2.0), pow(kept_per_second, 1.0 / steps_per_second), pow(foam_per_second, 1.0 / steps_per_second)]).to_byte_array())
	bytes.append_array(PackedInt32Array([count]).to_byte_array())
	var values := PackedFloat32Array([0.0, 0.0])
	for i: int in MOST_TOUCHES:
		# Newest first, so that a slow frame does not lag behind.
		var found: Vector4 = _touches[_touches.size() - 1 - i] if i < count else Vector4.ZERO
		values.append_array([found.x / metres - middle.x + cells * 0.5, found.y / metres - middle.y + cells * 0.5, found.z / metres, found.w / steps])
	bytes.append_array(values.to_byte_array())
	return bytes


func _set_up() -> void:
	_program = _device.shader_create_from_spirv(SHADER.get_spirv())
	_pipeline = _device.compute_pipeline_create(_program)
	var format := RDTextureFormat.new()
	format.format = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
	format.width = cells
	format.height = cells
	format.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT
	var made: Array[RID] = []
	for i: int in 2:
		var picture: RID = _device.texture_create(format, RDTextureView.new())
		_device.texture_clear(picture, Color(0, 0, 0, 0), 0, 1, 0, 1)
		var uniform := RDUniform.new()
		uniform.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
		uniform.binding = 0
		uniform.add_id(picture)
		_reading.append(_device.uniform_set_create([uniform], _program, 0))
		_writing.append(_device.uniform_set_create([uniform], _program, 1))
		made.append(picture)
	_pictures = made


func _calculate(from: int, values: PackedByteArray) -> void:
	var list: int = _device.compute_list_begin()
	_device.compute_list_bind_compute_pipeline(list, _pipeline)
	_device.compute_list_bind_uniform_set(list, _reading[from], 0)
	_device.compute_list_bind_uniform_set(list, _writing[1 - from], 1)
	_device.compute_list_set_push_constant(list, values, values.size())
	_device.compute_list_dispatch(list, ceili(cells / 8.0), ceili(cells / 8.0), 1)
	_device.compute_list_end()


static func _clean_up(device: RenderingDevice, things: Array) -> void:
	for thing: RID in things:
		if thing.is_valid():
			device.free_rid(thing)
