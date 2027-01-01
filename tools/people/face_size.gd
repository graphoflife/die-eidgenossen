class_name FaceSize
extends RefCounted
## Makes brows, eyes, nose and mouth of a finished head smaller within it. Skull, ears
## and jaw stay, so hair, hats and collar fit as before. The user chose head and
## face from a sheet on 25 December 2026 (man B, woman D).

## Women's faces have this size within their head; men's and children's stay.
const WOMAN: float = 0.92
## Middle of the face, and how far from there eyes, nose and mouth reach; metres on the drawn head.
const MIDDLE := Vector3(0.0, 1.655, -0.095)
const REACH := Vector2(0.055, 0.075)
## An eyeball stays round: all of it moves like this point of it.
const EYE := Vector3(0.031, 1.682, -0.08)


static func wanted(name: String) -> float:
	return WOMAN if name.begins_with("woman") or name.begins_with("old_woman") else 1.0


## Changes a face once; one that has its size already stays as it is.
static func apply(face: FigureFace, name: String) -> void:
	var size: float = wanted(name) / face.face_size
	if is_equal_approx(size, 1.0):
		return
	face.near = _smaller(face.near, size)
	face.far = _smaller(face.far, size)
	for i: int in face.skull.size():
		face.skull[i] = _moved(face.skull[i], _scale_at(face.skull[i], size))
	face.face_size = wanted(name)


static func _smaller(from: ArrayMesh, size: float) -> ArrayMesh:
	var made := ArrayMesh.new()
	for k: int in from.get_blend_shape_count():
		made.add_blend_shape(from.get_blend_shape_name(k))
	made.blend_shape_mode = from.blend_shape_mode
	for s: int in from.get_surface_count():
		var arrays: Array = from.surface_get_arrays(s)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var stuffs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
		var scales := PackedFloat32Array()
		for i: int in points.size():
			var eye: bool = int(stuffs[i].x + 0.05) == BodySketch.Stuff.EYE
			scales.append(_scale_at(EYE if eye else points[i], size))
			points[i] = _moved(points[i], scales[i])
		arrays[Mesh.ARRAY_VERTEX] = points
		# Every expression moves with its point, or a smile would tear.
		var others: Array[Array] = []
		for shape: Array in from.surface_get_blend_shape_arrays(s):
			var there: PackedVector3Array = shape[Mesh.ARRAY_VERTEX]
			for i: int in there.size():
				there[i] = _moved(there[i], scales[i])
			var other: Array = []
			other.resize(Mesh.ARRAY_MAX)
			other[Mesh.ARRAY_VERTEX] = there
			other[Mesh.ARRAY_NORMAL] = shape[Mesh.ARRAY_NORMAL]
			others.append(other)
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, others)
	return made


static func _moved(p: Vector3, scale: float) -> Vector3:
	return MIDDLE + (p - MIDDLE) * scale


## Full size of the change in the face, fading out towards cheeks, forehead and chin.
static func _scale_at(p: Vector3, size: float) -> float:
	var far: float = Vector2((p.x - MIDDLE.x) / REACH.x, (p.y - MIDDLE.y) / REACH.y).length()
	return lerpf(1.0, size, smoothstep(1.6, 0.95, far) * smoothstep(0.0, -0.05, p.z))
