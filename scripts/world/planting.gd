class_name Planting
extends RefCounted
## Turns a list of plants into one MultiMesh around a point in their middle.


## places: Transform3D in world space. customs: see shaders/foliage.gdshader.
static func make(mesh: Mesh, places: Array[Transform3D], customs: Array[Color], origin: Vector3, material: Material) -> MultiMeshInstance3D:
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = fill(mesh, numbers(places, customs, origin))
	instance.material_override = material
	instance.position = origin
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance


## The numbers of all plants in the order a MultiMesh stores them: 16 each.
static func numbers(places: Array[Transform3D], customs: Array[Color], origin: Vector3) -> PackedFloat32Array:
	var result := PackedFloat32Array()
	result.resize(places.size() * 16)
	var k: int = 0
	for i: int in places.size():
		var b: Basis = places[i].basis
		var at: Vector3 = places[i].origin - origin
		var c: Color = customs[i]
		result[k] = b.x.x; result[k + 1] = b.y.x; result[k + 2] = b.z.x; result[k + 3] = at.x
		result[k + 4] = b.x.y; result[k + 5] = b.y.y; result[k + 6] = b.z.y; result[k + 7] = at.y
		result[k + 8] = b.x.z; result[k + 9] = b.y.z; result[k + 10] = b.z.z; result[k + 11] = at.z
		result[k + 12] = c.r; result[k + 13] = c.g; result[k + 14] = c.b; result[k + 15] = c.a
		k += 16
	return result


static func fill(mesh: Mesh, plants: PackedFloat32Array) -> MultiMesh:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = mesh
	@warning_ignore("integer_division")
	multimesh.instance_count = plants.size() / 16
	multimesh.buffer = plants
	return multimesh
