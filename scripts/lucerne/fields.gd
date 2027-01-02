extends Node3D
## The fields around Lucerne: low ridges of soil in long narrow strips, and
## the crops that stand on them near the camera. Both change with the season.

@export var cell_size: float = 256.0
@export var reach: float = 1000.0
## Ripe grain in a deeper gold, as in the painted look.
@export var deep_gold: bool = false
## Under closed snow the ridges go down into the ground, so that one cover lies over all.
@export var snow_covers: bool = false
@export_group("Crops near the camera")
@export var tile_size: float = 12.0
@export var tufts_per_tile: int = 1900
@export var crop_reach: float = 42.0

## Points across a strip: share of the half width, height over the ground.
const PROFILE: Array[Vector2] = [Vector2(-1.0, -0.22), Vector2(-0.93, 0.05), Vector2(-0.5, 0.24), Vector2(0.0, 0.30), Vector2(0.5, 0.24), Vector2(0.93, 0.05), Vector2(1.0, -0.22)]

var _shape: TerrainShape = TerrainShape.shared()
var _cells: Array[Array] = []
var _origins: Array[Vector3] = []
var _meshes: Array[ArrayMesh] = []
var _task: int = -1
var _tiles: Array[MultiMeshInstance3D] = []
var _offsets: Array[Vector2i] = []
var _tufts: MultiMesh
var _crop_material := ShaderMaterial.new()
var _center := Vector2i(99999, 99999)


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	_build_strips()
	_make_tiles()
	Ahead.listen(Quality.changed, _apply_quality)
	_apply_quality()
	if not is_inside_tree():
		_finish_strips()


func _build_strips() -> void:
	var cells: Dictionary = {}
	for strip: FieldMap.Strip in _shape.fields.strips:
		@warning_ignore("integer_division")
		var key := Vector2i((strip.line[strip.line.size() / 2] / cell_size).floor())
		if not cells.has(key):
			cells[key] = []
		(cells[key] as Array).append(strip)
	for key: Vector2i in cells:
		_cells.append(cells[key])
		_origins.append(_shape.on_ground((Vector2(key) + Vector2.ONE * 0.5) * cell_size))
	_meshes.resize(_cells.size())
	_task = Ahead.add_group(_draw_cell, _cells.size())


## The workers draw while the rest of the scene is built.
func _finish_strips() -> void:
	WorkerThreadPool.wait_for_group_task_completion(_task)
	_task = -1
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/fields.gdshader")
	material.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	material.set_shader_parameter(&"pattern_tex", Patterns.stack())
	material.set_shader_parameter(&"painted_look", 1.0 if deep_gold or PlantStyle.painted() else 0.0)
	material.set_shader_parameter(&"sinks_in_snow", 1.0 if snow_covers else 0.0)
	for i: int in _cells.size():
		var instance := MeshInstance3D.new()
		instance.mesh = _meshes[i]
		instance.material_override = material
		instance.position = _origins[i]
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		instance.visibility_range_end = reach
		instance.extra_cull_margin = 2.0
		add_child(instance)
	_meshes.clear()
	_cells.clear()


## Runs on worker threads: all strips of one cell as one mesh.
func _draw_cell(index: int) -> void:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var kinds := PackedVector2Array()
	var indices := PackedInt32Array()
	var origin: Vector3 = _origins[index]
	var across: int = PROFILE.size()
	for strip: FieldMap.Strip in _cells[index]:
		var first: int = vertices.size()
		var count: int = strip.line.size()
		for i: int in count:
			var along: Vector2 = (strip.line[mini(i + 1, count - 1)] - strip.line[maxi(i - 1, 0)]).normalized()
			var side: Vector2 = along.orthogonal() * strip.half
			var at_end: bool = i == 0 or i == count - 1
			var up: Vector3 = _shape.normal_at(strip.line[i].x, strip.line[i].y)
			for k: int in across:
				var p: Vector2 = strip.line[i] + side * PROFILE[k].x
				var low: bool = k == 0 or k == across - 1 or at_end
				vertices.append(Vector3(p.x, _shape.height_at(p.x, p.y) + (PROFILE[0].y if low else PROFILE[k].y), p.y) - origin)
				normals.append((up - Vector3(side.x, 0, side.y) / strip.half * (-PROFILE[k].x * 0.22)).normalized())
				colors.append(Color(0.0 if low else 1.0, 0, 0))
				uvs.append(Vector2(i * FieldMap.STEP, PROFILE[k].x * strip.half))
				kinds.append(Vector2(strip.crop, strip.luck))
				if i > 0 and k > 0:
					var v: int = first + i * across + k
					indices.append_array([v, v - 1, v - across, v - 1, v - across - 1, v - across])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = kinds
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_meshes[index] = mesh


func _make_tiles() -> void:
	_crop_material.shader = preload("res://shaders/crops.gdshader")
	_crop_material.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	_crop_material.set_shader_parameter(&"painted_look", 1.0 if deep_gold or PlantStyle.painted() else 0.0)
	_crop_material.set_shader_parameter(&"height_tex", _shape.height_texture)
	_crop_material.set_shader_parameter(&"field_tex", _shape.fields.texture())
	var rng := RandomNumberGenerator.new()
	rng.seed = 33
	_tufts = MultiMesh.new()
	_tufts.transform_format = MultiMesh.TRANSFORM_3D
	_tufts.use_custom_data = true
	_tufts.mesh = _make_tuft(rng)
	_tufts.instance_count = tufts_per_tile
	for i: int in tufts_per_tile:
		_tufts.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(rng.randf() * tile_size, 0.0, rng.randf() * tile_size)))
		_tufts.set_instance_custom_data(i, Color(float(i) / tufts_per_tile, rng.randf(), rng.randf(), 0.0))
	var ring: int = ceili(crop_reach / tile_size)
	for z: int in range(-ring, ring + 1):
		for x: int in range(-ring, ring + 1):
			if Vector2(maxi(absi(x) - 1, 0), maxi(absi(z) - 1, 0)).length() * tile_size > crop_reach:
				continue
			var tile := MultiMeshInstance3D.new()
			tile.multimesh = _tufts
			tile.material_override = _crop_material
			tile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			tile.visible = false
			add_child(tile)
			_tiles.append(tile)
			_offsets.append(Vector2i(x, z))


## Five narrow blades with four corners and a tip.
func _make_tuft(rng: RandomNumberGenerator) -> ArrayMesh:
	const BLADES: int = 5
	const WIDE: float = 0.011
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	for b: int in BLADES:
		var out: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, TAU * b / BLADES + rng.randf_range(-0.4, 0.4))
		var across: Vector3 = out.cross(Vector3.UP) * WIDE
		var root: Vector3 = out * rng.randf_range(0.03, 0.17)
		var top: float = rng.randf_range(0.82, 1.0)
		var rows: Array[float] = [0.0, 0.80 * top, 0.90 * top]
		for i: int in 2:
			for corner: Vector2 in [Vector2(-1, 0), Vector2(-1, 1), Vector2(1, 0), Vector2(1, 0), Vector2(-1, 1), Vector2(1, 1)]:
				var y: float = rows[i + int(corner.y)]
				vertices.append(root + across * corner.x + out * y * 0.05)
				uvs.append(Vector2(corner.x, y))
		for corner: Vector2 in [Vector2(-1, rows[2]), Vector2(0, top), Vector2(1, rows[2])]:
			vertices.append(root + across * corner.x + out * corner.y * 0.05)
			uvs.append(corner)
	var normals := PackedVector3Array()
	normals.resize(vertices.size())
	normals.fill(Vector3.UP)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _apply_quality() -> void:
	_tufts.visible_instance_count = int(tufts_per_tile * minf(float(Quality.values.grass_share), 1.0))
	_center = Vector2i(99999, 99999)


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_group_task_completion(_task)


func _process(_delta: float) -> void:
	if _task >= 0:
		_finish_strips()
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var center := Vector2i(floori(camera.global_position.x / tile_size), floori(camera.global_position.z / tile_size))
	if center == _center:
		return
	_center = center
	for i: int in _tiles.size():
		var corner: Vector2 = Vector2(center + _offsets[i]) * tile_size
		_tiles[i].visible = _has_field(corner)
		if _tiles[i].visible:
			_tiles[i].position = Vector3(corner.x, 0.0, corner.y)
			var high: float = _shape.height_at(corner.x + tile_size * 0.5, corner.y + tile_size * 0.5)
			_tiles[i].custom_aabb = AABB(Vector3(-1.0, high - 6.0, -1.0), Vector3(tile_size + 2.0, 14.0, tile_size + 2.0))


func _has_field(corner: Vector2) -> bool:
	for z: int in 4:
		for x: int in 4:
			if _shape.fields.crop_at(corner.x + x * tile_size / 3.0, corner.y + z * tile_size / 3.0) != FieldsPlan.Crop.NONE:
				return true
	return false
