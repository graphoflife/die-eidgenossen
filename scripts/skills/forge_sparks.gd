class_name ForgeSparks
extends Node3D
## Sparks that fly off hot iron: long bright streaks that fall in curves, and a
## flash of light. fly(1) is a good blow.

const MANY: int = 260

var _streaks := GPUParticles3D.new()
var _dots := GPUParticles3D.new()
var _flash := OmniLight3D.new()
var _light: float = 0.0


func _ready() -> void:
	_set_up(_streaks, MANY, 0.75, Vector2(0.012, 0.13), true, Vector2(2.5, 7.0))
	_set_up(_dots, 120, 1.3, Vector2(0.018, 0.018), false, Vector2(1.0, 4.0))
	_flash.light_color = Color(1.0, 0.62, 0.28)
	_flash.omni_range = 7.0
	_flash.light_energy = 0.0
	add_child(_flash)


func fly(at: Vector3, much: float) -> void:
	for cloud: GPUParticles3D in [_streaks, _dots]:
		cloud.global_position = at
		cloud.amount_ratio = clampf(much * 0.7, 0.15, 1.0)
		(cloud.process_material as ParticleProcessMaterial).initial_velocity_max = (7.0 if cloud == _streaks else 4.0) * lerpf(0.7, 1.4, minf(much, 1.5) / 1.5)
		cloud.restart()
	_flash.global_position = at + Vector3.UP * 0.3
	_light = 2.0 * much


func _process(delta: float) -> void:
	_light = lerpf(_light, 0.0, 1.0 - exp(-9.0 * delta))
	_flash.light_energy = _light


func _set_up(cloud: GPUParticles3D, count: int, life: float, size: Vector2, streak: bool, speed: Vector2) -> void:
	var sheet := QuadMesh.new()
	sheet.size = size
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	paint.vertex_color_use_as_albedo = true
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	if not streak:
		paint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	sheet.material = paint
	cloud.draw_pass_1 = sheet
	cloud.amount = count
	cloud.lifetime = life
	cloud.one_shot = true
	cloud.explosiveness = 0.97
	cloud.emitting = false
	cloud.top_level = true
	cloud.visibility_aabb = AABB(Vector3.ONE * -6.0, Vector3.ONE * 12.0)
	if streak:
		cloud.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	var way := ParticleProcessMaterial.new()
	way.direction = Vector3.UP
	way.spread = 82.0
	way.initial_velocity_min = speed.x
	way.initial_velocity_max = speed.y
	way.gravity = Vector3.DOWN * 9.0
	way.damping_min = 0.5
	way.damping_max = 2.0
	way.scale_min = 0.5
	way.scale_max = 1.4
	way.lifetime_randomness = 0.6
	var ramp := Gradient.new()
	ramp.set_color(0, Color(2.2, 0.85, 0.14, 1.0))
	ramp.set_color(1, Color(0.9, 0.06, 0.01, 0.0))
	ramp.add_point(0.45, Color(1.5, 0.28, 0.02, 1.0))
	var colours := GradientTexture1D.new()
	colours.gradient = ramp
	colours.use_hdr = true
	way.color_ramp = colours
	cloud.process_material = way
	add_child(cloud)
