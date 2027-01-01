class_name VanishPuff
extends CPUParticles3D
## A dead animal goes up in a puff of smoke: a few thick white balls that burst
## apart, rise a little and are gone within a second.

const LASTS: float = 0.95
const BALLS: int = 15
const TONE_LIGHT := Color(0.74, 0.73, 0.70)
const TONE_DARK := Color(0.50, 0.51, 0.56)

static var _ball: QuadMesh


## large: length of the animal, metres. at: the middle of its body.
static func burst(parent: Node, at: Vector3, large: float) -> void:
	var made := VanishPuff.new()
	parent.add_child(made)
	made._fit(clampf(large, 0.15, 2.6))
	made.global_position = at
	made.emitting = true


func _init() -> void:
	emitting = false
	one_shot = true
	local_coords = false
	explosiveness = 0.90
	amount = BALLS
	lifetime = LASTS
	lifetime_randomness = 0.35
	direction = Vector3.UP
	spread = 100.0
	emission_shape = EMISSION_SHAPE_SPHERE
	var grows := Curve.new()
	grows.add_point(Vector2(0, 0.45))
	grows.add_point(Vector2(0.16, 1.0))
	grows.add_point(Vector2(1, 0.55))
	scale_amount_curve = grows
	var thins := Gradient.new()
	thins.set_color(0, Color.WHITE)
	thins.add_point(0.30, Color.WHITE)
	thins.set_color(thins.get_point_count() - 1, Color(1, 1, 1, 0))
	color_ramp = thins
	var tones := Gradient.new()
	tones.set_color(0, TONE_DARK)
	tones.set_color(1, TONE_LIGHT)
	color_initial_ramp = tones
	mesh = _made_ball()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	finished.connect(queue_free)


func _fit(large: float) -> void:
	emission_sphere_radius = large * 0.22
	scale_amount_min = large * 0.50
	scale_amount_max = large * 0.92
	initial_velocity_min = large * 0.7
	initial_velocity_max = large * 2.2
	damping_min = large * 2.0
	damping_max = large * 3.2
	gravity = Vector3(0, large * 0.9, 0)


static func _made_ball() -> QuadMesh:
	if _ball == null:
		var paint := ShaderMaterial.new()
		paint.shader = preload("res://shaders/vanish_puff.gdshader")
		paint.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
		_ball = QuadMesh.new()
		_ball.material = paint
	return _ball
