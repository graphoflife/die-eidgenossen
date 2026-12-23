class_name TreeBoughs
extends RefCounted
## The boughs of one tree, taken apart, so that they can be cut off one by one.
## In the space of the mesh of the kind.

class Bough:
	## Height at which it leaves the trunk, and its end.
	var root: float
	var tip: Vector3
	var triangles := PackedInt32Array()
	var on_tree: bool = true


var list: Array[Bough] = []
var _arrays: Array


## Every bough of a mesh has a rhythm of its own (CUSTOM0.x): that tells them apart.
func _init(arrays: Array, first_index: int) -> void:
	_arrays = arrays
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var moves: PackedByteArray = arrays[Mesh.ARRAY_CUSTOM0]
	var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var rhythm: int = -1
	var bough: Bough = null
	var nearest: float = INF
	var farthest: float = 0.0
	for i: int in range(first_index, order.size(), 3):
		if moves[order[i] * 4] != rhythm or bough == null:
			rhythm = moves[order[i] * 4]
			bough = Bough.new()
			nearest = INF
			farthest = 0.0
			list.append(bough)
		for k: int in 3:
			var p: Vector3 = points[order[i + k]]
			var away: float = p.x * p.x + p.z * p.z
			if away < nearest:
				nearest = away
				bough.root = p.y
			if away > farthest:
				farthest = away
				bough.tip = p
			bough.triangles.append(order[i + k])


## Boughs that leave the trunk between two heights and are still on it.
func between(from: float, to: float) -> Array[Bough]:
	return list.filter(func(it: Bough) -> bool: return it.on_tree and it.root >= from and it.root < to)


func on_tree() -> Array[Bough]:
	return list.filter(func(it: Bough) -> bool: return it.on_tree)


## move: takes a point of the mesh and gives its new place, for boughs that the
## ground presses flat; empty = all stay.
func draw(which: Array[Bough], move := Callable()) -> ArrayMesh:
	var new_number: Dictionary[int, int] = {}
	var taken := PackedInt32Array()
	var order := PackedInt32Array()
	for bough: Bough in which:
		for old: int in bough.triangles:
			if not new_number.has(old):
				new_number[old] = taken.size()
				taken.append(old)
			order.append(new_number[old])
	if order.is_empty():
		return null
	var result: Array = []
	result.resize(Mesh.ARRAY_MAX)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var kinds := PackedVector2Array()
	var moves := PackedByteArray()
	var bends: bool = move.is_valid()
	var old_points: PackedVector3Array = _arrays[Mesh.ARRAY_VERTEX]
	var old_normals: PackedVector3Array = _arrays[Mesh.ARRAY_NORMAL]
	var old_colors: PackedColorArray = _arrays[Mesh.ARRAY_COLOR]
	var old_uvs: PackedVector2Array = _arrays[Mesh.ARRAY_TEX_UV]
	var old_kinds: PackedVector2Array = _arrays[Mesh.ARRAY_TEX_UV2]
	var old_moves: PackedByteArray = _arrays[Mesh.ARRAY_CUSTOM0]
	for old: int in taken:
		points.append(move.call(old_points[old]) if bends else old_points[old])
		normals.append(old_normals[old])
		colors.append(old_colors[old])
		uvs.append(old_uvs[old])
		kinds.append(old_kinds[old])
		moves.append_array(old_moves.slice(old * 4, old * 4 + 4))
	result[Mesh.ARRAY_VERTEX] = points
	result[Mesh.ARRAY_NORMAL] = normals
	result[Mesh.ARRAY_COLOR] = colors
	result[Mesh.ARRAY_TEX_UV] = uvs
	result[Mesh.ARRAY_TEX_UV2] = kinds
	result[Mesh.ARRAY_CUSTOM0] = moves
	result[Mesh.ARRAY_INDEX] = order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, result, [], {}, Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return mesh
