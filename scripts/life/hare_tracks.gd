class_name HareTracks
extends MultiMeshInstance3D
## The trail of a hare across a snowed-in meadow: both hind feet side by side
## in front, the front feet one behind the other after them, again and again.

@export var bounds: int = 46
@export var least_snow: float = 0.35
@export var bound_length: float = 1.15
## A new trail when the viewer is this far from the old one, metres.
@export var forget_after: float = 75.0

var sense: Surroundings

var _material := ShaderMaterial.new()
var _next_look: float = 0.0
var _middle := Vector3.INF


func _ready() -> void:
	_material.shader = preload("res://shaders/footprint.gdshader")
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.orientation = PlaneMesh.FACE_Y
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	multimesh.instance_count = bounds * 4
	visible = false


func live(delta: float) -> void:
	if visible:
		_material.set_shader_parameter(&"fallen_snow", Weather.fallen_snow)
	_next_look -= delta
	if _next_look > 0.0 and not sense.arrived:
		return
	_next_look = 2.0
	var snowed_in: bool = Weather.snow_cover_at(sense.eye.y) > least_snow
	visible = snowed_in and _middle != Vector3.INF
	if snowed_in and (_middle == Vector3.INF or _middle.distance_to(sense.eye) > forget_after):
		_lay()


func _lay() -> void:
	var at: Vector3 = sense.in_front(5.0, 16.0) if sense.arrived else sense.in_front(30.0, 45.0)
	var yaw: float = randf() * TAU
	var places: Array[Transform3D] = []
	for i: int in bounds:
		if not _is_meadow(at):
			break
		var ahead := Vector3(-sin(yaw), 0, -cos(yaw))
		for foot: Vector4 in [Vector4(-0.055, -0.20, 0.055, 0.14), Vector4(0.055, -0.17, 0.055, 0.14), Vector4(-0.012, 0.03, 0.04, 0.07), Vector4(0.014, 0.20, 0.04, 0.07)]:
			var spot: Vector3 = at - ahead * foot.y + ahead.cross(Vector3.UP) * foot.x
			spot = sense.on_ground(spot.x, spot.z)
			var up: Vector3 = sense.shape.normal_at(spot.x, spot.z)
			var right: Vector3 = ahead.cross(up).normalized()
			places.append(Transform3D(Basis(right * foot.z, up, right.cross(up) * foot.w), spot + up * 0.022))
		yaw += randf_range(-0.16, 0.16)
		at += ahead * bound_length * randf_range(0.8, 1.25)
	if places.size() < 40:
		return
	for i: int in places.size():
		multimesh.set_instance_transform(i, places[i])
		multimesh.set_instance_custom_data(i, Color(Weather.fallen_snow, 0, 0, 0))
	multimesh.visible_instance_count = places.size()
	_middle = places[places.size() >> 1].origin
	visible = true


func _is_meadow(at: Vector3) -> bool:
	return sense.is_inside_land(at.x, at.z) and not sense.shape.is_wet(at.x, at.z, 0.3) and sense.shape.building_distance(at.x, at.z) > 3.0 and sense.shape.forest_at(at.x, at.z, at.y) < 0.4
