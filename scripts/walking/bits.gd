class_name Bits
extends MultiMeshInstance3D
## A small stock of tiny things that fly up and fall down: crumbs of snow,
## drops, clods, leaves, seeds. One picture call for all; asleep when none flies.

const PLACES: int = 72

var _at := PackedVector3Array()
var _way := PackedVector3Array()
## Seconds left; size; how strongly it falls (1 = like a stone, 0.05 = like a seed); ground below.
var _left := PackedFloat32Array()
var _size := PackedFloat32Array()
var _heavy := PackedFloat32Array()
var _ground := PackedFloat32Array()
var _next: int = 0


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	var lump := SphereMesh.new()
	lump.radius = 0.5
	lump.height = 0.8
	lump.radial_segments = 5
	lump.rings = 2
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.roughness = 0.9
	lump.material = paint
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = lump
	multimesh.instance_count = PLACES
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-4000, -4000, -4000), Vector3(8000, 8000, 8000))
	_left.resize(PLACES)
	_size.resize(PLACES)
	_heavy.resize(PLACES)
	_ground.resize(PLACES)
	_at.resize(PLACES)
	_way.resize(PLACES)
	for i: int in PLACES:
		multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	visible = false


func throw(at: Vector3, way: Vector3, size: float, color: Color, heavy: float = 1.0, seconds: float = 1.2) -> void:
	_next = (_next + 1) % PLACES
	_at[_next] = at
	_way[_next] = way
	_size[_next] = size
	_heavy[_next] = heavy
	_left[_next] = seconds
	_ground[_next] = at.y - 0.02
	multimesh.set_instance_color(_next, color)
	visible = true


func _process(delta: float) -> void:
	if not visible:
		return
	var wind := Vector3(Weather.wind.x, 0, Weather.wind.y)
	var alive: bool = false
	for i: int in PLACES:
		if _left[i] <= 0.0:
			continue
		_left[i] -= delta
		var light: float = 1.0 - _heavy[i]
		_way[i] = _way[i].lerp(wind * 0.25 * light + Vector3.DOWN * 0.18 * light, clampf(light * 3.0 * delta, 0.0, 1.0)) + Vector3.DOWN * 9.8 * _heavy[i] * delta
		_at[i] += _way[i] * delta
		if _at[i].y < _ground[i]:
			_at[i].y = _ground[i]
			_way[i] = Vector3.ZERO
			_left[i] = minf(_left[i], 0.25)
		if _left[i] <= 0.0:
			multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), _at[i]))
			continue
		alive = true
		var shown: float = _size[i] * smoothstep(0.0, 0.25, _left[i])
		multimesh.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(_left[i] * 7.0, i, _left[i] * 5.0)).scaled(Vector3.ONE * shown), _at[i]))
	visible = alive
