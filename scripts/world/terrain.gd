extends Node3D
## Builds the visible ground and its collision. The ground is a flat net that
## the shader lifts to the stored heights, so it always lies exactly where grass
## and feet expect it. The mountains around it are made by backdrop.gd.

@export var chunk_size: int = 64          ## metres, see DrawnGround
## Metres between the points of the net, near to far. Each must be twice the one before.
@export var spacings: Array[int] = [1, 2, 4]
## Each net is used up to this distance; the last one goes on. Grass and
## flowers reach 70 m, so the finest net must reach a chunk further.
@export var reaches: Array[float] = [125.0, 300.0]
@export var skirt_depth: float = 8.0
## The ground under the feet is one body with squares of this side, metres: the physics can prepare
## one after the other without stopping the picture, see LateParts. Never a body for each square:
## loose things hop at the seam between two bodies, or fall through it.
@export var solid_size: int = 256
## A piece of land that rises less than this throws no shadow worth drawing, metres.
@export var flat_until: float = 6.0
## Shadows of the land are drawn up to this distance, a little more than the sun's shadows reach.
@export var shadow_reach: float = 260.0

## The walls that nobody sees stand so far inside the end, metres: less than WorldStream.into_inside, or whoever comes
## in would be pushed on.
const WALLS_IN: float = 2.0

var _shape: TerrainShape
var _material: ShaderMaterial
## The same with less in the shader, for most pieces; by GroundLook.Kind.
var _materials: Dictionary[GroundLook.Kind, ShaderMaterial] = {}


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	_shape = TerrainShape.shared()
	for kind: GroundLook.Kind in GroundLook.Kind.values():
		_materials[kind] = _make_material(GroundLook.shader(kind))
	_material = _materials[GroundLook.Kind.FULL]
	_build_chunks()
	if _shape.is_true_size():
		var far := FarLand.new()
		for material: ShaderMaterial in _materials.values():
			material.set_shader_parameter(&"melt", TrueShape.MELT)
			material.set_shader_parameter(&"melt_winds", TrueShape.RAGGED)
			material.set_shader_parameter(&"maps_inside", 1.0 if _shape is OpenShape else 0.0)
			far.paint_also(material)
		add_child(far)
	elif not _shape.stands_alone():
		add_child(Backdrop.new())
	_build_collision()
	if _shape.ways_are_built:
		add_child(WayWorks.new())


## For pieces of ground that lie over a hole, see ValleyCaves.
func ground_material() -> ShaderMaterial:
	return _material


func _make_material(shader: Shader) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	material.set_shader_parameter(&"grain_tex", NoiseTextures.grain())
	material.set_shader_parameter(&"pattern_tex", Patterns.stack())
	material.set_shader_parameter(&"height_tex", _shape.height_texture)
	material.set_shader_parameter(&"height_smooth_tex", _shape.height_texture)
	material.set_shader_parameter(&"forest_tex", _shape.forest_texture)
	material.set_shader_parameter(&"water_tex", _shape.water_texture)
	material.set_shader_parameter(&"trodden_tex", _shape.trodden_texture)
	material.set_shader_parameter(&"tended_tex", _shape.tended_texture)
	material.set_shader_parameter(&"tended", 0.0 if _shape.tended_texture == null else 1.0)
	material.set_shader_parameter(&"bank_tex", _shape.bank_texture)
	material.set_shader_parameter(&"skirt_depth", skirt_depth)
	material.set_shader_parameter(&"turf_holds", _shape.turf_holds)
	var rock: Dictionary = _shape.rock_look()
	for part: String in rock:
		material.set_shader_parameter(part, rock[part])
	material.set_shader_parameter(&"painted_look", 1.0 if PlantStyle.painted() else 0.0)
	material.set_shader_parameter(&"ways_built", 1.0 if _shape.ways_are_built else 0.0)
	return material


func _build_chunks() -> void:
	var nets: Array[ArrayMesh] = []
	for level: int in spacings.size():
		nets.append(_make_net(spacings[level], reaches[level] if level < reaches.size() else 0.0))
	var size: float = chunk_size
	var chunks_per_side: int = roundi(TerrainShape.SIZE / size)
	var look := GroundLook.new(_shape, chunk_size)
	for row: int in chunks_per_side:
		for column: int in chunks_per_side:
			var span: Vector2 = _lowest_and_highest(column, row)
			# The middle of the box, because the engine measures the distance from there.
			var middle := Vector3((column + 0.5) * size - TerrainShape.HALF, (span.x - skirt_depth + span.y) * 0.5, (row + 0.5) * size - TerrainShape.HALF)
			var painted: ShaderMaterial = _materials[look.kind_of(column, row)]
			var tall: float = span.y - span.x + skirt_depth + 1.0
			for level: int in nets.size():
				var chunk := MeshInstance3D.new()
				chunk.mesh = nets[level]
				chunk.material_override = painted
				chunk.position = middle
				chunk.custom_aabb = AABB(Vector3(-size, -tall, -size) * 0.5, Vector3(size, tall, size))
				chunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				chunk.visibility_range_begin = 0.0 if level == 0 else reaches[level - 1]
				chunk.visibility_range_end = reaches[level] if level < reaches.size() else 0.0
				add_child(chunk)
			if span.y - span.x >= flat_until:
				# Hills throw soft long shadows: the coarsest net is enough for them.
				var shade := MeshInstance3D.new()
				shade.mesh = nets[-1]
				shade.material_override = painted
				shade.position = middle
				shade.custom_aabb = AABB(Vector3(-size, -tall, -size) * 0.5, Vector3(size, tall, size))
				shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
				shade.visibility_range_end = shadow_reach
				add_child(shade)


func _lowest_and_highest(column: int, row: int) -> Vector2:
	var width: int = chunk_size
	var span := Vector2(INF, -INF)
	for z: int in range(0, width + 1, 2):
		var start: int = (row * width + z) * TerrainShape.RES + column * width
		for x: int in range(0, width + 1, 2):
			var height: float = _shape.heights[start + x]
			span = Vector2(minf(span.x, height), maxf(span.y, height))
	# Points between the ones looked at.
	return span + Vector2(-1.5, 1.5)


## A flat square net. UV = [metres between its points, distance where the next
## net takes over, 0 = never]. y is -1 on the skirt that hides cracks between chunks.
func _make_net(spacing: int, reach: float) -> ArrayMesh:
	var width: int = chunk_size
	@warning_ignore("integer_division")
	var cells: int = width / spacing
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	for iz: int in range(-1, cells + 2):
		for ix: int in range(-1, cells + 2):
			var skirt: bool = iz < 0 or ix < 0 or iz > cells or ix > cells
			vertices.append(Vector3(clampi(ix, 0, cells) * spacing - width * 0.5, -1.0 if skirt else 0.0, clampi(iz, 0, cells) * spacing - width * 0.5))
			uvs.append(Vector2(spacing, reach))
	var normals := PackedVector3Array()
	normals.resize(vertices.size())
	normals.fill(Vector3.UP)
	var row: int = cells + 3
	var indices := PackedInt32Array()
	for iz: int in row - 1:
		for ix: int in row - 1:
			var a: int = iz * row + ix
			indices.append_array([a, a + 1, a + row, a + 1, a + row + 1, a + row])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _build_collision() -> void:
	var cells: int = TerrainShape.RES - 1
	var ground := StaticBody3D.new()
	ground.name = "Ground"
	for z: int in range(0, cells, solid_size):
		for x: int in range(0, cells, solid_size):
			ground.add_child(_solid_square(Rect2i(x, z, mini(solid_size, cells - x), mini(solid_size, cells - z))))
	add_child(ground)
	var body := StaticBody3D.new()
	for side: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK] if not _shape.stands_alone() else []:
		var wall := CollisionShape3D.new()
		var plane := WorldBoundaryShape3D.new()
		plane.plane = Plane(-side, -(TerrainShape.HALF - WALLS_IN))
		wall.shape = plane
		# The engine gives such a wall only 1000 metres up and down.
		@warning_ignore("integer_division")
		wall.position.y = _shape.heights[_shape.heights.size() / 2]
		body.add_child(wall)
	if body.get_child_count() > 0:
		body.name = "Walls"
		add_child(body)
	else:
		body.free()


## One square of the ground; neighbours share the points of their border.
func _solid_square(part: Rect2i) -> CollisionShape3D:
	# The height map has a fixed spacing of 1, the same as the stored heights.
	var points := PackedFloat32Array()
	for z: int in range(part.position.y, part.end.y + 1):
		var start: int = z * TerrainShape.RES + part.position.x
		points.append_array(_shape.heights.slice(start, start + part.size.x + 1))
	var height_map := HeightMapShape3D.new()
	height_map.map_width = part.size.x + 1
	height_map.map_depth = part.size.y + 1
	height_map.map_data = points
	var collision := CollisionShape3D.new()
	collision.shape = height_map
	var middle: Vector2 = Vector2(part.position) + Vector2(part.size) * 0.5
	collision.position = Vector3(middle.x - TerrainShape.HALF, 0.0, middle.y - TerrainShape.HALF)
	return collision
