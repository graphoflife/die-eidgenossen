class_name LakeWater
extends MeshInstance3D
## The surface of the lake in the test world.

@export var cell: float = 2.0


func _ready() -> void:
	var shape: TerrainShape = TerrainShape.shared()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var known: Dictionary = {}
	var half := Vector2i((LakeBay.RADII * 1.25 / cell).ceil())
	for iz: int in range(-half.y, half.y):
		for ix: int in range(-half.x, half.x):
			var middle: Vector2 = LakeBay.MIDDLE + (Vector2(ix, iz) + Vector2(0.5, 0.5)) * cell
			if LakeBay.ratio(middle.x, middle.y) > 1.08:
				continue
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var key: Vector2i = Vector2i(ix, iz) + corner
				if not known.has(key):
					known[key] = known.size()
					var at: Vector2 = LakeBay.MIDDLE + Vector2(key) * cell
					tool.set_normal(Vector3.UP)
					tool.set_uv(at)
					tool.set_uv2(Vector2(LakeBay.LEVEL - shape.height_at(at.x, at.y), 0.0))
					tool.set_color(Color(0.5, 0.5, 1.0, 0.0))
					tool.add_vertex(Vector3(at.x, LakeBay.LEVEL, at.y))
				tool.add_index(known[key])
	mesh = tool.commit()
	material_override = WaterMaterial.new()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ripples := WaterRipples.new()
	ripples.material = material_override
	add_child(ripples)
	add_to_group(Swell.GROUP)
