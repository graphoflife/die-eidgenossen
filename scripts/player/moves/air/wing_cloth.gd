class_name WingCloth
extends MeshInstance3D
## The wings of the suit: cloth from the hands to the hips and between the legs.
## Made for one pose, standing with arms and legs spread; the figure is turned
## as a whole in flight, so the cloth never has to change its shape.

const HAND := Vector3(0.74, 1.20, 0.02)
const SHOULDER := Vector3(0.17, 1.40, 0.03)
const HIP := Vector3(0.15, 0.86, 0.04)
const KNEE := Vector3(0.20, 0.52, 0.04)
const FOOT := Vector3(0.33, 0.14, 0.04)
const TONE := Color(0.86, 0.24, 0.03)
const SECOND := Color(0.93, 0.90, 0.82)

static var _paint: ShaderMaterial


func _init() -> void:
	if _paint == null:
		_paint = ShaderMaterial.new()
		_paint.shader = preload("res://shaders/wing_cloth.gdshader")
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		var turn := Vector3(side, 1, 1)
		# From the arm down to the side of the body and the knee.
		_sheet(tool, SHOULDER * turn, HAND * turn, KNEE * turn, HIP * turn, TONE, SECOND)
	_sheet(tool, HIP * Vector3(-1, 1, 1), HIP, FOOT, FOOT * Vector3(-1, 1, 1), SECOND, TONE)
	tool.generate_normals()
	mesh = tool.commit()
	material_override = _paint


## a-b is the front edge, d-c the rear one, hollowed a little.
func _sheet(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, first: Color, second: Color) -> void:
	const N: int = 8
	for i: int in N:
		for k: int in N:
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var u: float = float(i + corner.x) / N
				var v: float = float(k + corner.y) / N
				var at: Vector3 = a.lerp(b, u).lerp(d.lerp(c, u), v)
				# Filled with air towards the back.
				at.z += 0.10 * sin(PI * u) * sin(PI * v)
				var tone: Color = first
				tone.a = sin(PI * u) * v
				tool.set_color(tone)
				tool.set_uv2(Vector2(1.0 if second == TONE else 0.0, 0.0))
				tool.set_uv(Vector2(u, v))
				tool.add_vertex(at)
