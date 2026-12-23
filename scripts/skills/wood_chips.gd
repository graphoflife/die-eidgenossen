class_name WoodChips
extends RefCounted
## Small things that fly: chips, splinters, needles, dust. One short burst that
## removes itself.

enum Shape {CHIP, GRIT, LEAF, DUST}


## Every size and colour is made once.
static var _made: Dictionary[String, Mesh] = {}


static func burst(parent: Node, at: Vector3, way: Vector3, shape: Shape, color: Color, count: int, speed: float, seconds: float = 1.1, spread: float = 35.0, size: float = 1.0) -> void:
	var it := CPUParticles3D.new()
	it.top_level = true
	it.one_shot = true
	it.emitting = false
	it.amount = count
	it.lifetime = seconds
	it.explosiveness = 0.96
	it.direction = way.normalized() if way.length() > 0.01 else Vector3.UP
	it.spread = spread
	it.initial_velocity_min = speed * 0.45
	it.initial_velocity_max = speed
	it.scale_amount_min = 0.5
	it.scale_amount_max = 1.3
	it.color = color if shape == Shape.DUST else Color.WHITE
	it.mesh = _mesh(shape, size, color)
	it.particle_flag_rotate_y = shape != Shape.DUST
	it.angle_max = 360.0
	it.angular_velocity_min = -500.0
	it.angular_velocity_max = 500.0
	match shape:
		Shape.DUST:
			it.gravity = Vector3(0, 0.25, 0)
			it.damping_min = speed * 0.6
			it.damping_max = speed * 0.9
			it.explosiveness = 0.8
			it.color_ramp = _fade()
		Shape.LEAF:
			it.gravity = Vector3(0, -1.6, 0)
			it.damping_min = speed * 0.5
			it.damping_max = speed * 0.8
			it.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
			it.emission_sphere_radius = 1.2
			it.explosiveness = 0.75
		_:
			it.gravity = Vector3(0, -9.8, 0)
	parent.add_child(it)
	it.global_position = at
	it.emitting = true
	it.finished.connect(it.queue_free)


static func _fade() -> Gradient:
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0.55))
	ramp.set_color(1, Color(1, 1, 1, 0.0))
	return ramp


static func _mesh(shape: Shape, size: float, color: Color) -> Mesh:
	var id: String = "%d %.2f %s" % [shape, size, "" if shape == Shape.DUST else color.to_html()]
	if not _made.has(id):
		_made[id] = _make(shape, size, color)
	return _made[id]


static func _make(shape: Shape, size: float, color: Color) -> Mesh:
	if shape == Shape.DUST:
		var paint := StandardMaterial3D.new()
		paint.vertex_color_use_as_albedo = true
		var puff := QuadMesh.new()
		puff.size = Vector2.ONE * 0.7 * size
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var soft := GradientTexture2D.new()
		soft.fill = GradientTexture2D.FILL_RADIAL
		soft.fill_from = Vector2(0.5, 0.5)
		soft.fill_to = Vector2(1.0, 0.5)
		soft.gradient = Gradient.new()
		soft.gradient.set_color(0, Color.WHITE)
		soft.gradient.set_color(1, Color(1, 1, 1, 0))
		paint.albedo_texture = soft
		puff.material = paint
		return puff
	if shape == Shape.LEAF:
		var leaf := QuadMesh.new()
		leaf.size = Vector2(0.018, 0.05) * size
		leaf.material = PlainPaint.paint(color)
		return leaf
	var box := BoxMesh.new()
	box.size = (Vector3(0.050, 0.012, 0.034) if shape == Shape.CHIP else Vector3(0.020, 0.016, 0.022)) * size
	box.material = PlainPaint.paint(color)
	return box
