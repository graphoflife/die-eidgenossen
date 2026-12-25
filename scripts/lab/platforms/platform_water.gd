class_name PlatformWater
extends MeshInstance3D
## Water of a platform of the lab, wherever its land lies below the level of
## the water. Where it reaches the edge a pane of glass holds it, and one looks
## into it from the side.

const CUT_SHADER: Shader = preload("res://shaders/water_cut.gdshader")
const CELL: float = 1.0
## The pane stands so much higher than the water.
const RIM: float = 0.22
const PANE: float = 0.08

var _shape: IslandShape
var _tool := SurfaceTool.new()
var _corners: Dictionary[Vector2i, int] = {}


func _init(shape: IslandShape) -> void:
	_shape = shape
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half: int = int(TerrainShape.HALF / CELL)
	for iz: int in range(-half, half):
		for ix: int in range(-half, half):
			_add_cell(Vector2i(ix, iz))
	mesh = _tool.commit()
	material_override = WaterMaterial.new()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_to_group(Swell.GROUP)
	var ripples := WaterRipples.new()
	ripples.material = material_override
	add_child(ripples)
	_build_panes()


## With one corner more than is wet, so that the shader finds the shoreline.
func _add_cell(cell: Vector2i) -> void:
	const AROUND: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]
	if not AROUND.any(func(corner: Vector2i) -> bool: return _depth(Vector2(cell + corner) * CELL) > -0.15):
		return
	for i: int in [0, 1, 2, 0, 2, 3]:
		var key: Vector2i = cell + AROUND[i]
		if not _corners.has(key):
			_corners[key] = _corners.size()
			var at: Vector2 = Vector2(key) * CELL
			_tool.set_normal(Vector3.UP)
			_tool.set_uv(at)
			_tool.set_uv2(Vector2(_depth(at), 0.0))
			_tool.set_color(Color(0.5, 0.5, 1.0, 0.0))
			_tool.add_vertex(Vector3(at.x, _level(at), at.y))
		_tool.add_index(_corners[key])


## The outermost points count as inside.
func _level(at: Vector2) -> float:
	var most: float = TerrainShape.HALF - 0.01
	var inside: Vector2 = at.clampf(-most, most)
	return _shape.water_level_at(inside.x, inside.y)


func _depth(at: Vector2) -> float:
	return _level(at) - _shape.height_at(at.x, at.y)


# --- The panes ------------------------------------------------------------------------

## UV = metres along the side, metres below the water.
func _build_panes() -> void:
	var half: float = TerrainShape.HALF
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var body := StaticBody3D.new()
	add_child(body)
	for side: int in 4:
		var along := Vector2.RIGHT.rotated(side * PI * 0.5).round()
		var out := Vector2(-along.y, along.x)
		for i: int in int(half * 2.0):
			var from: Vector2 = along * (i - half) + out * half
			var to: Vector2 = from + along
			if maxf(_depth(from), _depth(to)) <= 0.0:
				continue
			var seen: Array[Vector3] = []
			var marks: Array[Vector2] = []
			for at: Vector2 in [from, to]:
				var level: float = _level(at)
				var low: float = minf(_shape.height_at(at.x, at.y), level)
				var place: Vector2 = at + out * Island.OUTSIDE
				seen.append_array([Vector3(place.x, level + RIM, place.y), Vector3(place.x, low, place.y)])
				marks.append_array([Vector2(at.dot(along), -RIM), Vector2(at.dot(along), level - low)])
			for corner: int in [0, 2, 1, 1, 2, 3]:
				tool.set_normal(Vector3(out.x, 0, out.y))
				tool.set_uv(marks[corner])
				tool.add_vertex(seen[corner])
			var high: float = maxf(seen[0].y - seen[1].y, seen[2].y - seen[3].y)
			var middle: Vector2 = (from + to) * 0.5 + out * (Island.OUTSIDE + PANE * 0.5)
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(1.0 if along.x != 0.0 else PANE, high, PANE if along.x != 0.0 else 1.0)
			shape.shape = box
			shape.position = Vector3(middle.x, seen[0].y - high * 0.5, middle.y)
			body.add_child(shape)
	var material := ShaderMaterial.new()
	material.shader = CUT_SHADER
	var pane := MeshInstance3D.new()
	pane.mesh = tool.commit()
	pane.material_override = material
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pane)
