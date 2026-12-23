class_name BalanceMark
extends Node3D
## A ring in the shavings under the opponent: the dot shows where the weight
## is, and glows when it is far enough out to be thrown.

const CALM := Color(0.96, 0.93, 0.84, 0.55)
const RIPE := Color(1.0, 0.62, 0.16, 0.95)
const OWN := Color(0.55, 0.75, 0.95, 0.75)

var _ring: MeshInstance3D = _make(0.41, 0.45)
var _dot: MeshInstance3D = _make(0.0, 0.085)
var _own: MeshInstance3D = _make(0.0, 0.055)


func _init() -> void:
	top_level = true
	for part: MeshInstance3D in [_ring, _dot, _own]:
		add_child(part)


func show_balance(at: Vector3, balance: Vector3, ripe_from: float, own: Vector3) -> void:
	var ripe: bool = balance.length() > ripe_from
	_ring.global_position = _low(at)
	_dot.global_position = _low(at + balance * 0.43 / maxf(ripe_from, 0.1))
	_own.global_position = _low(own)
	_paint(_ring, RIPE if ripe else CALM)
	_paint(_dot, RIPE if ripe else CALM)
	_paint(_own, OWN)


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
