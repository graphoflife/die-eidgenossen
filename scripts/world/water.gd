extends MeshInstance3D
## River and lake as one surface, so there is no seam where they meet.
## The mesh covers every place where the ground lies below the water level.

@export var cell: float = 2.0
## Covers banks up to this height above the water, so the edge is never bare.
@export var overlap: float = 0.45

## Boulders that part the river.
@export var rocks: NodePath = ^"../Rocks"

var _shape: EntlebuchShape
var _tool := SurfaceTool.new()
var _indices: Dictionary = {}
## River length up to each row, so that waves run evenly along the bends.
var _lengths := PackedFloat32Array()


func _ready() -> void:
	_shape = EntlebuchShape.valley()
	_measure_river()
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row: int in _lengths.size() - 1:
		_add_row(row)
	mesh = _tool.commit()
	material_override = WaterMaterial.new()
	_build_brook()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ripples := WaterRipples.new()
	ripples.material = material_override
	add_child(ripples)
	# The rocks are built after the water.
	_paint_wakes.call_deferred()


## White water behind every boulder that stands in the river.
func _paint_wakes() -> void:
	var stones: Node = get_node_or_null(rocks)
	if stones == null:
		return
	var wakes := WaterWakes.new(Rect2(-9.0, 0.0, 18.0, _lengths[_lengths.size() - 1]))
	for ball: CollisionShape3D in stones.find_children("*", "CollisionShape3D", true, false):
		var at: Vector3 = ball.global_position
		var radius: float = (ball.shape as SphereShape3D).radius
		var across: float = _shape.across_river(at.x, at.z)
		if absf(across) > 8.0 or _shape.lake_ratio(at.x, at.z) < 1.0 or absf(at.y - _shape.water_height(at.z)) > radius:
			continue
		var row: float = clampf((at.z + TerrainShape.HALF) / cell, 0.0, _lengths.size() - 1.001)
		var along: float = lerpf(_lengths[int(row)], _lengths[int(row) + 1], fposmod(row, 1.0))
		wakes.add(Vector2(across, along), radius, 2.0 + radius * 5.0, 1.0)
	wakes.apply_to(material_override)


func _measure_river() -> void:
	var length: float = 0.0
	for row: int in int(TerrainShape.SIZE / cell) + 1:
		var z: float = row * cell - TerrainShape.HALF
		_lengths.append(length)
		length += Vector2(_shape.river_x(z + cell) - _shape.river_x(z), cell).length()


func _add_row(row: int) -> void:
	var z: float = row * cell - TerrainShape.HALF
	var middle: float = _shape.river_x(z)
	var left: float = middle - 16.0
	var right: float = middle + 16.0
	if absf(z - EntlebuchShape.LAKE_CENTER.y) < EntlebuchShape.LAKE_RADII.y * 1.4:
		left = minf(left, EntlebuchShape.LAKE_CENTER.x - EntlebuchShape.LAKE_RADII.x * 1.4)
		right = maxf(right, EntlebuchShape.LAKE_CENTER.x + EntlebuchShape.LAKE_RADII.x * 1.4)
	for column: int in range(floori(left / cell), ceili(right / cell)):
		var corners: Array[Vector2i] = [Vector2i(column, row), Vector2i(column + 1, row),
				Vector2i(column + 1, row + 1), Vector2i(column, row + 1)]
		if corners.any(_is_wet):
			for i: int in [0, 1, 2, 0, 2, 3]:
				_tool.add_index(_vertex(corners[i]))


## The brook is a narrow ribbon that follows its bed downhill.
func _build_brook() -> void:
	const HALF_WIDTH: float = 1.9
	var ways: Ways = Ways.shared()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var length: float = 0.0
	var count: int = ways.brook.size()
	for i: int in count:
		var here: Vector2 = ways.brook[i]
		var ahead: Vector2 = (ways.brook[mini(i + 1, count - 1)] - ways.brook[maxi(i - 1, 0)]).normalized()
		if i > 0:
			length += here.distance_to(ways.brook[i - 1])
		for side: int in 3:
			var across: float = (side - 1) * HALF_WIDTH
			var at: Vector2 = here + Vector2(-ahead.y, ahead.x) * across
			tool.set_normal(Vector3.UP)
			tool.set_uv(Vector2(across, -length))
			tool.set_uv2(Vector2(0.24 if side == 1 else 0.02, 0.0))
			tool.set_color(Color(ahead.x * 0.5 + 0.5, ahead.y * 0.5 + 0.5, 0.0, 0.42))
			tool.add_vertex(Vector3(at.x, ways.brook_levels[i], at.y))
		if i > 0:
			for side: int in 2:
				var a: int = (i - 1) * 3 + side
				for index: int in [a, a + 1, a + 4, a, a + 4, a + 3]:
					tool.add_index(index)
	var ribbon := MeshInstance3D.new()
	ribbon.mesh = tool.commit()
	ribbon.material_override = material_override
	ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ribbon)


func _is_wet(at: Vector2i) -> bool:
	var x: float = at.x * cell
	var z: float = at.y * cell - TerrainShape.HALF
	return _shape.water_level_at(x, z) + overlap > _shape.height_at(x, z)


## UV = metres across and along the river. Colour: rg = current direction,
## b = lake (1) or river (0), a = rapid. UV2.x = depth of the water.
func _vertex(at: Vector2i) -> int:
	if _indices.has(at):
		return _indices[at]
	var x: float = at.x * cell
	var z: float = at.y * cell - TerrainShape.HALF
	var current := Vector2(_shape.river_x(z - 1.0) - _shape.river_x(z + 1.0), -2.0).normalized()
	var fall: float = (_shape.water_height(z + 2.0) - _shape.water_height(z - 2.0)) / 4.0
	var lake: float = 1.0 - smoothstep(0.72, 1.12, _shape.lake_ratio(x, z))
	var shallow: float = 1.0 - smoothstep(0.35, 0.65, _shape.river_depth(z))
	_tool.set_normal(Vector3.UP)
	_tool.set_uv(Vector2(_shape.across_river(x, z), _lengths[at.y]))
	_tool.set_uv2(Vector2(_shape.water_level_at(x, z) - _shape.height_at(x, z), 0.0))
	_tool.set_color(Color(current.x * 0.5 + 0.5, current.y * 0.5 + 0.5, lake,
			clampf(smoothstep(0.014, 0.05, fall) + shallow * 0.45, 0.0, 1.0)))
	_tool.add_vertex(Vector3(x, _shape.water_height(z), z))
	_indices[at] = _indices.size()
	return _indices[at]
