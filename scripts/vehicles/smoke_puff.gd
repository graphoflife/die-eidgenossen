class_name SmokePuff
extends CPUParticles3D
## One burst of dark smoke, gone by itself.

const LASTS: float = 2.2


static func burst(to: Node, at: Vector3) -> void:
	var made := SmokePuff.new()
	to.add_child(made)
	made.global_position = at
	made.emitting = true


func _init() -> void:
	emitting = false
	one_shot = true
	explosiveness = 0.92
	amount = 46
	lifetime = LASTS
	direction = Vector3.UP
	spread = 80.0
	initial_velocity_min = 2.0
	initial_velocity_max = 9.0
	damping_min = 3.0
	damping_max = 5.0
	gravity = Vector3(0, 1.4, 0)
	scale_amount_min = 1.0
	scale_amount_max = 2.6
	var grows := Curve.new()
	grows.add_point(Vector2(0, 0.35))
	grows.add_point(Vector2(0.3, 0.9))
	grows.add_point(Vector2(1, 1))
	scale_amount_curve = grows
	var tones := Gradient.new()
	tones.set_color(0, Color(1.0, 0.55, 0.12, 1.0))
	tones.add_point(0.12, Color(0.16, 0.14, 0.13, 0.9))
	tones.set_color(tones.get_point_count() - 1, Color(0.35, 0.34, 0.34, 0.0))
	color_ramp = tones
	mesh = soft_ball(1.8)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	finished.connect(queue_free)


## A round picture without an edge that always faces the eye; the particle gives the colour.
static func soft_ball(size: float) -> QuadMesh:
	var fades := Gradient.new()
	fades.set_color(0, Color.WHITE)
	fades.add_point(0.45, Color(1, 1, 1, 0.75))
	fades.set_color(fades.get_point_count() - 1, Color(1, 1, 1, 0))
	var disc := GradientTexture2D.new()
	disc.gradient = fades
	disc.fill = GradientTexture2D.FILL_RADIAL
	disc.fill_from = Vector2(0.5, 0.5)
	disc.fill_to = Vector2(1.0, 0.5)
	var paint := StandardMaterial3D.new()
	paint.albedo_texture = disc
	paint.vertex_color_use_as_albedo = true
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	paint.billboard_keep_scale = true
	paint.proximity_fade_enabled = true
	paint.proximity_fade_distance = 0.7
	paint.roughness = 1.0
	var made := QuadMesh.new()
	made.size = Vector2.ONE * size
	made.material = paint
	return made
