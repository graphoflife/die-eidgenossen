extends Node3D
## Falling rain around the camera, the drops where it hits bare ground and water,
## and fine spray over the ground when it pours. Read from the weather system.

@export var streak_count: int = 5200
@export var splash_count: int = 900
@export var veil_count: int = 34
@export var fall_speed: float = 11.0
## How much of the wind the drops pick up.
@export var wind_share: float = 0.65

## It rains on no more than so many pieces of roof at once, the nearest.
const ROOFS: int = 8
## Lighter rain throws up no spray; as HEAVY in rain_mist.gdshader.
const MIST_FROM: float = 0.45

const STREAK_SHADER: Shader = preload("res://shaders/rain.gdshader")
const SPLASH_SHADER: Shader = preload("res://shaders/rain_splash.gdshader")
const MIST_SHADER: Shader = preload("res://shaders/rain_mist.gdshader")

var _streaks := ShaderMaterial.new()
var _splashes := ShaderMaterial.new()
var _mist := ShaderMaterial.new()
var _veils: MultiMeshInstance3D
var _fallen := Vector3.ZERO


func _ready() -> void:
	_streaks.shader = STREAK_SHADER
	_streaks.render_priority = 20
	_splashes.shader = SPLASH_SHADER
	_splashes.render_priority = 19
	_mist.shader = MIST_SHADER
	_mist.render_priority = 18
	_mist.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	var shape: TerrainShape = TerrainShape.shared()
	_splashes.set_shader_parameter(&"trodden_tex", shape.trodden_texture)
	for material: ShaderMaterial in [_splashes, _mist]:
		material.set_shader_parameter(&"height_tex", shape.height_texture)
		material.set_shader_parameter(&"water_tex", shape.water_texture)
		material.set_shader_parameter(&"land_pixels", float(TerrainShape.RES))
		material.set_shader_parameter(&"land_size", TerrainShape.SIZE)
	_add_quads(streak_count, _streaks)
	_add_quads(splash_count, _splashes)
	_veils = _add_quads(veil_count, _mist)


func _process(delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var amount: float = Weather.rainfall_at(camera.global_position.y) if camera != null else 0.0
	visible = amount > 0.01
	if not visible:
		return
	var velocity := Vector3(Weather.wind.x * wind_share, -fall_speed, Weather.wind.y * wind_share)
	_fallen += velocity * delta
	_streaks.set_shader_parameter(&"amount", amount)
	_splashes.set_shader_parameter(&"amount", amount)
	_veils.visible = amount > MIST_FROM
	_mist.set_shader_parameter(&"amount", amount)
	_mist.set_shader_parameter(&"fallen", _fallen)
	_streaks.set_shader_parameter(&"fallen", _fallen)
	_streaks.set_shader_parameter(&"velocity", velocity)
	_show_roofs(camera.global_position)
	var environment: Environment = get_world_3d().environment
	if environment != null:
		var light: Color = environment.ambient_light_color.srgb_to_linear() * 1.7
		_streaks.set_shader_parameter(&"rain_color", light)
		_splashes.set_shader_parameter(&"rain_color", light)
		_mist.set_shader_parameter(&"rain_color", light.lerp(Color.WHITE * light.get_luminance(), 0.6) * 0.8)


## Dry below roofs: whoever is in the group "roofs" says with roof_lines() where
## they are: [from, to] at the height of the eaves, and half the width.
func _show_roofs(eye: Vector3) -> void:
	var near: Array[Array] = []
	for owner_of_roof: Node in get_tree().get_nodes_in_group(&"roofs"):
		for roof: Array in owner_of_roof.call(&"roof_lines"):
			var away: float = eye.distance_to(Geometry3D.get_closest_point_to_segment(eye, roof[0], roof[1]))
			if away < 45.0:
				near.append([away, roof])
	near.sort_custom(func(one: Array, other: Array) -> bool: return one[0] < other[0])
	var from := PackedVector4Array()
	var to := PackedVector4Array()
	for i: int in ROOFS:
		var roof: Array = near[i][1] if i < near.size() else [Vector3.ZERO, Vector3.ONE, 0.0]
		from.append(Vector4(roof[0].x, roof[0].y, roof[0].z, roof[2]))
		to.append(Vector4(roof[1].x, roof[1].y, roof[1].z, 0.0))
	for material: ShaderMaterial in [_streaks, _splashes, _mist]:
		material.set_shader_parameter(&"roof_from", from)
		material.set_shader_parameter(&"roof_to", to)


func _add_quads(count: int, material: ShaderMaterial) -> MultiMeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = count
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = QuadMesh.new()
	multimesh.instance_count = count
	for i: int in count:
		multimesh.set_instance_transform(i, Transform3D.IDENTITY)
		multimesh.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), float(i) / count))
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multimesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The shader puts it around the eye, and in the open land that may be 30 km from here.
	instance.custom_aabb = AABB(Vector3.ONE * -60000.0, Vector3.ONE * 120000.0)
	add_child(instance)
	return instance
