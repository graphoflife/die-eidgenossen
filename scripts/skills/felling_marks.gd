class_name FellingMarks
extends MeshInstance3D
## What an experienced eye sees on the ground around a tree: where it would lie,
## to which side it leans, and the two ways out for whoever cuts it.

const FALL := Color(1.0, 0.90, 0.62, 0.62)
const LEAN := Color(1.0, 0.42, 0.20, 0.75)
const OUT := Color(0.62, 0.86, 1.0, 0.55)

var _shape: TerrainShape = TerrainShape.shared()
var _shown := Vector4.INF


func _init() -> void:
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.vertex_color_use_as_albedo = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.no_depth_test = true
	material_override = paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	top_level = true
	visible = false


## way = level direction of the fall; lean: length 1 = strong.
func point_out(foot: Vector3, way: Vector3, long: float, lean: Vector3) -> void:
	visible = true
	var now := Vector4(foot.x, foot.z, way.x, way.z)
	if now.distance_to(_shown) < 0.012:
		return
	_shown = now
	var lines := SurfaceTool.new()
	lines.begin(Mesh.PRIMITIVE_TRIANGLES)
	_ribbon(lines, foot, way, 0.8, long, 0.10, FALL, true)
	if lean.length() > 0.12:
		_ribbon(lines, foot, lean.normalized(), 0.6, 0.9 + 2.2 * minf(lean.length(), 1.4), 0.17, LEAN, true)
	for side: float in [-1.0, 1.0]:
		_ribbon(lines, foot, way.rotated(Vector3.UP, side * deg_to_rad(138.0)), 1.6, 7.0, 0.07, OUT, true)
	mesh = lines.commit()


func hide_all() -> void:
	visible = false


func _ribbon(lines: SurfaceTool, foot: Vector3, way: Vector3, from: float, to: float, wide: float, color: Color, arrow: bool) -> void:
	var side: Vector3 = way.cross(Vector3.UP).normalized()
	var steps: int = maxi(int((to - from) / 0.6), 1)
	for i: int in steps:
		var a: Vector3 = _on(foot + way * lerpf(from, to, float(i) / steps))
		var b: Vector3 = _on(foot + way * lerpf(from, to, (i + 0.72) / steps))
		_four(lines, a - side * wide, b - side * wide, b + side * wide, a + side * wide, color)
	if arrow:
		var root: Vector3 = _on(foot + way * to)
		lines.set_color(color)
		for p: Vector3 in [root - side * wide * 3.2, _on(foot + way * (to + wide * 7.0)), root + side * wide * 3.2]:
			lines.add_vertex(p)


func _four(lines: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	lines.set_color(color)
	for p: Vector3 in [a, b, c, a, c, d]:
		lines.add_vertex(p)


func _on(at: Vector3) -> Vector3:
	return _shape.on_ground(Vector2(at.x, at.z), 0.07)


## See ComesAlong.
func land_changed(_by: Vector3) -> void:
	_shape = Journey.stream.land_now()
