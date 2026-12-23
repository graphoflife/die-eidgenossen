class_name Cord
extends MeshInstance3D
## A thin round thing whose shape changes all the time: fishing rod, line,
## bow, bowstring. Points and radii are given in the world.

const SIDES: int = 6

var _tube := ImmediateMesh.new()


func _init(color: Color, metal: bool = false) -> void:
	mesh = _tube
	top_level = true
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	paint.roughness = 0.35 if metal else 0.75
	paint.metallic = 0.9 if metal else 0.0
	material_override = paint
	extra_cull_margin = 4.0


## radii: one for each point, or one for all.
func draw(points: PackedVector3Array, radii: PackedFloat32Array) -> void:
	_tube.clear_surfaces()
	if points.size() < 2:
		return
	global_transform = Transform3D.IDENTITY
	_tube.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var side: Vector3 = Vector3.ZERO
	var rings: Array[PackedVector3Array] = []
	for i: int in points.size():
		var way: Vector3 = (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		if side == Vector3.ZERO:
			side = way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized()
		side = (side - way * side.dot(way)).normalized()
		var up: Vector3 = side.cross(way)
		var ring := PackedVector3Array()
		for k: int in SIDES:
			var a: float = TAU * k / SIDES
			ring.append(side * cos(a) + up * sin(a))
		rings.append(ring)
	for i: int in points.size() - 1:
		var r: float = radii[mini(i, radii.size() - 1)]
		var s: float = radii[mini(i + 1, radii.size() - 1)]
		for k: int in SIDES:
			var l: int = (k + 1) % SIDES
			for corner: Array in [[i, k, r], [i + 1, k, s], [i + 1, l, s], [i, k, r], [i + 1, l, s], [i, l, r]]:
				var out: Vector3 = rings[corner[0]][corner[1]]
				_tube.surface_set_normal(out)
				_tube.surface_add_vertex(points[corner[0]] + out * float(corner[2]))
	_tube.surface_end()


## Points of a rope that hangs through between two ends.
static func hanging(from: Vector3, to: Vector3, sag: float, count: int = 12) -> PackedVector3Array:
	var points := PackedVector3Array()
	for i: int in count + 1:
		var t: float = float(i) / count
		points.append(from.lerp(to, t) + Vector3.DOWN * sag * 4.0 * t * (1.0 - t))
	return points
