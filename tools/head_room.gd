class_name HeadRoom
extends RefCounted
## For tests: how far a point is outside head and neck of a figure as they are really drawn, with hair, beard and
## whatever is worn on the head. The surface is kept as an outline: for each height and direction the furthest point.

const SLICE: float = 0.010
const DIRECTIONS: int = 36
const FINE: float = 0.007
const HEAD_BONES: Array[int] = [FigureRig.HEAD, FigureRig.HAT, FigureRig.EYE_L, FigureRig.EYE_R]
const LEFT_BONES: Array[int] = [FigureRig.HAND_L, FigureRig.FINGERS_L, FigureRig.TIPS_L, FigureRig.THUMB_L, FigureRig.ENDS_L, FigureRig.THUMB_END_L]
const HAND_BONES: Array[int] = [FigureRig.HAND_R, FigureRig.FINGERS_R, FigureRig.TIPS_R, FigureRig.THUMB_R, FigureRig.ENDS_R, FigureRig.THUMB_END_R]

## What is measured: vertices of the right hand, the left one and of the right forearm.
var hand: Array = []
var left_hand: Array = []
var forearm: Array = []

var _bones: Skeleton3D
## Bone -> slice number -> radii, one for each direction; and the middle of the outline, z.
var _outlines: Dictionary = {FigureRig.HEAD: {}, FigureRig.NECK: {}}
const MIDDLES: Dictionary = {FigureRig.HEAD: -0.005, FigureRig.NECK: 0.018}


func _init(figure: Figure) -> void:
	_bones = figure.find_children("*", "Skeleton3D", true, false)[0]
	for part: Node in _bones.find_children("*", "MeshInstance3D", true, false):
		var it := part as MeshInstance3D
		if it.visible and it.mesh is ArrayMesh and it.skin != null:
			for i: int in it.mesh.get_surface_count():
				_read(it.mesh.surface_get_arrays(i))


func _read(arrays: Array) -> void:
	if arrays[Mesh.ARRAY_BONES] == null:
		return
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var each: int = bones.size() / points.size()
	var most: PackedInt32Array = []
	for i: int in points.size():
		var best: int = 0
		for k: int in each:
			if weights[i * each + k] > weights[i * each + best]:
				best = k
		var bone: int = bones[i * each + best]
		most.append(bone)
		if bone in HAND_BONES or bone in LEFT_BONES or bone == FigureRig.FOREARM_R:
			var vertex: Array = [points[i]]
			for k: int in each:
				if weights[i * each + k] > 0.0:
					vertex.append([bones[i * each + k], weights[i * each + k]])
			(forearm if bone == FigureRig.FOREARM_R else left_hand if bone in LEFT_BONES else hand).append(vertex)
	var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(points.size()))
	for i: int in range(0, order.size() - 2, 3):
		var home: int = FigureRig.HEAD if most[order[i]] in HEAD_BONES else most[order[i]]
		if _outlines.has(home):
			_draw(_outlines[home], MIDDLES[home], points[order[i]], points[order[i + 1]], points[order[i + 2]])


func _draw(outline: Dictionary, middle: float, a: Vector3, b: Vector3, c: Vector3) -> void:
	var steps: int = clampi(ceili(maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a))) / FINE), 1, 24)
	for i: int in steps + 1:
		for k: int in steps + 1 - i:
			var p: Vector3 = a + (b - a) * (float(i) / steps) + (c - a) * (float(k) / steps)
			var slice: int = floori(p.y / SLICE)
			if not outline.has(slice):
				var empty := PackedFloat32Array()
				empty.resize(DIRECTIONS)
				outline[slice] = empty
			var way: int = _direction(p.x, p.z - middle)
			outline[slice][way] = maxf(outline[slice][way], Vector2(p.x, p.z - middle).length())


static func _direction(x: float, z: float) -> int:
	return posmod(floori((atan2(x, -z) + PI) / TAU * DIRECTIONS), DIRECTIONS)


## Furthest point of the drawn head in that direction, seen from the usual body: x to the side, z backwards.
func radius(bone: int, height: float, x: float, z: float) -> float:
	var outline: Dictionary = _outlines[bone]
	var slice: int = floori(height / SLICE)
	return outline[slice][_direction(x, z)] if outline.has(slice) else 0.0


## Metres outside the surface, negative = inside. at: in the space of the skeleton.
func outside(at: Vector3) -> float:
	var least: float = INF
	for bone: int in _outlines:
		var pose: Transform3D = _bones.get_bone_global_pose(bone)
		var p: Vector3 = pose.affine_inverse() * at + FigureRig.JOINTS[bone]
		var to := Vector2(p.x, p.z - float(MIDDLES[bone]))
		var far: float = radius(bone, p.y, to.x, to.y)
		if far > 0.0:
			least = minf(least, (to.length() - far) * pose.basis.get_scale().x)
	return least


## Least distance of many vertices as they are posed now.
func outside_all(vertices: Array, every: int = 2) -> float:
	var least: float = INF
	var poses: Dictionary = {}
	for i: int in range(0, vertices.size(), every):
		var it: Array = vertices[i]
		var at := Vector3.ZERO
		for k: int in range(1, it.size()):
			var bone: int = it[k][0]
			if not poses.has(bone):
				poses[bone] = _bones.get_bone_global_pose(bone) * _bones.get_bone_global_rest(bone).affine_inverse()
			at += (poses[bone] as Transform3D) * (it[0] as Vector3) * float(it[k][1])
		least = minf(least, outside(at))
	return least


## The same for a line, given in the space of the figure. thick: its radius.
func outside_line(from: Vector3, to: Vector3, thick: float) -> float:
	var into: Transform3D = _bones.transform.affine_inverse()
	var least: float = INF
	for i: int in 41:
		least = minf(least, outside(into * from.lerp(to, i / 40.0)) - thick)
	return least
