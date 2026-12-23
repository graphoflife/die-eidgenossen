class_name CleftHollow
extends Node3D
## A real hollow in a WorkRock: cuts its mouth out of the skin, and builds the
## rough walls and what grows on them behind it. Its own space: +y looks out
## of the rock, x along the cleft.

## Half length and half height of the mouth, and how deep it goes, metres.
const MOUTH := Vector2(0.43, 0.215)
const DEEP: float = 0.62
const AROUND: int = 56
## Width and depth of the walls from the mouth to the back; it widens inside.
const PROFILE: Array[Vector2] = [Vector2(1.03, 0.0), Vector2(0.98, 0.07), Vector2(1.06, 0.17), Vector2(1.17, 0.29), Vector2(1.22, 0.43), Vector2(1.15, 0.58), Vector2(0.97, 0.73), Vector2(0.72, 0.86), Vector2(0.42, 0.95), Vector2(0.18, 0.99), Vector2(0.0, 1.0)]
const DRUSE: int = 190

var _chance := RandomNumberGenerator.new()
## Turns on the wall where most of the crust sits, radians.
var _gather: Array[float] = [4.4, 5.2, 3.5, 0.75, 1.8, 2.6, 5.8]
var _rough := FastNoiseLite.new()
var _outline := PackedVector2Array()
## Height of the skin at each point of the outline.
var _rim := PackedFloat32Array()
var _rings: Array[PackedVector3Array] = []


func _init(frame: Transform3D, seed_number: int) -> void:
	transform = frame
	_chance.seed = seed_number
	_rough.seed = seed_number
	_rough.frequency = 1.0
	_rough.fractal_octaves = 3
	for i: int in AROUND:
		var turn: float = TAU * i / AROUND
		# Pointed at both ends, as clefts are, with broken edges.
		var lens: float = pow(absf(sin(turn)), 1.25) * signf(sin(turn))
		var rough: float = 1.0 + 0.16 * _rough.get_noise_2d(cos(turn) * 2.2, sin(turn) * 2.2) + _chance.randf_range(-0.035, 0.035)
		_outline.append(Vector2(cos(turn) * MOUTH.x, lens * MOUTH.y + 0.03 * sin(turn * 2.0 + 1.0)) * rough)
	_rim.resize(AROUND)
	_rim.fill(-1000.0)


## The mesh of the skin (space of the rock) without the mouth.
func cut(skin: ArrayMesh) -> ArrayMesh:
	var arrays: Array = skin.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(points.size()))
	var into: Transform3D = transform.affine_inverse()
	var lines := SurfaceTool.new()
	lines.begin(Mesh.PRIMITIVE_TRIANGLES)
	var area := Rect2(-MOUTH * 1.3, MOUTH * 2.6)
	for i: int in range(0, order.size(), 3):
		var p: Array[Vector3] = []
		var n: Array[Vector3] = []
		for k: int in 3:
			p.append(into * points[order[i + k]])
			n.append(normals[order[i + k]])
		var flat := PackedVector2Array([Vector2(p[0].x, p[0].z), Vector2(p[1].x, p[1].z), Vector2(p[2].x, p[2].z)])
		var bounds := Rect2(flat[0], Vector2.ZERO).expand(flat[1]).expand(flat[2])
		var twice: float = (flat[1] - flat[0]).cross(flat[2] - flat[0])
		if not bounds.intersects(area) or (p[0].y + p[1].y + p[2].y) / 3.0 < -0.45 or absf(twice) < 0.00001:
			for k: int in 3:
				lines.set_normal(n[k])
				lines.add_vertex(points[order[i + k]])
			continue
		for k: int in AROUND:
			var share: Vector3 = _shares(flat, twice, _outline[k])
			if minf(share.x, minf(share.y, share.z)) > -0.001:
				_rim[k] = maxf(_rim[k], p[0].y * share.x + p[1].y * share.y + p[2].y * share.z)
		for piece: PackedVector2Array in Geometry2D.clip_polygons(flat, _outline):
			var parts: PackedInt32Array = Geometry2D.triangulate_polygon(piece)
			for t: int in range(0, parts.size(), 3):
				var corners: Array[Vector2] = [piece[parts[t]], piece[parts[t + 1]], piece[parts[t + 2]]]
				if (corners[1] - corners[0]).cross(corners[2] - corners[0]) * twice < 0.0:
					corners.reverse()
				for corner: Vector2 in corners:
					var share: Vector3 = _shares(flat, twice, corner)
					lines.set_normal((n[0] * share.x + n[1] * share.y + n[2] * share.z).normalized())
					lines.add_vertex(transform * (p[0] * share.x + p[1] * share.y + p[2] * share.z))
	return lines.commit()


static func _shares(flat: PackedVector2Array, twice: float, at: Vector2) -> Vector3:
	var b: float = (at - flat[0]).cross(flat[2] - flat[0]) / twice
	var c: float = (flat[1] - flat[0]).cross(at - flat[0]) / twice
	return Vector3(1.0 - b - c, b, c)


## Walls, crust and small crystals. Call it after cut(). out = to the light, in the world.
func build(look: ShaderMaterial, noise: Texture2D, patterns: Texture2DArray) -> void:
	_lay_rings()
	var walls := MeshInstance3D.new()
	walls.mesh = _walls()
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/cleft.gdshader")
	paint.set_shader_parameter(&"noise_tex", noise)
	paint.set_shader_parameter(&"pattern_tex", patterns)
	walls.material_override = paint
	add_child(walls)
	_grow_druse(look)


func _lay_rings() -> void:
	for r: int in PROFILE.size():
		var ring := PackedVector3Array()
		for i: int in AROUND:
			var at: Vector2 = _outline[i] * PROFILE[r].x
			var deep: float = DEEP * PROFILE[r].y
			var p := Vector3(at.x, _rim[i] * maxf(1.0 - deep * 3.0, 0.0) - deep - (0.012 if r == 0 else 0.0), at.y)
			if r > 1 and r < PROFILE.size() - 1:
				# Lumps and ledges that hang together.
				var lump: float = _rough.get_noise_3dv(p * 5.5)
				p += Vector3(p.x, 0, p.z).normalized() * 0.13 * lump + Vector3.UP * 0.16 * _rough.get_noise_3dv(p * 4.0 + Vector3.ONE * 9.0)
				p.y = minf(p.y, -0.05)
			ring.append(p)
		_rings.append(ring)


## Light that comes in through the mouth: less with the depth, more on what faces it.
static func light_at(p: Vector3, n: Vector3) -> float:
	return clampf(exp(p.y * 4.2) * (0.60 + 0.40 * n.y) * (1.0 - 0.35 * clampf(p.length() - 0.3, 0.0, 1.0)) + 0.02, 0.03, 1.0)


func _walls() -> ArrayMesh:
	var lines := SurfaceTool.new()
	lines.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r: int in _rings.size():
		for i: int in AROUND + 1:
			var p: Vector3 = _rings[r][i % AROUND]
			var beside: Vector3 = _rings[r][(i + 1) % AROUND] - _rings[r][(i + AROUND - 1) % AROUND]
			var inward: Vector3 = _rings[mini(r + 1, _rings.size() - 1)][i % AROUND] - _rings[maxi(r - 1, 0)][i % AROUND]
			var n: Vector3 = beside.cross(inward).normalized() if beside.length() > 0.001 else Vector3.UP
			if n.dot(Vector3(-p.x, 0.12, -p.z)) < 0.0:
				n = -n
			lines.set_normal(n)
			lines.set_color(Color(light_at(p, n), clampf(-p.y * 1.7 - 0.05, 0.0, 0.75), 0.0))
			lines.add_vertex(p)
	for r: int in _rings.size() - 1:
		for i: int in AROUND:
			var a: int = r * (AROUND + 1) + i
			for k: int in [a, a + 1, a + AROUND + 1, a + 1, a + AROUND + 2, a + AROUND + 1]:
				lines.add_index(k)
	return lines.commit()


## A place on the wall: [point, direction into the hollow]. deep: 0 mouth, 1 back.
func wall_at(turn: float, deep: float) -> Array[Vector3]:
	var r: float = deep * (_rings.size() - 1)
	var row: int = mini(int(r), _rings.size() - 2)
	var i: int = int(fposmod(turn / TAU, 1.0) * AROUND)
	var p: Vector3 = _rings[row][i].lerp(_rings[row + 1][i], r - row)
	var to_middle: Vector3 = (Vector3(p.x * 0.35, -DEEP * 0.42, 0.0) - p).normalized()
	return [p, (to_middle + Vector3.UP * 0.12).normalized()]


func _grow_druse(look: ShaderMaterial) -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = false
	many.mesh = Quartz.mesh(2)
	many.instance_count = DRUSE
	for i: int in DRUSE:
		var spot: Array[Vector3] = wall_at(_chance.randfn(_gather[i % _gather.size()], 0.32), _chance.randf_range(0.25, 0.80))
		var lean: Vector3 = (spot[1] + Vector3(_chance.randfn(), _chance.randfn(), _chance.randfn()) * 0.28).normalized()
		var size: float = 0.005 + 0.016 * pow(_chance.randf(), 2.5)
		many.set_instance_transform(i, Skill.pointing(spot[0] - lean * size, lean, Vector3.FORWARD) * Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3.ZERO))
	var crust := MultiMeshInstance3D.new()
	crust.multimesh = many
	crust.material_override = look
	crust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(crust)
