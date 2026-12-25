class_name TitleAir
extends Node3D
## What flies around the fire of the title: sparks and smoke.

@export var sparks: int = 14
@export var smoke: int = 14
## The sparks keep away from here: before a dark coat they look like holes.
var away_from := Vector3.INF
@export var keeps_away: float = 0.9


func _ready() -> void:
	add_child(_particles(sparks, 2.6, 0.009, _spark_paint(), Vector2(0.9, 1.9), 0.55))
	add_child(_particles(smoke, 5.0, 0.85, _smoke_paint(), Vector2(0.45, 0.8), 0.25))


func _process(_delta: float) -> void:
	var away := Vector3.ZERO
	if away_from != Vector3.INF:
		away = global_position - away_from
		away = Vector3(away.x, 0, away.z).normalized()
	for one: Node in get_children():
		if one is GPUParticles3D:
			var flow := (one as GPUParticles3D).process_material as ParticleProcessMaterial
			var drift := Vector3(Weather.wind.x, 0, Weather.wind.y) * 0.16
			drift -= away * minf(drift.dot(away), 0.0)
			flow.gravity = drift + away * keeps_away + Vector3.UP * 0.35


func _particles(count: int, seconds: float, big: float, paint: Material, rise: Vector2, stray: float) -> GPUParticles3D:
	var flow := ParticleProcessMaterial.new()
	flow.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	flow.emission_sphere_radius = 0.22
	flow.direction = Vector3.UP
	flow.spread = 16.0
	flow.initial_velocity_min = rise.x
	flow.initial_velocity_max = rise.y
	flow.scale_min = 0.5
	flow.scale_max = 1.3
	flow.turbulence_enabled = true
	flow.turbulence_noise_strength = stray
	flow.turbulence_noise_scale = 1.6
	flow.angle_max = 360.0
	var fade := Curve.new()
	for point: Vector2 in [Vector2(0, 0), Vector2(0.12, 1), Vector2(0.6, 0.7), Vector2(1, 0)]:
		fade.add_point(point)
	var fades := CurveTexture.new()
	fades.curve = fade
	flow.alpha_curve = fades
	var quad := QuadMesh.new()
	quad.size = Vector2(big, big)
	quad.material = paint
	var made := GPUParticles3D.new()
	made.amount = count
	made.lifetime = seconds
	made.preprocess = seconds
	made.process_material = flow
	made.draw_pass_1 = quad
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	made.visibility_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 9, 8))
	return made


func _spark_paint() -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.vertex_color_use_as_albedo = true
	paint.albedo_color = Color(3.0, 1.55, 0.22)
	paint.albedo_texture = _soft_disc(0.55)
	paint.disable_fog = true
	return paint


func _smoke_paint() -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.vertex_color_use_as_albedo = true
	paint.albedo_color = Color(0.42, 0.38, 0.46, 0.10)
	paint.albedo_texture = _soft_disc(0.0)
	paint.roughness = 1.0
	paint.disable_receive_shadows = true
	return paint


func _soft_disc(solid: float) -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color.WHITE)
	gradient.set_color(1, Color(1, 1, 1, 0))
	if solid > 0.0:
		gradient.add_point(solid * 0.5, Color.WHITE)
	var made := GradientTexture2D.new()
	made.gradient = gradient
	made.fill = GradientTexture2D.FILL_RADIAL
	made.fill_from = Vector2(0.5, 0.5)
	made.fill_to = Vector2(1.0, 0.5)
	made.width = 48
	made.height = 48
	return made
