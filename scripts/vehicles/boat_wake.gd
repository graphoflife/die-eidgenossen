class_name BoatWake
extends MeshInstance3D
## The wake of a fast boat: two waves that run apart behind it, and foam between
## them. What one sees is also what lifts a boat that crosses it: height_at().

const KEPT: int = 64
const STEP: float = 1.4
const LIFE: float = 7.0

## Metres high behind a fast boat, metres broad, metres per second to the sides.
@export var high: float = 0.46
@export var broad: float = 0.85
@export var spreads: float = 1.9
@export var fades: float = 3.0

## Each: place on the still water, way to the right, age, strength.
var _places := PackedVector3Array()
var _sides := PackedVector3Array()
var _ages := PackedFloat32Array()
var _strong := PackedFloat32Array()
var _mesh := ArrayMesh.new()


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	mesh = _mesh
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/boat_wake.gdshader")
	# Over the water, which is painted late as well.
	paint.render_priority = 1
	material_override = paint


## Every physics step: the stern's place on the water, way to the right, 0-1.
func follow(at: Vector3, right: Vector3, strength: float, delta: float) -> void:
	for i: int in _ages.size():
		_ages[i] += delta
	while _ages.size() > 0 and (_ages[0] > LIFE or _ages.size() > KEPT):
		_places.remove_at(0)
		_sides.remove_at(0)
		_ages.remove_at(0)
		_strong.remove_at(0)
	if _places.is_empty() or _places[-1].distance_to(at) > STEP:
		_places.append(at)
		_sides.append(right)
		_ages.append(0.0)
		_strong.append(strength)


func clear() -> void:
	_places.clear()
	_sides.clear()
	_ages.clear()
	_strong.clear()


## Zero has moved, see WorldStream.
func shift(by: Vector3) -> void:
	for i: int in _places.size():
		_places[i] += by


func _apart(age: float) -> float:
	return 0.75 + spreads * age


func _crest(i: int) -> float:
	return _strong[i] * high * smoothstep(0.0, 0.3, _ages[i]) * exp(-_ages[i] / fades)


## Metres over the still water.
func height_at(at: Vector3) -> float:
	var most: float = 0.0
	for i: int in _ages.size():
		if _ages[i] < 0.7 or _strong[i] < 0.05:
			continue
		var off: Vector3 = at - _places[i]
		off.y = 0.0
		if off.length_squared() > 260.0:
			continue
		var aside: float = off.dot(_sides[i])
		if absf(off.dot(_sides[i].cross(Vector3.UP))) > STEP * 0.75:
			continue
		var from_crest: float = (absf(aside) - _apart(_ages[i])) / broad
		if absf(from_crest) < 1.4:
			most = maxf(most, _crest(i) * _profile(from_crest))
	return most


static func _profile(x: float) -> float:
	return pow(cos(clampf(x / 1.4, -1.0, 1.0) * PI * 0.5), 2.0)


func _process(_delta: float) -> void:
	_mesh.clear_surfaces()
	var count: int = _places.size()
	if count < 2:
		return
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	const ACROSS: Array[float] = [-1.4, -0.7, -0.15, 0.3, 0.8, 1.4]
	const ROW: int = 6 * 2 + 3
	# In this picture they are not quite as old as after the last physics step, see Smooth.
	var late: float = (1.0 - Engine.get_physics_interpolation_fraction()) / Engine.physics_ticks_per_second
	for i: int in count:
		var up: float = _crest(i)
		var middle: float = _apart(maxf(_ages[i] - late, 0.0))
		var old: float = smoothstep(LIFE, LIFE * 0.4, _ages[i]) * smoothstep(0.0, 0.25, _strong[i])
		for side: float in [-1.0, 1.0]:
			for x: float in ACROSS:
				var h: float = up * _profile(x)
				points.append(_places[i] + _sides[i] * side * maxf(middle + x * broad, 0.0) + Vector3.UP * (h + 0.025))
				normals.append((Vector3.UP + _sides[i] * side * signf(x) * minf(absf(x), 1.0) * up * 1.3).normalized())
				var foam: float = clampf(1.0 - absf(x - 0.1) * 1.5, 0.0, 1.0) * clampf(up / 0.22, 0.0, 1.0)
				colors.append(Color(foam, 0, 0, old * (0.0 if absf(x) > 1.3 else 1.0) * clampf(up / 0.05, 0.0, 1.0)))
		var churned: float = old * exp(-_ages[i] / 2.2) * 0.95
		for x: float in [-1.0, 0.0, 1.0]:
			points.append(_places[i] + _sides[i] * x * (0.95 + 0.30 * _ages[i]) + Vector3.UP * 0.03)
			normals.append(Vector3.UP)
			colors.append(Color(1, 0, 0, churned if x == 0.0 else 0.0))
	var corners := PackedInt32Array()
	for i: int in count - 1:
		# Where nothing was drawn between a leap and the landing, nothing is joined.
		if _places[i].distance_to(_places[i + 1]) > STEP * 6.0:
			continue
		for part: Array in [[0, 6], [6, 6], [12, 3]]:
			for k: int in int(part[1]) - 1:
				var a: int = i * ROW + int(part[0]) + k
				corners.append_array(PackedInt32Array([a, a + 1, a + ROW + 1, a, a + ROW + 1, a + ROW]))
	if corners.is_empty():
		return
	var parts: Array = []
	parts.resize(Mesh.ARRAY_MAX)
	parts[Mesh.ARRAY_VERTEX] = points
	parts[Mesh.ARRAY_NORMAL] = normals
	parts[Mesh.ARRAY_COLOR] = colors
	parts[Mesh.ARRAY_INDEX] = corners
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts)
