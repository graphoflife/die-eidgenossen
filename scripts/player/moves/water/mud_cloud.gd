class_name MudCloud
extends GPUParticles3D
## A soft brown cloud over the bed of a lake that settles again.


static func rise(near: Node3D, at: Vector3) -> void:
	var cloud := MudCloud.new()
	near.get_parent().add_child(cloud)
	cloud.global_position = at + Vector3.UP * 0.05


func _init() -> void:
	amount = 22
	lifetime = 3.4
	one_shot = true
	explosiveness = 0.95
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var puff := QuadMesh.new()
	puff.size = Vector2(0.42, 0.42)
	var paint := StandardMaterial3D.new()
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	paint.billboard_keep_scale = true
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.vertex_color_use_as_albedo = true
	paint.albedo_texture = SkiEffects._round()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# Drawn after the water itself, see under_water.gdshader.
	paint.render_priority = 110
	puff.material = paint
	draw_pass_1 = puff
	var way := ParticleProcessMaterial.new()
	way.direction = Vector3.UP
	way.spread = 80.0
	way.initial_velocity_min = 0.05
	way.initial_velocity_max = 0.35
	way.damping_min = 0.2
	way.damping_max = 0.4
	way.gravity = Vector3(0, -0.01, 0)
	way.scale_min = 0.5
	way.scale_max = 1.5
	var fading := Gradient.new()
	fading.set_color(0, Color(0.16, 0.17, 0.12, 0.0))
	fading.set_color(1, Color(0.12, 0.16, 0.13, 0.0))
	fading.add_point(0.12, Color(0.17, 0.17, 0.11, 0.42))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fading
	way.color_ramp = ramp
	process_material = way


func _ready() -> void:
	emitting = true
	finished.connect(queue_free)
