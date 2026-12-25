class_name LeafCloud
extends RefCounted
## Leaves or needles that fly out of a crown and drift down. They have the
## colour that the tree has at this time of the year.

## A leaf is bigger here than in nature, or one would not see it: metres.
const LEAF: float = 0.105
const NEEDLES: float = 0.10
## Share of what is asked for: few that one can follow with the eye.
const FEWER: float = 0.35
const SECONDS: float = 5.0

static var _looks: Dictionary[int, ShaderMaterial] = {}


## Along a line around `middle`: half its length, and radius of the crown.
## wild: 1 = thrown apart, near 0 = they only sink.
static func fly(parent: Node3D, middle: Vector3, along: Vector3, half: float, radius: float, tree: StandingTrees.One, count: int, wild: float) -> void:
	count = ceili(count * FEWER)
	var drops: bool = TreeKinds.is_leafy(tree.kind) or tree.kind == "larch"
	if drops and Season.current == &"winter":
		count = ceili(count * 0.05)
	var cloud := CPUParticles3D.new()
	cloud.top_level = true
	cloud.one_shot = true
	cloud.emitting = false
	cloud.amount = maxi(count, 1)
	cloud.lifetime = SECONDS
	cloud.lifetime_randomness = 0.35
	cloud.explosiveness = 0.90
	cloud.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	cloud.emission_box_extents = Vector3(radius, half, radius)
	var place: Transform3D = Skill.pointing(middle, along, Vector3.FORWARD if absf(along.z) < 0.9 else Vector3.RIGHT)
	# Up and to all sides, whichever way the crown lies.
	cloud.direction = place.basis.inverse() * Vector3.UP
	cloud.spread = lerpf(180.0, 95.0, wild)
	cloud.initial_velocity_min = 1.5 * wild
	cloud.initial_velocity_max = 10.0 * wild
	# First the air stops them, then they sink: a brake stronger than the weight
	# would leave them standing like a cloud.
	cloud.damping_min = 4.0
	cloud.damping_max = 5.0
	cloud.damping_curve = _brake()
	cloud.gravity = Vector3(0.35, -2.6, 0.2)
	cloud.scale_amount_min = 0.6
	cloud.scale_amount_max = 1.35
	cloud.particle_flag_rotate_y = true
	cloud.angle_max = 360.0
	cloud.angular_velocity_min = -110.0
	cloud.angular_velocity_max = 110.0
	cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The colour carries one random number per leaf for the shader.
	var random := Gradient.new()
	random.set_color(0, Color.BLACK)
	random.set_color(1, Color.WHITE)
	cloud.color_initial_ramp = random
	var leaf := QuadMesh.new()
	leaf.size = Vector2(LEAF, LEAF * 1.35) if TreeKinds.is_leafy(tree.kind) else Vector2(NEEDLES * 0.45, NEEDLES * 1.9)
	cloud.mesh = leaf
	cloud.material_override = _look(roundi(tree.custom.a) if drops else 0)
	parent.add_child(cloud)
	cloud.global_transform = place
	cloud.emitting = true
	cloud.finished.connect(cloud.queue_free)


static func _brake() -> Curve:
	var it := Curve.new()
	for point: Vector2 in [Vector2(0.0, 1.0), Vector2(0.13, 1.0), Vector2(0.20, 0.36), Vector2(1.0, 0.36)]:
		it.add_point(point)
	return it


static func _look(kind: int) -> ShaderMaterial:
	if not _looks.has(kind):
		var look := ShaderMaterial.new()
		look.shader = preload("res://shaders/flying_leaf.gdshader")
		look.set_shader_parameter(&"kind", kind)
		_looks[kind] = look
	return _looks[kind]
