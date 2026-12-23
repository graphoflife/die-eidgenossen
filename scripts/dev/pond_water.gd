extends MeshInstance3D
## Still water of the practice pond, in the same shape as the other waters.

@export var cell: float = 1.0


func _ready() -> void:
	var shape: TerrainShape = TerrainShape.shared()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var known: Dictionary = {}
	var half: Vector2 = DevShape.POND_RADII * 1.2
	for iz: int in range(-ceili(half.y), ceili(half.y)):
		for ix: int in range(-ceili(half.x), ceili(half.x)):
			var corners: Array[Vector2i] = [Vector2i(ix, iz), Vector2i(ix + 1, iz), Vector2i(ix + 1, iz + 1), Vector2i(ix, iz + 1)]
			for i: int in [0, 1, 2, 0, 2, 3]:
				var key: Vector2i = corners[i]
				if not known.has(key):
					known[key] = known.size()
					var at: Vector2 = DevShape.POND + Vector2(key) * cell
					tool.set_normal(Vector3.UP)
					tool.set_uv(at)
					tool.set_uv2(Vector2(DevShape.POND_LEVEL - shape.height_at(at.x, at.y), 0.0))
					tool.set_color(Color(0.5, 0.5, 1.0, 0.0))
					tool.add_vertex(Vector3(at.x, DevShape.POND_LEVEL, at.y))
				tool.add_index(known[key])
	mesh = tool.commit()
	material_override = WaterMaterial.new()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ripples := WaterRipples.new()
	ripples.material = material_override
	add_child(ripples)
