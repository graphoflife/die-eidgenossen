class_name RoofSnow
extends MeshInstance3D
## Snow that lies on roofs, with a round edge and icicles. The mesh always
## exists; roof_snow.gdshader lifts it as high as the weather says, and
## without snow it is not drawn at all.

const LOOK_EVERY: float = 0.6
## Icicles hang from the edge every so many metres.
const ICICLE_GAP: float = 0.42
const EDGE: float = 0.30

static var _material: ShaderMaterial
## Parts of a place may be built on several cores at once.
static var _lock := Mutex.new()

var _wait: float = 0.0


static func add_to(parent: Node3D, sketch: MeshSketch, at: Vector3, reach: float = 0.0) -> void:
	if sketch.is_empty():
		return
	var snow := RoofSnow.new()
	snow.mesh = sketch.commit()
	snow.material_override = _shared_material()
	snow.position = at
	snow.visibility_range_end = reach
	# The shader lifts the points out of the box of the mesh.
	snow.extra_cull_margin = 1.0
	snow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	snow.visible = false
	parent.add_child(snow)


static func _shared_material() -> ShaderMaterial:
	_lock.lock()
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = preload("res://shaders/roof_snow.gdshader")
		_material.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	var found: ShaderMaterial = _material
	_lock.unlock()
	return found


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = LOOK_EVERY
		visible = Weather.snow_cover_at(global_position.y + 6.0) > 0.03


func _exit_tree() -> void:
	_material = null


## Snow on one piece of a slope. a, b = its lower edge, c, d = the upper edge
## above b and a. The flags tell which edges are free: eaves, the end at a and
## d, the end at b and c. bent = belongs to a house whose walls bulge.
static func patch(sketch: MeshSketch, a: Vector3, b: Vector3, c: Vector3, d: Vector3, eaves: bool, end_a: bool, end_b: bool, bent: bool = false) -> void:
	var wide: float = maxf(a.distance_to(b), 0.1)
	var tall: float = maxf((a + b).distance_to(c + d) * 0.5, 0.1)
	# Each line: place, height of the snow, how far it bulges over the edge.
	var columns := PackedVector3Array()
	var rows := PackedVector3Array()
	var side: float = minf(EDGE / wide, 0.4)
	var foot: float = minf(EDGE * 1.3 / tall, 0.4)
	if end_a:
		columns.append_array([Vector3(0, 0, 0), Vector3(0, 0.42, 1.0), Vector3(0, 0.84, 0.5), Vector3(side, 1, 0)])
	else:
		columns.append(Vector3(0, 1, 0))
	if end_b:
		columns.append_array([Vector3(1.0 - side, 1, 0), Vector3(1, 0.84, 0.5), Vector3(1, 0.42, 1.0), Vector3(1, 0, 0)])
	else:
		columns.append(Vector3(1, 1, 0))
	if eaves:
		rows.append_array([Vector3(0, -0.12, 0.1), Vector3(0, 0.36, 1.2), Vector3(0, 0.80, 0.65), Vector3(foot, 1, 0)])
	else:
		rows.append(Vector3(0, 1, 0))
	rows.append(Vector3(1, 1, 0))
	var along: Vector3 = (b - a).normalized()
	var down := Vector3(a.x - d.x, 0, a.z - d.z).normalized()
	var n: Vector3 = (b - a).cross(d - a).normalized()
	if n.y < 0.0:
		n = -n
	var turned: bool = (c - a).cross(b - a).dot(n) < 0.0
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var lifts := PackedVector2Array()
	var ways := PackedVector2Array()
	for row: Vector3 in rows:
		for i: int in columns.size():
			var column: Vector3 = columns[i]
			var out: Vector3 = down * row.z + along * column.z * (-1.0 if column.x < 0.5 else 1.0)
			points.append(a.lerp(b, column.x).lerp(d.lerp(c, column.x), row.x))
			normals.append((n * (0.15 + row.y * column.y) + out * 0.9).normalized())
			var far: float = Vector2(out.x, out.z).length()
			lifts.append(Vector2(row.y * column.y if row.y > 0.0 else row.y, minf(far, 1.3)))
			ways.append(Vector2(out.x, out.z) / maxf(far, 0.001))
	sketch.sheet_of_points(points, normals, ways, lifts, columns.size(), turned, Color(0, 1, 0) if bent else Color.BLACK)
	if eaves:
		_icicles(sketch, a, b, bent)


static func _icicles(sketch: MeshSketch, a: Vector3, b: Vector3, bent: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(absf(a.x * 731.0 + a.z * 397.0 + a.y * 91.0) * 10.0)
	for i: int in int(a.distance_to(b) / ICICLE_GAP):
		if rng.randf() < 0.35:
			continue
		var foot: Vector3 = a.lerp(b, rng.randf()) - Vector3.UP * 0.10
		var long: float = 0.10 + 0.55 * pow(rng.randf(), 2.2)
		var thick: float = 0.012 + long * 0.03
		var points := PackedVector3Array()
		var normals := PackedVector3Array()
		var lifts := PackedVector2Array()
		var ways := PackedVector2Array()
		for k: int in 5:
			var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 4.0)
			points.append(foot)
			normals.append(way)
			ways.append(Vector2(way.x, way.z))
			lifts.append(Vector2(0.0, thick * 10.0))
		for k: int in 5:
			points.append(foot)
			normals.append(normals[k])
			ways.append(Vector2.ZERO)
			lifts.append(Vector2(-long * 4.0, 0.0))
		sketch.sheet_of_points(points, normals, ways, lifts, 5, false, Color(1, 1, 0) if bent else Color(1, 0, 0))


## A whole slope with free edges all around, for other buildings.
static func slope(sketch: MeshSketch, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var parts: int = maxi(ceili(a.distance_to(b) / 3.0), 1)
	for i: int in parts:
		var s: float = float(i) / parts
		var t: float = float(i + 1) / parts
		patch(sketch, a.lerp(b, s), a.lerp(b, t), d.lerp(c, t), d.lerp(c, s), true, i == 0, i == parts - 1)
