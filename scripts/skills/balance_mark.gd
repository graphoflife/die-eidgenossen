class_name BalanceMark
extends Node3D
## A ring in the shavings under the opponent. A wide one closes in on it: when it
## is there he falls, or may be thrown; then both glow and an arrow shows the way.

const CALM := Color(0.15, 0.10, 0.06, 0.55)
const NEARS := Color(0.95, 0.42, 0.10, 0.80)
## How much larger the wide ring is at first.
const WIDEST: float = 2.6
const RIPE := Color(1.0, 0.62, 0.16, 0.95)

var _ring: MeshInstance3D = _make(0.41, 0.46)
var _wide: MeshInstance3D = _make(0.435, 0.46)
var _arrow: MeshInstance3D = _make_arrow()


func _init() -> void:
	top_level = true
	for part: MeshInstance3D in [_ring, _wide, _arrow]:
		add_child(part)


## open: 1 = the wide ring is far, 0 = it is there.
func show_balance(at: Vector3, balance: Vector3, ripe: bool, open: float) -> void:
	_wide.visible = not ripe
	_wide.global_position = _low(at)
	_wide.scale = Vector3.ONE * lerpf(1.0, WIDEST, clampf(open, 0.0, 1.0))
	_paint(_wide, NEARS)
	_ring.global_position = _low(at)
	_ring.scale = Vector3.ONE * (1.25 if ripe else 1.0)
	_paint(_ring, RIPE if ripe else CALM)
	_paint(_arrow, RIPE)
	_arrow.visible = ripe
	_arrow.global_position = _low(at + balance.normalized() * 0.6)
	_arrow.rotation.y = atan2(-balance.x, -balance.z)


static func _low(at: Vector3) -> Vector3:
	return TerrainShape.shared().on_ground(Vector2(at.x, at.z), 0.07)


static func _paint(part: MeshInstance3D, color: Color) -> void:
	(part.material_override as StandardMaterial3D).albedo_color = color


static func _make(inner: float, outer: float) -> MeshInstance3D:
	var lines := SurfaceTool.new()
	lines.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i: int in 41:
		var out := Vector3(cos(TAU * i / 40.0), 0, sin(TAU * i / 40.0))
		lines.add_vertex(out * inner)
		lines.add_vertex(out * outer)
	return _show(lines)


static func _make_arrow() -> MeshInstance3D:
	var lines := SurfaceTool.new()
	lines.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p: Vector3 in [Vector3(-0.20, 0, 0), Vector3(0, 0, -0.34), Vector3(0.20, 0, 0)]:
		lines.add_vertex(p)
	return _show(lines)


static func _show(lines: SurfaceTool) -> MeshInstance3D:
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.no_depth_test = true
	var part := MeshInstance3D.new()
	part.mesh = lines.commit()
	part.material_override = paint
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return part
