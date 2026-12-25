class_name RockShapes
extends RefCounted
## Meshes of natural rocks, about two metres wide around their middle: rounded
## river stones, blocks that broke off a cliff, flat slabs and splinters.

enum Kind { ROUND, BLOCK, SLAB, SPLINTER }

const PER_KIND: int = 3

static var _seen: Dictionary = {}
static var _hulls: Dictionary = {}
## Parts of a place may be built on several cores at once.
static var _lock := Mutex.new()


## detail: 0 = pebble, 1 = stone, 2 = boulder.
static func mesh(kind: Kind, number: int, detail: int) -> ArrayMesh:
	_lock.lock()
	var key := Vector3i(kind, number, detail)
	if not _seen.has(key):
		_seen[key] = _make(kind, number, detail)
	var found: ArrayMesh = _seen[key]
	_lock.unlock()
	return found


## Half the height of a shape, for sinking it into the ground.
static func half_height(kind: Kind) -> float:
	return [0.62, 0.72, 0.27, 0.34][kind]


## Few points around the shape, for a body one can stand on.
static func hull(kind: Kind, number: int) -> PackedVector3Array:
	var key := Vector2i(kind, number)
	_lock.lock()
	var known: Variant = _hulls.get(key)
	_lock.unlock()
	if known != null:
		return known
	var points := PackedVector3Array()
	for p: Vector3 in (mesh(kind, number, 0).surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
		if not points.has(p):
			points.append(p)
	_lock.lock()
	_hulls[key] = points
	_lock.unlock()
	return points


static func _make(kind: Kind, number: int, detail: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 100 + kind * 10 + number
	var cuts: Array[Plane] = []
	if kind != Kind.ROUND:
		# Rock breaks along three directions, never quite square to each other.
		for axis: int in 3:
			for side: float in [-1.0, 1.0]:
				var out := Vector3.ZERO
				out[axis] = side
				out = (out + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * 0.17).normalized()
				cuts.append(Plane(out, rng.randf_range(0.56, 0.72)))
		for i: int in 5:
			cuts.append(Plane(Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized(), rng.randf_range(0.70, 0.88)))
	var noise := FastNoiseLite.new()
	noise.seed = rng.randi()
	noise.frequency = 0.55 if kind == Kind.ROUND else 0.9
	noise.fractal_octaves = 3
	var rough: float = 0.30 if kind == Kind.ROUND else 0.13
	var size: Vector3 = [Vector3(1.05, 0.66, 0.86), Vector3(1.25, 1.0, 1.05), Vector3(1.40, 0.36, 1.10), Vector3(1.45, 0.48, 0.62)][kind]
	size *= Vector3(rng.randf_range(0.9, 1.1), rng.randf_range(0.88, 1.12), rng.randf_range(0.88, 1.1))
	var columns: int = [7, 11, 20][detail]
	var rows: int = [4, 7, 12][detail]
	var points := PackedVector3Array()
	for row: int in rows + 1:
		var up: float = PI * row / rows
		for column: int in columns:
			# Every second row is shifted, so no seams show.
			var around: float = TAU * (column + 0.5 * (row % 2)) / columns
			var p := Vector3(sin(up) * cos(around), cos(up), sin(up) * sin(around))
			p *= 1.0 + noise.get_noise_3dv(p) * rough
			for cut: Plane in cuts:
				p -= cut.normal * maxf(cut.distance_to(p), 0.0)
			points.append((p + p * noise.get_noise_3dv(p * 3.0) * rough * 0.35) * size)
	var faces := PackedInt32Array()
	for row: int in rows:
		for column: int in columns:
			var next: int = (column + 1) % columns
			var a: int = row * columns + column
			var b: int = row * columns + next
			var c: int = a + columns
			var d: int = b + columns
			if row % 2 == 0:
				faces.append_array([a, b, c, b, d, c])
			else:
				faces.append_array([a, b, d, a, d, c])
	return _finish(points, faces, 0.85 if kind == Kind.ROUND else 0.38)


## soft = how round the edges between the faces look.
static func _finish(points: PackedVector3Array, faces: PackedInt32Array, soft: float) -> ArrayMesh:
	var smooth := PackedVector3Array()
	smooth.resize(points.size())
	for i: int in range(0, faces.size(), 3):
		var n: Vector3 = (points[faces[i + 2]] - points[faces[i]]).cross(points[faces[i + 1]] - points[faces[i]])
		for k: int in 3:
			smooth[faces[i + k]] += n
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	for i: int in range(0, faces.size(), 3):
		var a: Vector3 = points[faces[i]]
		var b: Vector3 = points[faces[i + 1]]
		var c: Vector3 = points[faces[i + 2]]
		var n: Vector3 = (c - a).cross(b - a)
		if n.length() < 0.00001:
			continue
		n = n.normalized()
		# The poles are single points; there and elsewhere faces look outwards.
		var turned: bool = n.dot(a + b + c) < 0.0
		for k: int in ([0, 2, 1] if turned else [0, 1, 2]):
			vertices.append(points[faces[i + k]])
			var round_one: Vector3 = smooth[faces[i + k]].normalized()
			if round_one.dot(points[faces[i + k]]) < 0.0:
				round_one = -round_one
			normals.append((-n if turned else n).lerp(round_one, soft).normalized())
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return result
