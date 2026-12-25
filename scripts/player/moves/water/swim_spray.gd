class_name SwimSpray
extends Node3D
## Drops, foam and bubbles of the Swimmer.

var _drops := GPUParticles3D.new()
var _mist := GPUParticles3D.new()
var _kick := GPUParticles3D.new()
var _bubbles := GPUParticles3D.new()
var _step: float = 0.0


func _ready() -> void:
	_set_up(_mist, 14, 0.45, 0.42, true)
	_shape(_mist, 60.0, Vector2(0.4, 1.6), -2.5)
	_color(_mist, Color(0.90, 0.97, 1.0, 0.07))
	_set_up(_drops, 300, 1.05, 0.024, true)
	_shape(_drops, 32.0, Vector2(2.2, 5.2), -9.8)
	_set_up(_kick, 130, 0.5, 0.024, false)
	_shape(_kick, 38.0, Vector2(0.9, 2.3), -9.8)
	_set_up(_bubbles, 110, 1.1, 0.030, false)
	_shape(_bubbles, 180.0, Vector2(0.1, 0.5), 1.1)
	_color(_bubbles, Color(0.75, 0.95, 1.0, 0.55))


## strength: 1 = a jump from a wall.
func splash(at: Vector3, strength: float) -> void:
	_drops.global_position = at
	_drops.amount_ratio = clampf(strength, 0.25, 1.0)
	var way: ParticleProcessMaterial = _drops.process_material
	way.initial_velocity_max = 3.0 + 3.0 * strength
	way.emission_sphere_radius = 0.25 + 0.2 * strength
	_drops.restart()
	_mist.global_position = at + Vector3.UP * 0.1
	_mist.amount_ratio = _drops.amount_ratio
	_mist.restart()


func follow(swims: Swimmer, delta: float) -> void:
	var here: Vector3 = swims.player.global_position
	var v: Vector3 = swims.player.velocity
	var on_top: bool = swims.at == Swimmer.At.SURFACE
	var going: float = v.length()
	var way: Vector3 = v.normalized() if going > 0.3 else Vector3.ZERO
	_kick.emitting = on_top and going > 2.0
	_kick.amount_ratio = clampf(going / 8.0, 0.2, 1.0)
	_kick.global_position = Vector3(here.x, here.y + swims.surface_above() + Swimmer.MIDDLE, here.z) - way * 0.95
	_bubbles.emitting = swims.at == Swimmer.At.UNDER and going > 3.0 and swims.surface_above() > 0.3
	_bubbles.amount_ratio = 1.0 if swims.dash > 0.0 else 0.35
	_bubbles.global_position = here + Vector3.UP * Swimmer.MIDDLE - way * 0.6
	_step += going * delta
	if on_top and _step > 0.45:
		_step = 0.0
		WaterRipples.touch(here - way * 0.7, 0.34, 0.012 + 0.0015 * minf(going, 8.0))


func _set_up(cloud: GPUParticles3D, count: int, life: float, size: float, once: bool) -> void:
	var sheet := QuadMesh.new()
	sheet.size = Vector2(size, size)
	var paint := StandardMaterial3D.new()
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	paint.billboard_keep_scale = true
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.albedo_texture = SkiEffects._round()
	paint.albedo_color = Color(0.90, 0.97, 1.0, 0.75)
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	# After the water, or it would lie under it.
	paint.render_priority = 104
	sheet.material = paint
	cloud.draw_pass_1 = sheet
	cloud.amount = count
	cloud.lifetime = life
	cloud.one_shot = once
	cloud.explosiveness = 0.95 if once else 0.0
	cloud.emitting = false
	cloud.local_coords = false
	cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cloud.top_level = true
	add_child(cloud)


func _color(cloud: GPUParticles3D, color: Color) -> void:
	((cloud.draw_pass_1 as QuadMesh).material as StandardMaterial3D).albedo_color = color


func _shape(cloud: GPUParticles3D, spread: float, speeds: Vector2, pull: float) -> void:
	var way := ParticleProcessMaterial.new()
	way.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	way.emission_sphere_radius = 0.18
	way.direction = Vector3.UP
	way.spread = spread
	way.initial_velocity_min = speeds.x
	way.initial_velocity_max = speeds.y
	way.gravity = Vector3(0, pull, 0)
	way.scale_min = 0.4
	way.scale_max = 1.6
	cloud.process_material = way
