extends MeshInstance3D
## Still water for the place at the shore, made like the practice pond.

const HALF: int = 31
const CELL: float = 2.0


func _ready() -> void:
	var shape: TerrainShape = TerrainShape.shared()
	var middle: Vector2 = SheetPlan.middle_of(2)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var side: int = HALF * 2 + 1
	for i: int in side * side:
		@warning_ignore("integer_division")
		var at: Vector2 = middle + Vector2(i % side - HALF, i / side - HALF) * CELL
		tool.set_normal(Vector3.UP)
		tool.set_uv(at)
		tool.set_uv2(Vector2(KitShape.WATER - shape.height_at(at.x, at.y), 0.0))
		tool.set_color(Color(0.5, 0.5, 1.0, 0.0))
		tool.add_vertex(Vector3(at.x, KitShape.WATER, at.y))
	for iz: int in side - 1:
		for ix: int in side - 1:
			var a: int = iz * side + ix
			for corner: int in [a, a + 1, a + 1 + side, a, a + 1 + side, a + side]:
				tool.add_index(corner)
	mesh = tool.commit()
	material_override = WaterMaterial.new()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
