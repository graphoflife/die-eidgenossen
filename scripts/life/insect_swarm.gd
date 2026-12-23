class_name InsectSwarm
extends MultiMeshInstance3D
## A dancing cloud of tiny insects, moved by the graphics card alone:
## mayflies over the water towards evening, moths around a lit window.

enum Where {WATER, WINDOW}

@export var where: Where = Where.WATER
@export var count: int = 60
@export var insect_size: float = 0.011
@export var color := Color(0.62, 0.55, 0.40)
@export var box := Vector3(1.5, 1.1, 1.5)
@export var from_hour: float = 15.5
@export var until_hour: float = 19.3
@export var reach: float = 26.0
## Seconds until the cloud has gathered or scattered.
@export var gather_seconds: float = 6.0

var sense: Surroundings
var windows: Array[Node] = []

var _amount: float = 0.0
var _next_look: float = 0.0
var _material := ShaderMaterial.new()


func _ready() -> void:
	_material.shader = preload("res://shaders/wings.gdshader")
	_material.set_shader_parameter(&"insect_size", insect_size)
	_material.set_shader_parameter(&"box", box)
	_material.set_shader_parameter(&"color", color)
	_material.set_shader_parameter(&"around_light", where == Where.WINDOW)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = _wings()
	multimesh.instance_count = count
	for i: int in count:
		multimesh.set_instance_transform(i, Transform3D.IDENTITY)
	material_override = _material
	custom_aabb = AABB(-box * 1.5, box * 3.0)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


func live(delta: float) -> void:
	var awake: bool = _is_awake()
	var near: bool = global_position.distance_to(sense.eye) < reach * 1.5
	_amount = move_toward(_amount, 1.0 if awake and near else 0.0, delta / gather_seconds)
	visible = _amount > 0.0
	_material.set_shader_parameter(&"amount", _amount)
	_next_look -= delta
	if awake and _amount <= 0.0 and (_next_look <= 0.0 or sense.arrived):
		_next_look = 1.0
		if _settle() and sense.arrived:
			_amount = 1.0


func _is_awake() -> bool:
	var hour: float = DayClock.april_hour()
	var in_time: bool = hour > from_hour and hour < until_hour if from_hour < until_hour else hour > from_hour or hour < until_hour
	return in_time and Weather.current.precipitation < 0.08 and Weather.current.wind_speed < 5.5 and Weather.temperature_at(sense.eye.y) > 3.0 \
			and Weather.snow_cover_at(sense.eye.y) < 0.2


func _settle() -> bool:
	if where == Where.WINDOW:
		var best: float = reach
		for window: Node in windows:
			var glow := window as WindowGlow
			var away: float = glow.global_position.distance_to(sense.eye)
			if away < best:
				best = away
				global_transform = Transform3D(glow.global_basis.orthonormalized(), glow.global_position + glow.global_basis.z.normalized() * 0.45)
		return best < reach
	for i: int in 14:
		var place: Vector3 = sense.around(sense.eye, 6.0, reach)
		var depth: float = sense.water_depth(place.x, place.z)
		if depth > 0.15 and depth < 1.6 and sense.is_inside_land(place.x, place.z):
			global_position = Vector3(place.x, sense.water_level(place.x, place.z) + box.y * 0.5 + 0.55, place.z)
			return true
	return false


## Two wings and a thin body, one unit long.
func _wings() -> ArrayMesh:
	var points := PackedVector3Array()
	for side: float in [-1.0, 1.0]:
		points.append_array([Vector3(0, 0, -0.3), Vector3(side, 0, -0.5), Vector3(side * 0.8, 0, 0.3)])
	points.append_array([Vector3(-0.12, 0, -0.5), Vector3(0.12, 0, -0.5), Vector3(0, 0, 1.1)])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
