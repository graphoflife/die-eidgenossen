class_name FishModel
extends MeshInstance3D
## A single fish seen from close by, made from its FishKind. Lies along z, head
## at -z, back up; middle of the body = its origin.

## Along the body: place, height and thickness as shares of the largest.
const PROFILE: Array[Vector3] = [Vector3(0.0, 0.10, 0.12), Vector3(0.04, 0.36, 0.44), Vector3(0.10, 0.62, 0.76), Vector3(0.20, 0.86, 0.98), Vector3(0.33, 1.0, 1.0),
	Vector3(0.48, 0.95, 0.90), Vector3(0.62, 0.74, 0.68), Vector3(0.75, 0.48, 0.42), Vector3(0.84, 0.33, 0.24), Vector3(0.90, 0.31, 0.12)]
const AROUND: int = 12

var long: float
var alive: float = 1.0

var _paint := ShaderMaterial.new()
var _time: float = 0.0
var _kind: FishKind


func _init(kind: FishKind, kilos: float) -> void:
	_kind = kind
	long = kind.length_of(kilos)
	mesh = _build()
	_paint.shader = preload("res://shaders/fish_catch.gdshader")
	_paint.set_shader_parameter(&"back", kind.back)
	_paint.set_shader_parameter(&"flank", kind.flank)
	_paint.set_shader_parameter(&"belly", kind.belly)
	_paint.set_shader_parameter(&"fins", kind.fins)
	_paint.set_shader_parameter(&"pattern", kind.pattern)
	material_override = _paint


## Only a dark shape, for a fish under the water.
func shade() -> void:
	_paint.set_shader_parameter(&"under", 1.0)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _process(delta: float) -> void:
	_time += delta * lerpf(2.2, 15.0, clampf(alive, 0.0, 1.0))
	_paint.set_shader_parameter(&"bend", long * (0.10 + 0.55 * alive) * sin(_time))


func _build() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var high: float = long * _kind.deep * 0.5
	# A pike is pointed and keeps its height far back; a tench is round.
	var slim: bool = _kind.id == &"pike"
	for i: int in PROFILE.size():
		var p: Vector3 = PROFILE[i]
		var up: float = p.y
		var back: float = p.y
		if slim:
			up = lerpf(p.y, 0.92, smoothstep(0.30, 0.45, p.x) * smoothstep(0.78, 0.66, p.x)) * lerpf(0.72, 1.0, smoothstep(0.05, 0.28, p.x))
			back = up
		elif _kind.id == &"perch":
			back *= 1.0 + 0.16 * smoothstep(0.1, 0.32, p.x) * smoothstep(0.7, 0.4, p.x)
		for k: int in AROUND + 1:
			var a: float = TAU * k / AROUND
			var y: float = cos(a) * high * (back if cos(a) > 0.0 else up)
			var x: float = sin(a) * high * 0.56 * p.z
			tool.set_uv(Vector2(p.x, 0.5 - 0.5 * cos(a)))
			tool.set_color(Color(1, 1, 1, 1))
			tool.set_normal(Vector3(sin(a) * 1.6, cos(a), -0.25 if i < 3 else 0.12).normalized())
			tool.add_vertex(Vector3(x, y, (p.x - 0.42) * long))
	for i: int in PROFILE.size() - 1:
		for k: int in AROUND:
			var at: int = i * (AROUND + 1) + k
			for corner: int in [0, 1, AROUND + 2, 0, AROUND + 2, AROUND + 1]:
				tool.add_index(at + corner)
	var count: int = PROFILE.size() * (AROUND + 1)
	# Tail, back, belly and side fins.
	count = _fin(tool, count, [Vector3(0, 0.30, 0.88), Vector3(0, 1.05, 1.0), Vector3(0, 0.30, 0.955), Vector3(0, -0.30, 0.955), Vector3(0, -1.05, 1.0), Vector3(0, -0.30, 0.88)], high)
	var fin_at: float = 0.66 if slim else 0.40
	var tall: float = 1.75 if _kind.id == &"grayling" else 1.0
	count = _fin(tool, count, [Vector3(0, 0.80, fin_at - 0.05), Vector3(0, 0.80 + 0.62 * tall, fin_at + 0.01), Vector3(0, 0.70 + 0.50 * tall, fin_at + 0.10), Vector3(0, 0.62, fin_at + 0.14 * tall)], high)
	if _kind.id == &"perch":
		count = _fin(tool, count, [Vector3(0, 0.80, 0.58), Vector3(0, 1.12, 0.61), Vector3(0, 0.86, 0.69), Vector3(0, 0.55, 0.70)], high)
	elif _kind.id in [&"trout", &"whitefish", &"grayling"]:
		count = _fin(tool, count, [Vector3(0, 0.42, 0.74), Vector3(0, 0.66, 0.775), Vector3(0, 0.38, 0.775)], high)
	count = _fin(tool, count, [Vector3(0, -0.60, 0.66), Vector3(0, -1.12, 0.71), Vector3(0, -0.42, 0.76)], high)
	for side: float in [-1.0, 1.0]:
		count = _fin(tool, count, [Vector3(side * 0.42, -0.42, 0.24), Vector3(side * 0.92, -0.86, 0.35), Vector3(side * 0.62, -0.88, 0.37), Vector3(side * 0.42, -0.58, 0.26)], high)
		count = _fin(tool, count, [Vector3(side * 0.22, -0.86, 0.48), Vector3(side * 0.46, -1.24, 0.56), Vector3(side * 0.18, -0.90, 0.56)], high)
		count = _eye(tool, count, side, high)
	return tool.commit()


## Flat fan; z is a share of the length, x and y of half the height.
func _fin(tool: SurfaceTool, first: int, points: Array[Vector3], high: float) -> int:
	for point: Vector3 in points:
		tool.set_uv(Vector2(point.z, 0.5))
		tool.set_color(Color(1, 1, 1, 0))
		tool.set_normal(Vector3(1.0 if point.x >= 0.0 else -1.0, 0.4, 0))
		tool.add_vertex(Vector3(point.x * high * 0.6, point.y * high, (point.z - 0.42) * long))
	for i: int in range(1, points.size() - 1):
		for corner: int in [0, i, i + 1]:
			tool.add_index(first + corner)
	return first + points.size()


func _eye(tool: SurfaceTool, first: int, side: float, high: float) -> int:
	const SIDES: int = 8
	var middle := Vector3(side * high * 0.56 * 0.78, high * 0.20, (0.118 - 0.42) * long)
	for ring: Array in [[0.012, 0.0, Color(0, 1, 0, 1)], [0.0075, 0.0014, Color(0, 0, 0, 1)]]:
		for k: int in SIDES:
			var a: float = TAU * k / SIDES
			tool.set_uv(Vector2(0.085, 0.4))
			tool.set_color(ring[2])
			tool.set_normal(Vector3(side, 0.2, 0))
			tool.add_vertex(middle + Vector3(side * (float(ring[1]) + 0.003) , sin(a), cos(a)) * Vector3(1, long * float(ring[0]), long * float(ring[0])))
		for k: int in range(1, SIDES - 1):
			for corner: int in [0, k, k + 1]:
				tool.add_index(first + corner)
		first += SIDES
	return first
