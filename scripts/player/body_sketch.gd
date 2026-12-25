class_name BodySketch
extends RefCounted
## Collects smooth round shapes that hang on bones, for people. MeshSketch is
## for things; this one is for bodies, clothes and gear. Holds only data, so
## several people can be drawn at the same time in threads.

## What a surface is made of; shaders/figure.gdshader reads it from UV2.x.
enum Stuff {CLOTH, LEATHER, SKIN, HAIR, EYE, METAL, SLASHED, WICKER, LINEN, FUR, HAND, FELT, KNIT}


## One cross-section of a round shape.
class Ring:
	var at: Vector3
	var wide: float
	var front: float
	var back: float
	var color: Color
	## How far the cloth waves in and out here, metres.
	var folds: float = 0.0
	var turn := Basis.IDENTITY

	func _init(p_at: Vector3, p_wide: float, p_front: float, p_back: float, p_color: Color, p_folds: float = 0.0, p_turn := Basis.IDENTITY) -> void:
		at = p_at
		wide = p_wide
		front = p_front
		back = p_back
		color = p_color
		folds = p_folds
		turn = p_turn


## Bone or FigureRig.Part that moves the next shapes.
var part: int = FigureRig.Part.TORSO
var fold_count: int = 9
## Shifts the folds, so that no two sleeves are alike.
var fold_start: float = 0.0
## 2 = round; more = flatter front and back with fuller corners.
var boxy: float = 2.0
## Share of the usual number of sides and rows; townspeople need fewer.
var detail: float = 1.0
## Creases: func(point, angle, share of the way) -> metres outwards.
var creases := Callable()

var _vertices := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _uvs := PackedVector2Array()
var _stuffs := PackedVector2Array()
var _bones := PackedInt32Array()
var _weights := PackedFloat32Array()
var _indices := PackedInt32Array()


static func ring(y: float, wide: float, front: float, back: float, color: Color, folds: float = 0.0, x: float = 0.0, z: float = 0.0) -> Ring:
	return Ring.new(Vector3(x, y, z), wide, front, back, color, folds)


func sides(wanted: int) -> int:
	return maxi(int(round(wanted * detail)), 6)


## Rows between two given ones, so that the outline runs in curves.
func _smooth(rings: Array[Ring], between: int) -> Array[Ring]:
	var result: Array[Ring] = []
	for i: int in rings.size() - 1:
		var a: Ring = rings[maxi(i - 1, 0)]
		var b: Ring = rings[i]
		var c: Ring = rings[i + 1]
		var d: Ring = rings[mini(i + 2, rings.size() - 1)]
		result.append(b)
		for k: int in range(1, between):
			var t: float = float(k) / between
			result.append(Ring.new(b.at.cubic_interpolate(c.at, a.at, d.at, t), maxf(cubic_interpolate(b.wide, c.wide, a.wide, d.wide, t), 0.0002),
				maxf(cubic_interpolate(b.front, c.front, a.front, d.front, t), 0.0002), maxf(cubic_interpolate(b.back, c.back, a.back, d.back, t), 0.0002),
				b.color.lerp(c.color, t), lerpf(b.folds, c.folds, t), Basis(Quaternion(b.turn).slerp(Quaternion(c.turn), t)) if b.turn != c.turn else b.turn))
	result.append(rings[-1])
	return result


## Folds of hanging cloth: rounded outside, narrow and dark inside, uneven.
func _fold(angle: float) -> float:
	var a: float = angle + fold_start
	var warped: float = a * fold_count + 0.9 * sin(a * 2.0 + 0.7) + 0.7 * sin(a * 3.0 + 2.1)
	var main: float = absf(sin(warped * 0.5))
	return pow(main, 0.6) * (0.80 + 0.20 * sin(a * 5.0 + 1.3)) - 0.62


## Skin through cross-sections, from the first to the last.
## between: rows drawn from one given ring to the next.
func loft(rings: Array[Ring], around: int, stuff: int, capped: bool = false, between: int = 1) -> void:
	var count: int = sides(around)
	var list: Array[Ring] = _smooth(rings, maxi(int(round(between * detail)), 1)) if between > 1 else rings.duplicate()
	if capped:
		var first: Ring = list[0]
		var last: Ring = list[-1]
		list.push_front(Ring.new(first.at, 0.0001, 0.0001, 0.0001, first.color, 0.0, first.turn))
		list.push_back(Ring.new(last.at, 0.0001, 0.0001, 0.0001, last.color, 0.0, last.turn))
	var rows: Array[PackedVector3Array] = []
	var tints: Array[PackedColorArray] = []
	var circle := PackedVector2Array()
	var waves := PackedFloat32Array()
	for i: int in count:
		var angle: float = TAU * i / count
		var way := Vector2(sin(angle), cos(angle))
		if boxy > 2.0:
			way /= pow(pow(absf(way.x), boxy) + pow(absf(way.y), boxy), 1.0 / boxy)
		circle.append(way)
		waves.append(_fold(angle))
	for y: int in list.size():
		var r: Ring = list[y]
		var row := PackedVector3Array()
		var shades := PackedColorArray()
		var share: float = float(y) / maxi(list.size() - 1, 1)
		for i: int in count:
			var way: Vector2 = circle[i]
			var p := Vector3(way.x * r.wide, 0.0, way.y * (r.back if way.y > 0.0 else r.front))
			var out: float = r.folds * waves[i]
			if creases.is_valid():
				out += creases.call(r.at + r.turn * p, TAU * i / count, share)
			if out != 0.0:
				p += Vector3(way.x, 0.0, way.y) * out
			row.append(r.at + r.turn * p)
			# Hollows get less light.
			shades.append(r.color * clampf(1.0 + out * 26.0, 0.45, 1.18) if out != 0.0 else r.color)
		row.append(row[0])
		shades.append(shades[0])
		rows.append(row)
		tints.append(shades)
	surface(rows, tints, stuff, true)


## Where cloth gathers in small folds, 0-1: elbow, wrist, knee, ankle, waist, armpit.
func _wrinkled(p: Vector3) -> float:
	match part:
		FigureRig.Part.ARM:
			return clampf(exp(-pow((p.y - 1.150) / 0.085, 2.0)) + 0.8 * exp(-pow((p.y - 0.945) / 0.045, 2.0)) + 0.15, 0.0, 1.0)
		FigureRig.Part.LEG:
			return clampf(0.8 * exp(-pow((p.y - 0.480) / 0.070, 2.0)) + 0.8 * exp(-pow((p.y - 0.150) / 0.055, 2.0)) + 0.7 * smoothstep(0.76, 0.90, p.y), 0.0, 1.0)
		FigureRig.Part.TORSO:
			return clampf(0.9 * exp(-pow((p.y - 1.095) / 0.060, 2.0)) + 0.7 * exp(-pow((p.y - 1.340) / 0.080, 2.0)) * smoothstep(0.08, 0.15, absf(p.x)) + 0.12, 0.0, 1.0)
	return 0.0


## Any grid of points: rows from bottom to top, points counter-clockwise seen from above.
func surface(rows: Array[PackedVector3Array], tints: Array[PackedColorArray], stuff: int, closed: bool, uv_size := Vector2.ZERO) -> void:
	var count: int = rows[0].size()
	var height: int = rows.size()
	var base: int = _vertices.size()
	var middle: PackedVector3Array = rows[height >> 1]
	var around: float = 0.0
	for i: int in count - 1:
		around += middle[i].distance_to(middle[i + 1])
	var along: float = 0.0
	var woven: bool = stuff in [Stuff.CLOTH, Stuff.LINEN, Stuff.SLASHED]
	for y: int in height:
		var row: PackedVector3Array = rows[y]
		var below: PackedVector3Array = rows[maxi(y - 1, 0)]
		var above: PackedVector3Array = rows[mini(y + 1, height - 1)]
		if y > 0:
			along += below[count >> 2].distance_to(row[count >> 2])
		for i: int in count:
			var before: int = i - 1 if i > 0 else (count - 2 if closed else 0)
			var after: int = i + 1 if i < count - 1 else (1 if closed else count - 1)
			var across: Vector3 = row[after] - row[before]
			if across.length_squared() < 0.0000001:  # the tip of a cap
				var other: PackedVector3Array = above if y < height >> 1 else below
				across = other[after] - other[before]
			var n: Vector3 = across.cross(above[i] - below[i])
			if n.length_squared() < 0.000000000001:
				n = row[i] - below[i] if y > 0 else row[i] - above[i]
			_vertices.append(row[i])
			_normals.append(n.normalized())
			_colors.append(tints[y][i])
			_uvs.append(Vector2(around * i / (count - 1), along) if uv_size == Vector2.ZERO else Vector2(float(i) / (count - 1), float(y) / (height - 1)) * uv_size)
			_stuffs.append(Vector2(stuff, 1.0 + (_wrinkled(row[i]) if woven else 0.0)))
			FigureRig.hold(part, row[i], _bones, _weights)
	for y: int in height - 1:
		for i: int in count - 1:
			var a: int = base + y * count + i
			var b: int = a + count
			_indices.append_array([a, b, a + 1, a + 1, b, b + 1])


## Round stick, bent through all points. flat: depth as a share of the width.
func rope(path: Array[Vector3], radii: Array[float], around: int, stuff: int, color: Color, flat: float = 1.0, between: int = 1) -> void:
	var rings: Array[Ring] = []
	for i: int in path.size():
		var way: Vector3 = (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		var z: Vector3 = Vector3.BACK if absf(way.z) < 0.85 else Vector3.UP
		var x: Vector3 = way.cross(z).normalized()
		rings.append(Ring.new(path[i], radii[i], radii[i] * flat, radii[i] * flat, color, 0.0, Basis(x, way, x.cross(way))))
	loft(rings, around, stuff, true, between)


func ball(at: Vector3, size: Vector3, around: int, stuff: int, color: Color) -> void:
	var rings: Array[Ring] = []
	var rows: int = maxi(sides(around) >> 1, 3)
	for i: int in rows + 1:
		var angle: float = PI * (float(i) / rows - 0.5)
		var r: float = maxf(cos(angle), 0.001)
		rings.append(Ring.new(at + Vector3.UP * sin(angle) * size.y, size.x * r, size.z * r, size.z * r, color))
	loft(rings, around, stuff)


## Adds a finished hand from assets/people. mirror: made for the right side,
## wanted on the left.
func hand(shape: Dictionary, color: Color, mirror: bool, at := Transform3D.IDENTITY) -> void:
	var base: int = _vertices.size()
	var from: PackedVector3Array = shape.points
	var normals: PackedVector3Array = shape.normals
	var holds: PackedFloat32Array = shape.holds
	var flip := Vector3(-1, 1, 1) if mirror else Vector3.ONE
	var bone: int = FigureRig.HAND_L if mirror else FigureRig.HAND_R
	for i: int in from.size():
		_vertices.append((at * from[i]) * flip)
		_normals.append((at.basis * normals[i]) * flip)
		_colors.append(color)
		_stuffs.append(Vector2(Stuff.HAND, 1.0))
		for k: int in 4:
			_bones.append(bone + k)
			_weights.append(holds[i * 4 + k])
	_uvs.append_array(shape.uvs)
	var order: PackedInt32Array = shape.order
	for i: int in range(0, order.size(), 3):
		_indices.append(base + order[i])
		_indices.append(base + order[i + (2 if mirror else 1)])
		_indices.append(base + order[i + (1 if mirror else 2)])


func triangles() -> int:
	return floori(_indices.size() / 3.0)


func points() -> PackedVector3Array:
	return _vertices


## The mesh, with simpler versions for a distance.
func commit(with_lods: bool) -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vertices
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_TEX_UV] = _uvs
	arrays[Mesh.ARRAY_TEX_UV2] = _stuffs
	arrays[Mesh.ARRAY_BONES] = _bones
	arrays[Mesh.ARRAY_WEIGHTS] = _weights
	arrays[Mesh.ARRAY_INDEX] = _indices
	if with_lods:
		var maker := ImporterMesh.new()
		maker.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
		maker.generate_lods(60.0, 25.0, [])
		return maker.get_mesh()
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
