extends MeshInstance3D
## The lake and the Reuss as one level surface: fine cells near the player's
## land, coarse ones out to the mountains.

@export var cell: float = 4.0
@export var far_cell: float = 64.0
@export var far_reach: float = 7168.0

var _shape: LucerneShape
var _vertices := PackedVector3Array()
var _uvs := PackedVector2Array()
var _depths := PackedVector2Array()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()
var _known: Dictionary = {}


func _ready() -> void:
	_shape = TerrainShape.shared()
	_add_cells(cell, TerrainShape.HALF, 0.0)
	_known.clear()
	_add_cells(far_cell, far_reach, TerrainShape.HALF)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vertices
	arrays[Mesh.ARRAY_TEX_UV] = _uvs
	arrays[Mesh.ARRAY_TEX_UV2] = _depths
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_INDEX] = _indices
	var normals := PackedVector3Array()
	normals.resize(_vertices.size())
	normals.fill(Vector3.UP)
	arrays[Mesh.ARRAY_NORMAL] = normals
	var surface := ArrayMesh.new()
	surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh = surface
	material_override = WaterMaterial.new()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_paint_wakes()
	var ripples := WaterRipples.new()
	ripples.material = material_override
	add_child(ripples)


## Every pile and mill wheel in the Reuss leaves a trail. The piles stand as in
## covered_bridge.gd, the mills as in river_mill.gd.
func _paint_wakes() -> void:
	var wakes := WaterWakes.new(Rect2(-90.0, -480.0, 180.0, 540.0))
	for bridge: Array in [[LucernePlan.KAPELLBRUECKE, 3.2, 0.45], [LucernePlan.REUSSBRUECKE, 4.6, 0.75], [LucernePlan.SPREUERBRUECKE, 3.2, 1.0]]:
		var line: PackedVector2Array = bridge[0]
		var points := PackedVector2Array()
		for i: int in line.size() - 1:
			var bays: int = roundi(line[i].distance_to(line[i + 1]) / CoveredBridge.BAY)
			for k: int in bays:
				points.append(line[i].lerp(line[i + 1], float(k) / bays))
		points.append(line[line.size() - 1])
		for i: int in range(1, points.size() - 1, 2):
			var right: Vector2 = (points[i + 1] - points[i - 1]).normalized().orthogonal()
			for side: float in [-1.0, 0.0, 1.0]:
				_add_wake(wakes, points[i] + right * side * float(bridge[1]) * 0.56, 0.22, 7.0 * float(bridge[2]), bridge[2])
	for spot: Vector3 in LucernePlan.MILLS:
		var mill := Vector2(spot.x, spot.y)
		for foot: Vector2 in [Vector2(-3.4, -2.9), Vector2(0, -2.9), Vector2(3.4, -2.9), Vector2(-3.4, 2.9), Vector2(0, 2.9), Vector2(3.4, 2.9)]:
			_add_wake(wakes, mill + foot.rotated(-spot.z), 0.25, 7.0, 0.9)
		_add_wake(wakes, mill + Vector2(0, -3.9).rotated(-spot.z), 1.0, 17.0, 1.0)
	wakes.apply_to(material_override)


func _add_wake(wakes: WaterWakes, at: Vector2, radius: float, length: float, strength: float) -> void:
	if _shape.lake_distance(at.x, at.y) < 0.0:
		wakes.add(Vector2(at.y, at.x), radius, length, strength)


func _add_cells(size: float, reach: float, hole: float) -> void:
	var count: int = roundi(reach / size)
	for iz: int in range(-count, count):
		for ix: int in range(-count, count):
			var middle := Vector2(ix + 0.5, iz + 0.5) * size
			if maxf(absf(middle.x), absf(middle.y)) < hole or not _is_wet(middle, size):
				continue
			var corners: Array[int] = []
			for offset: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				corners.append(_vertex(Vector2i(ix, iz) + offset, size))
			for i: int in [0, 1, 2, 0, 2, 3]:
				_indices.append(corners[i])


func _is_wet(middle: Vector2, size: float) -> bool:
	if maxf(absf(middle.x), absf(middle.y)) < TerrainShape.HALF:
		return _shape.lake_distance(middle.x, middle.y) < size * 1.2
	for z: float in [-0.5, 0.0, 0.5]:
		for x: float in [-0.5, 0.0, 0.5]:
			if _shape.compute_height(middle.x + x * size, middle.y + z * size) < LucerneShape.LEVEL:
				return true
	return false


## See water.gd for what UV and colour mean. The river runs to the west.
func _vertex(at: Vector2i, size: float) -> int:
	if _known.has(at):
		return _known[at]
	var p := Vector2(at) * size
	_vertices.append(Vector3(p.x, LucerneShape.LEVEL, p.y))
	_uvs.append(Vector2(p.y, p.x))
	_depths.append(Vector2(LucerneShape.LEVEL - _shape.compute_height(p.x, p.y), 0.0))
	_colors.append(Color(0.0, 0.5, smoothstep(-90.0, 40.0, p.x), lerpf(0.10, 0.42, smoothstep(-200.0, -262.0, p.x))))
	_known[at] = _vertices.size() - 1
	return _known[at]
