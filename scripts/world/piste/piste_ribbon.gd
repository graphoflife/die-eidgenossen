class_name PisteRibbon
extends MeshInstance3D
## A groomed piste laid over the land, along any line: its look follows the
## kinds of snow in SkiSnow. Lines of blue dye show the way in flat light.

const ALONG: float = 1.0
const ACROSS: float = 1.0
const RIM: float = 3.0
## The land's own triangles must not show through, metres.
const RAISED: float = 0.05

static var _paint: ShaderMaterial

var _s := SurfaceTool.new()
var _count: int = 0


## middle: func(metres down) -> Vector2; snow: func(x, z) -> kind or -1.
static func along(middle: Callable, from: float, to: float, half: float, snow: Callable) -> PisteRibbon:
	var ribbon := PisteRibbon.new()
	ribbon._begin()
	ribbon._lay(middle, from, to, half, snow)
	return ribbon


func _begin() -> void:
	_s.begin(Mesh.PRIMITIVE_TRIANGLES)


func _lay(middle: Callable, from: float, to: float, half: float, snow: Callable) -> void:
	var rows: int = ceili((to - from) / ALONG)
	var columns: int = ceili(half * 2.0 / ACROSS)
	for i: int in rows + 1:
		var down: float = lerpf(from, to, float(i) / rows)
		var at: Vector2 = middle.call(down)
		var right: Vector2 = side_at(middle, down)
		for k: int in columns + 1:
			var x: float = lerpf(-half, half, float(k) / columns)
			var p: Vector2 = at + right * x
			var here: Color = _kind_color(snow, p)
			here.a = smoothstep(0.0, RIM, half - absf(x)) * smoothstep(from, from + 4.0, down) * smoothstep(to, to - 8.0, down)
			_point(p, Vector2(x, down), here, 0.0)
	_weave(0, rows, columns)
	_count += (rows + 1) * (columns + 1)


## Softened over a few metres, so that no patch has a drawn edge.
func _kind_color(snow: Callable, p: Vector2) -> Color:
	var c := Color(0, 0, 0, 1)
	for o: Vector2 in [Vector2.ZERO, Vector2(2.4, 0), Vector2(-2.4, 0), Vector2(0, 3.6), Vector2(0, -3.6)]:
		match snow.call(p.x + o.x, p.y + o.y):
			SkiSnow.Kind.ICE:
				c.r += 0.2
			SkiSnow.Kind.SOFT, SkiSnow.Kind.DEEP, SkiSnow.Kind.WET:
				c.g += 0.2
			SkiSnow.Kind.RUTS:
				c.b += 0.2
	return c


func _weave(first: int, rows: int, columns: int) -> void:
	for i: int in rows:
		for k: int in columns:
			var a: int = first + i * (columns + 1) + k
			var b: int = a + columns + 1
			for corner: int in [a, b, a + 1, a + 1, b, b + 1]:
				_s.add_index(corner)


func _point(p: Vector2, uv: Vector2, color: Color, blue: float) -> void:
	var shape: TerrainShape = TerrainShape.shared()
	_s.set_normal(shape.normal_at(p.x, p.y))
	_s.set_color(color)
	_s.set_uv(uv)
	_s.set_uv2(Vector2(blue, 0))
	_s.add_vertex(shape.on_ground(p, RAISED))


## A line of blue dye through all points on the map.
func dye(line: PackedVector2Array, wide: float = 0.50) -> void:
	var points := PackedVector2Array()
	for i: int in line.size() - 1:
		var pieces: int = maxi(ceili(line[i].distance_to(line[i + 1]) / 1.0), 1)
		for k: int in pieces:
			points.append(line[i].lerp(line[i + 1], float(k) / pieces))
	points.append(line[-1])
	var way: float = 0.0
	for i: int in points.size():
		var ahead: Vector2 = (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		var right := Vector2(-ahead.y, ahead.x)
		for k: int in 2:
			_point(points[i] + right * wide * (k - 0.5), Vector2(k * wide, way), Color(0, 0, 0, 0.9), 1.0)
		way += 1.0
	_weave(_count, points.size() - 1, 1)
	_count += points.size() * 2


## Call when all lines are drawn.
func finish() -> void:
	mesh = _s.commit()
	if _paint == null:
		_paint = ShaderMaterial.new()
		_paint.shader = preload("res://shaders/piste.gdshader")
		_paint.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
		_paint.render_priority = -1
	material_override = _paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func side_at(middle: Callable, down: float) -> Vector2:
	var ahead: Vector2 = ((middle.call(down + 1.0) as Vector2) - (middle.call(down - 1.0) as Vector2)).normalized()
	return Vector2(-ahead.y, ahead.x)
