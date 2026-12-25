class_name WingTrails
extends MeshInstance3D
## Thin white threads behind the wing tips at speed.

const KEPT: int = 14

var on: bool = true

var _tips: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
var _strong := PackedFloat32Array()
var _mesh := ArrayMesh.new()


func _ready() -> void:
	mesh = _mesh
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.vertex_color_use_as_albedo = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	material_override = paint


## tips: left and right, in the world; every physics step.
func follow(tips: Array, strength: float) -> void:
	for i: int in 2:
		_tips[i].append(tips[i])
	_strong.append(strength)
	if _strong.size() > KEPT:
		_strong.remove_at(0)
		for i: int in 2:
			_tips[i].remove_at(0)


func _process(_delta: float) -> void:
	_mesh.clear_surfaces()
	if not on or _strong.size() < 3:
		return
	var eye: Vector3 = get_viewport().get_camera_3d().global_position
	for one: PackedVector3Array in _tips:
		var points := PackedVector3Array()
		var colors := PackedColorArray()
		for i: int in one.size():
			var along: Vector3 = one[mini(i + 1, one.size() - 1)] - one[maxi(i - 1, 0)]
			var aside: Vector3 = along.cross(eye - one[i]).normalized() * 0.008
			var tone := Color(1, 1, 1, 0.40 * _strong[i] * float(i) / one.size())
			points.append_array([one[i] - aside, one[i] + aside])
			colors.append_array([tone, tone])
		var parts: Array = []
		parts.resize(Mesh.ARRAY_MAX)
		parts[Mesh.ARRAY_VERTEX] = points
		parts[Mesh.ARRAY_COLOR] = colors
		_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP, parts)
