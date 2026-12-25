class_name RotorDust
extends CPUParticles3D
## The wind of the rotor blows dust away in a ring when the ground is near.

const REACH: float = 9.0


func _init() -> void:
	top_level = true
	emitting = false
	amount = 50
	lifetime = 1.0
	emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	emission_ring_axis = Vector3.UP
	emission_ring_radius = 3.6
	emission_ring_inner_radius = 2.4
	emission_ring_height = 0.1
	direction = Vector3.UP
	spread = 25.0
	gravity = Vector3.ZERO
	initial_velocity_min = 0.3
	initial_velocity_max = 1.0
	radial_accel_min = 14.0
	radial_accel_max = 24.0
	damping_min = 4.0
	damping_max = 6.0
	scale_amount_min = 0.5
	scale_amount_max = 1.3
	var tones := Gradient.new()
	tones.set_color(0, Color(0.80, 0.78, 0.72, 0.0))
	tones.add_point(0.25, Color(0.80, 0.78, 0.72, 0.15))
	tones.set_color(tones.get_point_count() - 1, Color(0.85, 0.84, 0.80, 0.0))
	color_ramp = tones
	mesh = SmokePuff.soft_ball(1.4)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func show_state(at: Vector3, ground: float, turning: float) -> void:
	var near: float = clampf(1.0 - (at.y - ground) / REACH, 0.0, 1.0) * turning
	emitting = near > 0.12
	global_position = Vector3(at.x, ground + 0.15, at.z)
	speed_scale = 0.7 + near
