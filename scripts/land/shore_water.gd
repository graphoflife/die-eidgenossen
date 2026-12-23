class_name ShoreWater
extends MeshInstance3D
## Real water on the big map: the lakes around a place out to the far shores,
## and the rivers that run through it. Lakes further away, seen from places
## without a shore, are painted by far_land.gdshader.

const REACH: float = 14000.0          ## the last cells end here
const STRIP_LENGTH: float = 256.0
## Size of the cells and how far out they go; the first ones cover the place itself, whatever its size.
@export var cells: Array[float] = [4.0, 32.0, 128.0]
@export var reaches: Array[float] = [512.0, 3072.0, 13952.0]
@export var overlap: float = 8.0      ## metres of land that are covered too, so no shore is bare
@export var river_step: float = 4.0   ## metres between two rows of a river

var _shape: TrueShape
var _vertices := PackedVector3Array()
var _uvs := PackedVector2Array()
var _depths := PackedVector2Array()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()
var _rows: Array[Array] = []
var _known: Dictionary[Vector3, int] = {}


func _ready() -> void:
	_shape = TerrainShape.shared()
	reaches[0] = TerrainShape.HALF
	if _shape.shores.has_lake:
		for i: int in cells.size():
			_known.clear()
			_add_lakes(cells[i], reaches[i], reaches[i - 1] if i > 0 else 0.0)
	for river: Rivers in _shape.shores.rivers:
		_add_river(river)
	for pond: Vector4 in _shape.ponds:
		_add_pond(pond)
	if _vertices.is_empty():
		return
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
	(material_override as ShaderMaterial).set_shader_parameter(&"earth_drop", TrueShape.DROP)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ripples := WaterRipples.new()
	ripples.material = material_override
	add_child(ripples)


func _add_lakes(size: float, reach: float, hole: float) -> void:
	var count: int = roundi(reach / size) * 2
	_rows.resize(count)
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(_find_strips.bind(size, reach, hole), count))
	for row: int in count:
		var z: float = row * size - reach
		for strip: Vector3 in _rows[row]:
			var corners: Array[int] = [_vertex(Vector2(strip.x, z), strip.z), _vertex(Vector2(strip.y, z), strip.z),
					_vertex(Vector2(strip.y, z + size), strip.z), _vertex(Vector2(strip.x, z + size), strip.z)]
			for i: int in [0, 1, 2, 0, 2, 3]:
				_indices.append(corners[i])
	_rows.clear()


## Wet cells of one row: x from, x to, height of the surface. A strip never
## gets so long that the bend of the earth would show.
func _find_strips(row: int, size: float, reach: float, hole: float) -> void:
	var strips: Array[Vector3] = []
	var open := Vector3(0, 0, -1000)
	var z: float = (row + 0.5) * size - reach
	for column: int in roundi(reach / size) * 2:
		var x: float = (column + 0.5) * size - reach
		var level: float = -1000.0
		if maxf(absf(x), absf(z)) >= hole:
			level = _level_near(Vector2(x, z), size) if hole > 0.0 else _level_at(Vector2(x, z), size)
		if level != open.z or open.y - open.x >= STRIP_LENGTH:
			if open.z > -400.0:
				strips.append(open)
			open = Vector3(x - size * 0.5, 0.0, level)
		open.y = x + size * 0.5
	if open.z > -400.0:
		strips.append(open)
	_rows[row] = strips


## Inside the place: height of the lake here, or -1000.
func _level_at(at: Vector2, size: float) -> float:
	return _shape.shores.lake_level(at.x, at.y) if _shape.shores.lake_distance(at.x, at.y) < overlap + size * 0.5 else -1000.0


## Further out: is any point of the cell water?
func _level_near(middle: Vector2, size: float) -> float:
	for off: Vector2 in [Vector2.ZERO, Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(-0.5, 0.5), Vector2(0.5, 0.5)]:
		var at: Vector2 = _shape.to_swiss(middle.x + off.x * size, middle.y + off.y * size)
		if _shape.land.is_lake(at.x, at.y):
			return _shape.land.height_at(at.x, at.y) - TrueShape.SEA_LEVEL_OF_ZERO
	return -1000.0


## See water.gd for what UV and colour mean.
func _vertex(at: Vector2, level: float) -> int:
	var id := Vector3(at.x, level, at.y)
	if not _known.has(id):
		_known[id] = _vertices.size()
		_vertices.append(id)
		_uvs.append(Vector2(at.y, at.x))
		_depths.append(Vector2(5.0, 0.0))
		_colors.append(_shape.shores.flow_at(at))
	return _known[id]


## A disc that reaches a little under the shore on all sides.
func _add_pond(pond: Vector4) -> void:
	const PARTS: int = 20
	_known.clear()
	var middle: int = _vertex(Vector2(pond.x, pond.z), pond.y)
	for i: int in PARTS:
		var rim: Array[int] = []
		for k: int in 2:
			rim.append(_vertex(Vector2(pond.x, pond.z) + Vector2.from_angle((i + k) % PARTS * TAU / PARTS) * (pond.w * 1.3 + 2.0), pond.y))
		_indices.append_array([middle, rim[0], rim[1]])


## A ribbon along the river, wide enough to reach under both banks.
func _add_river(river: Rivers) -> void:
	var along: float = 0.0
	var before: int = -1
	for i: int in river.points.size() - 1:
		var from: Vector2 = _shape.from_swiss(river.points[i])
		var to: Vector2 = _shape.from_swiss(river.points[i + 1])
		var length: float = from.distance_to(to)
		if length < 0.01:
			continue
		# Round the bends: the direction turns evenly from one piece to the next.
		var here: Vector2 = (to - from) / length
		var last: Vector2 = here if i == 0 else (from - _shape.from_swiss(river.points[i - 1])).normalized()
		var next: Vector2 = here if i + 2 >= river.points.size() else (_shape.from_swiss(river.points[i + 2]) - to).normalized()
		var fall: float = (river.levels[i] - river.levels[i + 1]) / length
		var steps: int = ceili(length / river_step)
		for k: int in steps:
			var t: float = float(k) / steps
			var at: Vector2 = from.lerp(to, t)
			var flows: Vector2 = (last + here).lerp(here + next, t).normalized()
			if maxf(absf(at.x), absf(at.y)) > TerrainShape.HALF or _shape.shores.lake_distance(at.x, at.y) < -4.0:
				before = -1
				continue
			var level: float = lerpf(river.levels[i], river.levels[i + 1], t) - TrueShape.SEA_LEVEL_OF_ZERO + 0.015
			var width: float = lerpf(river.widths[i], river.widths[i + 1], t)
			var deep: float = lerpf(river.depths[i], river.depths[i + 1], t)
			var half: float = width * 0.5 + minf(5.0, 1.5 + width * 0.25)
			var first: int = _vertices.size()
			for side: int in 5:
				var across: float = (side - 2) * 0.5 * half
				var spot: Vector2 = at + Vector2(-flows.y, flows.x) * across
				_vertices.append(Vector3(spot.x, level, spot.y))
				# Upstream counts up, as in water.gd.
				_uvs.append(Vector2(-across, -along - t * length))
				_depths.append(Vector2(deep * (1.0 - absf(side - 2) * 0.5), 0.0))
				_colors.append(Color(flows.x * 0.5 + 0.5, flows.y * 0.5 + 0.5, 0.0, clampf(smoothstep(0.004, 0.035, fall), 0.0, 1.0)))
			if before >= 0:
				for side: int in 4:
					var a: int = before + side
					var b: int = first + side
					_indices.append_array([a, a + 1, b + 1, a, b + 1, b])
			before = first
		along += length
