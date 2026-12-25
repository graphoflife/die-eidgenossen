class_name RingGate
extends PisteGate
## A ring in the air to fly through.

const THICK: float = 0.22


func _ready() -> void:
	_light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_light.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var mesh := TorusMesh.new()
	mesh.inner_radius = half
	mesh.outer_radius = half + THICK * 2.0
	mesh.rings = 48
	mesh.ring_segments = 12
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.03, 0.20, 0.62) if blue else Color(0.95, 0.30, 0.03)
	paint.roughness = 0.4
	var ring := MeshInstance3D.new()
	ring.mesh = mesh
	ring.material_override = paint
	ring.rotation.x = PI * 0.5
	add_child(ring)
	_parts.append(ring)


func _process(_delta: float) -> void:
	pass


## The middle of the body has to go through.
func watch(at: Vector3, v: Vector3) -> bool:
	var here: Vector3 = global_transform.affine_inverse() * (at + Vector3.UP)
	if absf(here.z) > 12.0:
		_before = INF
		return false
	var crossed: bool = _before != INF and _before > 0.0 and here.z <= 0.0
	_before = here.z
	if crossed:
		# Where it was in the very moment, not a step later.
		var back: Vector3 = here - global_basis.inverse() * v * (here.z / minf((global_basis.inverse() * v).z, -0.1))
		passed.emit(Vector2(back.x, back.y).length() < half + 0.4)
	return crossed
