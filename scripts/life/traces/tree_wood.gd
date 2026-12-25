class_name TreeWood
extends RefCounted
## What the trees of the forest offer to animals: forks for a nest, bare trunk
## for a woodpecker, bark for a squirrel. Read once per kind of tree from its
## mesh, while the place is built: later it would stop the picture.

## Faces that begin higher than this are out of reach of a squirrel's feelers, metres.
const LOW: float = 6.0

## One kind of tree. forks: places in its own measures. holes: on the bark,
## +y = out of the trunk, -z = up. low: its lower part with all boughs, or null.
class Kind:
	var conifer: bool = false
	var height: float = 0.0
	var forks: Array[Vector3] = []
	var holes: Array[Transform3D] = []
	var low: TriangleMesh


static var _kinds: Dictionary[String, Kind] = {}
static var _task: int = -1


static func forget() -> void:
	_wait()
	_kinds.clear()


## Call it while the place is built. The meshes are read here, the rest is
## found on the other processor cores.
static func prepare() -> void:
	_wait()
	var ids: Array[String] = StandingTrees.all_kinds()
	var parts: Array[Array] = []
	var fresh: Array[Kind] = []
	for id: String in ids:
		var kind := Kind.new()
		kind.height = TreeKinds.near(id).get_aabb().end.y
		_kinds[id] = kind
		fresh.append(kind)
		parts.append(TreeKinds.near_arrays(id))
	if not ids.is_empty():
		_task = WorkerThreadPool.add_group_task(func(i: int) -> void: _read(fresh[i], parts[i]), ids.size())


static func _wait() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_group_task_completion(_task)
		_task = -1


static func of(id: String) -> Kind:
	_wait()
	return _kinds.get(id)


## All fine trees with their trunk in a square: [Transform3D, Kind] each.
static func in_area(area: Rect2) -> Array[Array]:
	var found: Array[Array] = []
	for tree: Array in StandingTrees.in_area(area):
		var kind: Kind = of(tree[0])
		var place: Transform3D = tree[1]
		if kind != null and kind.height * place.basis.y.length() > 4.5:
			found.append([place, kind])
	return found


static func _read(kind: Kind, parts: Array) -> void:
	if parts.is_empty() or parts[Mesh.ARRAY_COLOR] == null:
		return
	var at: PackedVector3Array = parts[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = parts[Mesh.ARRAY_COLOR]
	var marks: PackedVector2Array = parts[Mesh.ARRAY_TEX_UV2] if parts[Mesh.ARRAY_TEX_UV2] != null else PackedVector2Array()
	var index: PackedInt32Array = parts[Mesh.ARRAY_INDEX] if parts[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(at.size()))
	var faces := PackedVector3Array()
	var low := PackedVector3Array()
	for i: int in range(0, index.size(), 3):
		var first: int = index[i]
		var mark: float = marks[first].x if not marks.is_empty() else 0.0
		kind.conifer = kind.conifer or absf(mark - 1.0) < 0.2
		if minf(at[first].y, minf(at[index[i + 1]].y, at[index[i + 2]].y)) < LOW:
			for k: int in 3:
				low.append(at[index[i + k]])
		# Leaves and boughs sway, wood does not.
		if colors[first].a < 0.02 and absf(mark - 1.0) > 0.2 and absf(mark - 2.0) > 0.2:
			for k: int in 3:
				faces.append(at[index[i + k]])
	var part := TriangleMesh.new()
	if not low.is_empty() and part.create_from_faces(low):
		kind.low = part
	if faces.is_empty():
		return
	var wood := TriangleMesh.new()
	if wood.create_from_faces(faces):
		if not kind.conifer:
			_find_forks(kind, wood)
		_find_holes(kind, wood)


## Where limbs leave the trunk, high up: wood below on two sides.
static func _find_forks(kind: Kind, wood: TriangleMesh) -> void:
	for i: int in 90:
		var angle: float = i * 2.4
		var middle := Vector3(sin(angle), 0, cos(angle)) * (0.12 + 0.30 * i / 90.0) + Vector3.UP * kind.height * (0.48 + 0.24 * fmod(i * 0.618, 1.0))
		var props: int = 0
		var lowest: float = INF
		var highest: float = -INF
		for k: int in 6:
			var out := Vector3(sin(TAU * k / 6.0), 0, cos(TAU * k / 6.0)) * 0.13
			var hit: Dictionary = wood.intersect_ray(middle + out + Vector3.UP * 0.20, Vector3.DOWN)
			if not hit.is_empty() and middle.y + 0.20 - hit.position.y < 0.42:
				props += 1
				lowest = minf(lowest, hit.position.y)
				highest = maxf(highest, hit.position.y)
		if props >= 3 and highest - lowest < 0.34:
			kind.forks.append(Vector3(middle.x, highest + 0.02, middle.z))
			if kind.forks.size() >= 4:
				return


static func _find_holes(kind: Kind, wood: TriangleMesh) -> void:
	for i: int in 40:
		var angle: float = i * 2.4
		var out := Vector3(sin(angle), 0, cos(angle))
		var up: float = 2.7 + 2.0 * fmod(i * 0.618, 1.0)
		var hit: Dictionary = wood.intersect_ray(out * 1.4 + Vector3.UP * up, -out)
		if hit.is_empty() or (hit.position as Vector3).dot(out) > 0.42 or (hit.position as Vector3).dot(out) < 0.09:
			continue
		var normal: Vector3 = hit.normal if (hit.normal as Vector3).dot(out) > 0.0 else -hit.normal
		if normal.dot(out) < 0.90:
			continue
		# Bark all around, no limb just there.
		var smooth_bark: bool = true
		for way: Vector3 in [Vector3.UP * 0.10, Vector3.DOWN * 0.10]:
			var beside: Dictionary = wood.intersect_ray(hit.position + way + normal * 0.5, -normal)
			smooth_bark = smooth_bark and not beside.is_empty() and absf((beside.position - hit.position).dot(normal)) < 0.025
		if smooth_bark:
			var side: Vector3 = normal.cross(Vector3.UP).normalized()
			kind.holes.append(Transform3D(Basis(side, normal, side.cross(normal)), hit.position))
			if kind.holes.size() >= 6:
				return
