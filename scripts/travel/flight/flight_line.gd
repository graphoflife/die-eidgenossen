class_name FlightLine
extends MeshInstance3D
## The way of a journey, drawn on the land like a fine thread with a bright
## head. Always about as thick on the screen, however far away it is.

const SHADER: Shader = preload("res://shaders/flight_line.gdshader")
const LIFT: float = 18.0   ## metres above the ground

## The points on the land and the share of the way at each of them.
var points := PackedVector3Array()
var shares := PackedFloat32Array()
var length: float = 0.0

var _material := ShaderMaterial.new()


## line in Swiss coordinates; zero = where x = 0, z = 0 lies. Allowed in any thread.
func lay(land: SwissLand, line: PackedVector2Array, zero: Vector2) -> void:
	points.clear()
	shares.clear()
	for at: Vector2 in line:
		points.append(Vector3(at.x - zero.x, land.height_at(at.x, at.y) - TrueShape.SEA_LEVEL_OF_ZERO + LIFT, zero.y - at.y))
	# Between two points the thread is straight: both rise until it clears the ridge between them.
	for i: int in range(1, line.size()):
		var under: float = 0.0
		for share: float in [0.33, 0.67]:
			var at: Vector2 = line[i - 1].lerp(line[i], share)
			under = maxf(under, land.height_at(at.x, at.y) - TrueShape.SEA_LEVEL_OF_ZERO + LIFT - lerpf(points[i - 1].y, points[i].y, share))
		points[i - 1].y += under
		points[i].y += under
	length = WayFinder.length_of(line)
	var gone: float = 0.0
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	var places := PackedVector3Array()
	var ways := PackedVector3Array()
	var marks := PackedVector2Array()
	var order := PackedInt32Array()
	for i: int in points.size():
		if i > 0:
			gone += line[i].distance_to(line[i - 1])
		shares.append(gone / maxf(length, 1.0))
		var ahead: Vector3 = (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		for side: float in [-1.0, 1.0]:
			places.append(points[i])
			ways.append(ahead)
			marks.append(Vector2(gone, side))
		if i > 0:
			var k: int = i * 2
			order.append_array([k - 2, k - 1, k, k - 1, k + 1, k])
	arrays[Mesh.ARRAY_VERTEX] = places
	arrays[Mesh.ARRAY_NORMAL] = ways
	arrays[Mesh.ARRAY_TEX_UV] = marks
	arrays[Mesh.ARRAY_INDEX] = order
	var ribbon := ArrayMesh.new()
	ribbon.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh = ribbon
	_material.shader = SHADER
	_material.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	_material.render_priority = 20
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 16000.0


## The same way, laid once more over better heights.
func take_over(other: FlightLine) -> void:
	points = other.points
	shares = other.shares
	length = other.length
	mesh = other.mesh


func grow_to(share: float, strength: float) -> void:
	_material.set_shader_parameter(&"grown", share * length)
	_material.set_shader_parameter(&"strength", strength)
	visible = strength > 0.001


func point_at(share: float) -> Vector3:
	var i: int = clampi(shares.bsearch(share), 1, shares.size() - 1)
	return points[i - 1].lerp(points[i], clampf(inverse_lerp(shares[i - 1], shares[i], share), 0.0, 1.0))
