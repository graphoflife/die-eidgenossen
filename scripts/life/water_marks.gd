class_name WaterMarks
extends MultiMeshInstance3D
## Marks that animals leave on the water: rings of rising fish and landing
## birds, and the wakes of swimming ones.

const PLACES: int = 40
const LIFT: float = 0.012

var _age := PackedFloat32Array()
var _life := PackedFloat32Array()
var _looks := PackedColorArray()
var _next: int = 0


func _ready() -> void:
	var quad := PlaneMesh.new()
	quad.size = Vector2(2, 2)
	quad.subdivide_depth = 0
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/water_marks.gdshader")
	# After the water itself.
	material.render_priority = 2
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	multimesh.instance_count = PLACES
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i: int in PLACES:
		_age.append(1.0)
		_life.append(1.0)
		_looks.append(Color())
		multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	visible = false


## A ring that grows to this radius.
func ring(at: Vector3, radius: float, strength: float = 1.0, seconds: float = 2.6) -> void:
	_put(Transform3D(Basis.from_scale(Vector3(radius, 1.0, radius)), at + Vector3.UP * LIFT), seconds, strength, 0.0)


## One piece of the wake behind a swimmer; it spreads and fades.
func wake(at: Vector3, yaw: float, wide: float, strength: float) -> void:
	_put(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * wide), at + Vector3.UP * LIFT), 1.5, strength, 1.0)


func _put(place: Transform3D, seconds: float, strength: float, kind: float) -> void:
	if not visible:
		for i: int in PLACES:
			multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), place.origin))
	visible = true
	_next = (_next + 1) % PLACES
	multimesh.set_instance_transform(_next, place)
	_age[_next] = 0.0
	_life[_next] = seconds
	_looks[_next] = Color(0.0, strength, kind, randf())
	multimesh.set_instance_custom_data(_next, _looks[_next])


func live(delta: float) -> void:
	if not visible:
		return
	var alive: bool = false
	for i: int in PLACES:
		if _age[i] >= 1.0:
			continue
		alive = true
		_age[i] = minf(_age[i] + delta / _life[i], 1.0)
		_looks[i].r = _age[i]
		multimesh.set_instance_custom_data(i, _looks[i])
	visible = alive
