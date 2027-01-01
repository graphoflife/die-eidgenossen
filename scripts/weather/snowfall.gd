extends Node3D
## Falling snow around the camera. How much of the weather falls as snow
## depends on the height, and only the weather system knows that.

@export var flake_count: int = 9000
@export var fall_speed: float = 1.5
@export var wind_share: float = 0.85

var _material := ShaderMaterial.new()
var _multimesh := MultiMesh.new()
var _fallen := Vector3.ZERO


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	_material.shader = preload("res://shaders/snow_flakes.gdshader")
	_material.render_priority = 21
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_multimesh.use_custom_data = true
	_multimesh.mesh = QuadMesh.new()
	_multimesh.instance_count = flake_count
	for i: int in flake_count:
		_multimesh.set_instance_transform(i, Transform3D.IDENTITY)
		_multimesh.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), float(i) / flake_count))
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = _multimesh
	instance.material_override = _material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The shader puts it around the eye, and in the open land that may be 30 km from here.
	instance.custom_aabb = AABB(Vector3.ONE * -60000.0, Vector3.ONE * 120000.0)
	add_child(instance)


func _process(delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var amount: float = Weather.snowfall_at(camera.global_position.y)
	visible = amount > 0.01
	if not visible:
		return
	# Flakes are ordered, so drawing fewer of them just thins the snow.
	_multimesh.visible_instance_count = int(flake_count * amount * float(Quality.values.grass_share))
	var velocity := Vector3(Weather.wind.x * wind_share, -fall_speed, Weather.wind.y * wind_share)
	_fallen += velocity * delta
	_material.set_shader_parameter(&"amount", 1.0)
	_material.set_shader_parameter(&"fallen", _fallen)
	_material.set_shader_parameter(&"velocity", velocity)
	var environment: Environment = get_world_3d().environment
	if environment != null:
		_material.set_shader_parameter(&"flake_color", environment.ambient_light_color.srgb_to_linear() * 1.9)
