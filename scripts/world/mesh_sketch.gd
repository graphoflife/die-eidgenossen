class_name MeshSketch
extends RefCounted
## Collects coloured triangles and turns them into a mesh.

const ALL_FACES: int = 63
const NO_BACK: int = 63 - 16      ## box without the face towards local -z
const NO_BACK_NO_TOP: int = 63 - 16 - 8
const FRONT_ONLY: int = 32        ## only the face towards local +z
const FRONT_AND_SIDES: int = 32 + 3
const FROM_BELOW: int = 48 + 4 + 3    ## a beam along local x under a ceiling
## Corners of a box: bit 0 = +x, bit 1 = +y, bit 2 = +z. Four for each face, in
## the order -x, +x, -y, +y, -z, +z, clockwise seen from outside.
const FACES: Array[int] = [0, 2, 6, 4, 1, 5, 7, 3, 0, 4, 5, 1, 2, 3, 7, 6, 0, 1, 3, 2, 4, 6, 7, 5]

## Ready-made corners, normals and pattern signs, so that a box costs few steps:
## one entry for every choice of faces, or [axis * 8 + turned * 4 + sides].
static var _box_corners: Array[PackedVector3Array] = []
static var _box_normals: Array[PackedVector3Array] = []
static var _box_signs: Array[PackedVector2Array] = []

## Direction of the wood grain for the next triangles; zero = level.
var grain := Vector3.ZERO
## What the next free triangles belong to: 9 = a larger wall, 10 = plaster however dark, 8 = one stone.
var piece: float = 9.0
## Things that reach farther than `piece` from the origin: else the shader takes them for the dark edge of a stone.
var wraps: bool = false

var _vertices := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _uvs := PackedVector2Array()
var _sizes := PackedVector2Array()
var _tangents := PackedFloat32Array()
var _indices := PackedInt32Array()
## Marks for building.gdshader hold for all vertices from their first one on.
var _mark_starts := PackedInt32Array()
var _dark_marks := PackedInt32Array()
var _house_marks := PackedInt32Array()
var _street: float = 0.0
var _house_mark: int = 0
var _bent: bool = false


static func _static_init() -> void:
	for faces: int in 64:
		var corners := PackedVector3Array()
		var normals := PackedVector3Array()
		for face: int in 6:
			if faces & (1 << face):
				var n := Vector3.ZERO
				n[face >> 1] = 1.0 if face & 1 else -1.0
				for i: int in 4:
					corners.append(_corner(face, i))
					normals.append(n)
		_box_corners.append(corners)
		_box_normals.append(normals)
	for axis: int in 3:
		for turned: int in 2:
			var along := Vector3.ZERO
			along[(axis + 1 + turned) % 3] = 1.0
			for sides: int in 4:
				var signs := PackedVector2Array()
				for positive: int in 2:
					if sides & (1 << positive):
						var n := Vector3.ZERO
						n[axis] = positive * 2.0 - 1.0
						for i: int in 4:
							var corner: Vector3 = _corner(axis * 2 + positive, i)
							signs.append(Vector2(corner.dot(along), corner.dot(n.cross(along))))
				_box_signs.append(signs)


static func _corner(face: int, i: int) -> Vector3:
	var bits: int = FACES[face * 4 + i]
	return Vector3((bits & 1) * 2 - 1, (bits >> 1 & 1) * 2 - 1, (bits >> 2 & 1) * 2 - 1)


func is_empty() -> bool:
	return _vertices.is_empty()


## Does the shader know street and house of what is drawn now?
func is_marked() -> bool:
	return _house_mark != 0


func is_bent() -> bool:
	return _bent


## From here on: the height of the street and a random number of the house.
## bent = old walls that bulge and lean a little, see bent_by().
func begin_house(street: float, luck: float, bent: bool = false) -> void:
	var bytes := PackedByteArray([0, 0, 0, 0])
	bytes.encode_half(0, street)
	bytes.encode_half(2, (3.0 if bent else 1.0) + luck * 0.99)
	_house_mark = bytes.decode_s32(0)
	_bent = bent
	_street = street
	set_gloom(0.0)


## How far the shader moves a point of a bent house: the same sum of waves as
## in building.gdshader. Neighbours move together, so nothing opens.
static func bent_by(world: Vector3, up: float) -> Vector3:
	var share: float = 0.25 + 0.75 * smoothstep(0.3, 5.0, up)
	return Vector3(sin(world.z * 0.74 + world.y * 0.62 + 1.0) + 0.45 * sin(world.z * 1.31 - world.y * 0.83 + 2.0),
			0.8 * sin(world.x * 0.52 + world.z * 0.47 + 0.6) * smoothstep(0.3, 3.0, up),
			sin(world.x * 0.68 - world.y * 0.57 + 3.0) + 0.45 * sin(world.x * 1.24 + world.y * 0.91)) * 0.052 * share


## Darkness in corners the sky does not reach, from `low` at height `from` to
## `high` at height `to`; one value = the same everywhere.
func set_gloom(low: float, high: float = -1.0, from: float = 0.0, to: float = 1.0) -> void:
	if _house_mark == 0:
		return
	if high < 0.0:
		high = low
	var a: int = clampi(int((from - _street) * 10.0), 0, 254)
	var b: int = clampi(int((to - _street) * 10.0), a + 1, 255)
	_mark_starts.append(_vertices.size())
	_dark_marks.append(int(low * 255.0) | int(high * 255.0) << 8 | a << 16 | b << 24)
	_house_marks.append(_house_mark)


func triangle(a: Vector3, b: Vector3, c: Vector3, normals: Array[Vector3], colors: Array[Color]) -> void:
	var first: int = _vertices.size()
	_vertices.append_array(PackedVector3Array([a, b, c]))
	_normals.append_array(normals)
	_colors.append_array(colors)
	_add_flat_surface([a, b, c], (c - a).cross(b - a).normalized())
	_indices.append_array(PackedInt32Array([first, first + 1, first + 2]))


## Pattern coordinates that run on over neighbouring pieces of one wall.
func _add_flat_surface(points: Array[Vector3], n: Vector3) -> void:
	var along: Vector3 = grain if grain != Vector3.ZERO else Vector3.UP.cross(n)
	if absf(along.normalized().dot(n)) > 0.99:
		along = Vector3.UP.cross(n)
	along = along.normalized() if along.length() > 0.01 else Vector3.RIGHT
	var across: Vector3 = n.cross(along)
	var from := Vector2.ZERO
	if wraps:
		from = (Vector2(points[0].dot(along), points[0].dot(across)) / piece).round() * piece
	for point: Vector3 in points:
		_uvs.append(Vector2(point.dot(along), point.dot(across)) - from)
		_sizes.append(Vector2(piece, piece))
		_tangents.append_array(PackedFloat32Array([along.x, along.y, along.z, 1.0]))


## Triangle that shows a cut-out piece of a pattern, for boughs and leaves.
func patch(points: Array[Vector3], uvs: Array[Vector2], normals: Array[Vector3], colors: Array[Color], kind: float) -> void:
	var first: int = _vertices.size()
	_vertices.append_array(points)
	_normals.append_array(normals)
	_colors.append_array(colors)
	_uvs.append_array(uvs)
	for i: int in 3:
		_sizes.append(Vector2(kind, 0.0))
		_tangents.append_array([1.0, 0.0, 0.0, 1.0])
		_indices.append(first + i)


## Flat-shaded quad, corners in clockwise order seen from outside.
func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	var n: Vector3 = (c - a).cross(b - a).normalized()
	var first: int = _vertices.size()
	_vertices.append_array(PackedVector3Array([a, b, c, d]))
	_normals.append_array(PackedVector3Array([n, n, n, n]))
	_colors.append_array(PackedColorArray([color, color, color, color]))
	_add_flat_surface([a, b, c, d], n)
	_indices.append_array(PackedInt32Array([first, first + 1, first + 2, first, first + 2, first + 3]))


## Roof tile at the eaves, drawn in one go because a town has very many: top,
## lower end and underside. side = half its width, `down` = its thickness.
func eave_tile(back: Vector3, edge: Vector3, tip: Vector3, side: Vector3, down: Vector3, color: Color) -> void:
	var out: Vector3 = (tip - back).normalized()
	var up: Vector3 = -down.normalized()
	var along: Vector3 = side.normalized()
	var a: Vector3 = back - side
	var b: Vector3 = tip - side
	var c: Vector3 = tip + side
	var d: Vector3 = back + side
	var first: int = _vertices.size()
	_vertices.append_array(PackedVector3Array([a, b, c, d, b, c, c + down, b + down, edge - side + down, edge + side + down]))
	_normals.append_array(PackedVector3Array([up, up, up, up, out, out, out, out, -up, -up]))
	var front: Color = color * 0.7
	var below: Color = color * 0.5
	front.a = color.a
	below.a = color.a
	_colors.append_array(PackedColorArray([color, color, color, color, front, front, front, front, below, below]))
	var x: float = tip.dot(along)
	var y: float = tip.dot(out)
	var half: float = side.length()
	var long: float = back.distance_to(tip)
	var near := Vector2(x - half, y)
	var far := Vector2(x + half, y)
	_uvs.append_array(PackedVector2Array([Vector2(x - half, y - long), near, far, Vector2(x + half, y - long), near, far, far, near, near, far]))
	var size := Vector2(piece, piece)
	_sizes.append_array(PackedVector2Array([size, size, size, size, size, size, size, size, size, size]))
	var t: Vector3 = along
	_tangents.append_array(PackedFloat32Array([t.x, t.y, t.z, 1.0, t.x, t.y, t.z, 1.0, t.x, t.y, t.z, 1.0, t.x, t.y, t.z, 1.0, t.x, t.y, t.z, 1.0,
			t.x, t.y, t.z, 1.0, t.x, t.y, t.z, 1.0, t.x, t.y, t.z, 1.0, t.x, t.y, t.z, 1.0, t.x, t.y, t.z, 1.0]))
	var order: PackedInt32Array = [0, 1, 2, 0, 2, 3, 4, 7, 6, 4, 6, 5, 8, 9, 6, 8, 6, 7]
	# Clockwise seen from outside, on both slopes of a roof.
	var turned: bool = (c - a).cross(b - a).dot(up) < 0.0
	for i: int in range(0, 18, 3):
		_indices.append(first + order[i])
		_indices.append(first + order[i + (2 if turned else 1)])
		_indices.append(first + order[i + (1 if turned else 2)])


## Tapered round stick from one point to another.
## capped = its ends are closed.
func stick(from: Vector3, to: Vector3, radius_from: float, radius_to: float, sides: int, color: Color, capped: bool = false) -> void:
	if capped:
		var way: Vector3 = (to - from).normalized()
		disc(to, way, radius_to, sides, color)
		disc(from, -way, radius_from, sides, color)
	var axis: Vector3 = (to - from).normalized()
	var side: Vector3 = axis.cross(Vector3.RIGHT if absf(axis.x) < 0.8 else Vector3.UP).normalized()
	var other: Vector3 = axis.cross(side)
	var start: float = from.dot(axis)
	var end: float = to.dot(axis)
	var girth: float = TAU * (radius_from + radius_to) * 0.5
	var first: int = _vertices.size()
	var tangent := PackedFloat32Array([axis.x, axis.y, axis.z, 1.0, axis.x, axis.y, axis.z, 1.0])
	for i: int in sides + 1:
		var angle: float = TAU * i / sides
		var n: Vector3 = side * cos(angle) + other * sin(angle)
		var around: float = girth * i / sides
		_vertices.append(from + n * radius_from)
		_vertices.append(to + n * radius_to)
		_normals.append(n)
		_normals.append(n)
		_colors.append(color)
		_colors.append(color)
		_uvs.append(Vector2(start, around))
		_uvs.append(Vector2(end, around))
		_sizes.append(Vector2(9, 9))
		_sizes.append(Vector2(9, 9))
		_tangents.append_array(tangent)
		if i < sides:
			var k: int = first + i * 2
			_indices.append_array(PackedInt32Array([k, k + 3, k + 2, k, k + 1, k + 3]))


## Cut log with pale end faces.
func cut_log(from: Vector3, to: Vector3, radius: float, bark: Color, wood: Color, sides: int = 6) -> void:
	stick(from, to, radius, radius, sides, bark)
	var axis: Vector3 = (to - from).normalized()
	disc(to, axis, radius, sides, wood)
	disc(from, -axis, radius, sides, wood)


## Flat round face, such as the end of a log.
func disc(middle: Vector3, out: Vector3, radius: float, sides: int, color: Color) -> void:
	var side: Vector3 = out.cross(Vector3.RIGHT if absf(out.x) < 0.8 else Vector3.UP).normalized()
	var other: Vector3 = out.cross(side)
	var first: int = _vertices.size()
	for i: int in sides:
		var angle: float = TAU * i / sides
		var flat := Vector2(cos(angle), sin(angle)) * radius
		_vertices.append(middle + side * flat.x + other * flat.y)
		_normals.append(out)
		_colors.append(color)
		_uvs.append(flat)
		# Negative size: sawn wood with rings, see building.gdshader.
		_sizes.append(Vector2(-9, 9))
		_tangents.append_array(PackedFloat32Array([side.x, side.y, side.z, 1.0]))
		if i > 1:
			_indices.append_array(PackedInt32Array([first, first + i, first + i - 1]))


## Every face knows its size and the direction of its longer side. `faces`
## leaves out sides nobody sees: bit 2 * axis, plus 1 for the positive side.
func box(center: Vector3, size: Vector3, color: Color, basis := Basis.IDENTITY, faces: int = ALL_FACES) -> void:
	var h: Vector3 = size * 0.5
	var longest: int = size.max_axis_index()
	var first: int = _vertices.size()
	var points: PackedVector3Array = Transform3D(basis.x * h.x, basis.y * h.y, basis.z * h.z, center) * _box_corners[faces]
	_vertices.append_array(points)
	_normals.append_array(Transform3D(basis, Vector3.ZERO) * _box_normals[faces])
	var total: int = _vertices.size()
	var colors := PackedColorArray()
	colors.resize(total - first)
	colors.fill(color)
	_colors.append_array(colors)
	for axis: int in 3:
		var sides: int = faces >> (axis * 2) & 3
		if sides == 0:
			continue
		var long: int = (axis + 1) % 3
		var short: int = (axis + 2) % 3
		var turned: int = 0
		# Wood runs along the longer side, courses of masonry are always level.
		if (long == 1) if color.a > 0.75 and axis != 1 else size[long] < size[short]:
			long = short
			short = (axis + 1) % 3
			turned = 1
		var half := Vector2(h[long], h[short])
		_uvs.append_array(Transform2D(Vector2(half.x, 0.0), Vector2(0.0, half.y), Vector2.ZERO) * _box_signs[axis * 8 + turned * 4 + sides])
		# The sawn end of a log or plank.
		if axis == longest and size[axis] > 0.6 and half.x < 0.2:
			half.x = -half.x
		var way: Vector3 = basis[long]
		var halves := PackedVector2Array([half, half, half, half])
		var ways := PackedFloat32Array([way.x, way.y, way.z, 1.0, way.x, way.y, way.z, 1.0, way.x, way.y, way.z, 1.0, way.x, way.y, way.z, 1.0])
		_sizes.append_array(halves)
		_tangents.append_array(ways)
		if sides == 3:
			_sizes.append_array(halves)
			_tangents.append_array(ways)
	for k: int in range(first, total, 4):
		_indices.append_array(PackedInt32Array([k, k + 1, k + 2, k, k + 2, k + 3]))


## Beam worked with the axe: like a box, but its edges wander by `rough` and it
## can follow a bent wall. Only for pieces whose longest side is clear.
func hewn(center: Vector3, size: Vector3, color: Color, basis: Basis, faces: int, rng: RandomNumberGenerator, rough: float = 0.010, stretch: float = 1.3) -> void:
	var long: int = size.max_axis_index()
	var u: int = (long + 1) % 3
	var v: int = (long + 2) % 3
	var parts: int = maxi(ceili(size[long] / stretch), 1)
	var h: Vector3 = size * 0.5
	var along: Vector3 = basis[long]
	# Four corners for each ring, counted around the piece.
	var rings := PackedVector3Array()
	for i: int in parts + 1:
		var at: Vector3 = center + along * (float(i) / parts * 2.0 - 1.0) * h[long]
		for corner: int in 4:
			var du: float = h[u] * (1.0 if corner == 1 or corner == 2 else -1.0) + rng.randf_range(-rough, rough)
			var dv: float = h[v] * (1.0 if corner >= 2 else -1.0) + rng.randf_range(-rough, rough)
			rings.append(at + basis[u] * du + basis[v] * dv)
	for side: int in 4:
		# Sides in the order -v, +u, +v, -u.
		var axis: int = v if side % 2 == 0 else u
		var positive: int = 1 if side == 1 or side == 2 else 0
		if faces & (1 << (axis * 2 + positive)) == 0:
			continue
		var n: Vector3 = basis[axis] * (positive * 2.0 - 1.0)
		var first: int = _vertices.size()
		var wide: float = h[u] if axis == v else h[v]
		# Same direction of the pattern as in box().
		var turned: float = signf(n.cross(along).dot(rings[side] - rings[(side + 1) % 4]))
		for i: int in parts + 1:
			_vertices.append(rings[i * 4 + side])
			_vertices.append(rings[i * 4 + (side + 1) % 4])
			var x: float = (float(i) / parts * 2.0 - 1.0) * h[long]
			_uvs.append(Vector2(x, wide * turned))
			_uvs.append(Vector2(x, -wide * turned))
			for k: int in 2:
				_normals.append(n)
				_colors.append(color)
				_sizes.append(Vector2(h[long], wide))
				_tangents.append_array(PackedFloat32Array([along.x, along.y, along.z, 1.0]))
			if i < parts:
				var k: int = first + i * 2
				_indices.append_array(PackedInt32Array([k, k + 3, k + 1, k, k + 2, k + 3]))
	for positive: int in 2:
		if faces & (1 << (long * 2 + positive)) == 0:
			continue
		var n: Vector3 = along * (positive * 2.0 - 1.0)
		var first: int = _vertices.size()
		var ring: int = parts * 4 if positive == 1 else 0
		var sawn: float = -1.0 if size[long] > 0.6 and h[u] < 0.2 and color.a < 0.3 else 1.0
		for corner: int in 4:
			_vertices.append(rings[ring + corner])
			_normals.append(n)
			_colors.append(color)
			_uvs.append(Vector2(h[u] * (1.0 if corner == 1 or corner == 2 else -1.0), h[v] * (1.0 if corner >= 2 else -1.0)))
			_sizes.append(Vector2(h[u] * sawn, h[v]))
			_tangents.append_array(PackedFloat32Array([basis[u].x, basis[u].y, basis[u].z, 1.0]))
		if positive == 1:
			_indices.append_array(PackedInt32Array([first, first + 2, first + 1, first, first + 3, first + 2]))
		else:
			_indices.append_array(PackedInt32Array([first, first + 1, first + 2, first, first + 2, first + 3]))


## One stone of a wall with worn, rounded edges. outline = its shape in the
## plane of `frame`, against the clock seen from the front (+z); it stands out
## by `proud`. The rim lies `sunk` below the plane, in the mortar.
func stone(frame: Transform3D, outline: PackedVector2Array, proud: float, worn: float, color: Color, sunk: float = 0.012) -> void:
	var count: int = outline.size()
	var middle := Vector2.ZERO
	for p: Vector2 in outline:
		middle += p / count
	var first: int = _vertices.size()
	var front: Vector3 = frame.basis.z.normalized()
	var along: Vector3 = frame.basis.x.normalized()
	var rim: Color = color * 0.42
	rim.a = color.a
	# Stones of one wall show different parts of the pattern.
	var shift := Vector2(color.r * 97.0, color.g * 131.0 + color.b * 53.0)
	for i: int in count:
		var p: Vector2 = outline[i]
		var out: Vector2 = p - middle
		var far: float = maxf(out.length(), 0.001)
		var q: Vector2 = p - out * minf(worn / far, 0.45)
		# Not every edge is worn alike.
		var high: float = proud * (0.80 + 0.32 * absf(sin(color.r * 311.0 + i * 1.9)))
		var aside: Vector3 = frame.basis * Vector3(out.x, out.y, 0.0) / far
		_vertices.append(frame * Vector3(p.x, p.y, -sunk))
		_vertices.append(frame * Vector3(q.x, q.y, high))
		_normals.append((aside + front * 0.45).normalized())
		_normals.append((aside * 0.34 + front).normalized())
		_colors.append(rim)
		_colors.append(color)
		_uvs.append(p + shift)
		_uvs.append(q + shift)
	_vertices.append(frame * Vector3(middle.x, middle.y, proud * 1.06))
	_normals.append(front)
	_colors.append(color)
	_uvs.append(middle + shift)
	for i: int in count * 2 + 1:
		# 8 = one stone of a wall, see building.gdshader.
		_sizes.append(Vector2(8, 8))
		_tangents.append_array(PackedFloat32Array([along.x, along.y, along.z, 1.0]))
	var top: int = first + count * 2
	for i: int in count:
		var a: int = first + i * 2
		var b: int = first + (i + 1) % count * 2
		_indices.append_array(PackedInt32Array([a, b + 1, b, a, a + 1, b + 1, top, b + 1, a + 1]))


## Grid of ready points, row by row, with everything the shader needs.
func sheet_of_points(points: PackedVector3Array, normals: PackedVector3Array, uvs: PackedVector2Array, sizes: PackedVector2Array, columns: int, turned: bool, color: Color) -> void:
	var first: int = _vertices.size()
	_vertices.append_array(points)
	_normals.append_array(normals)
	_uvs.append_array(uvs)
	_sizes.append_array(sizes)
	for i: int in points.size():
		_colors.append(color)
		_tangents.append_array(PackedFloat32Array([1.0, 0.0, 0.0, 1.0]))
	for row: int in int(points.size() / float(columns)) - 1:
		for i: int in columns - 1:
			var k: int = first + row * columns + i
			if turned:
				_indices.append_array(PackedInt32Array([k, k + columns + 1, k + 1, k, k + columns, k + columns + 1]))
			else:
				_indices.append_array(PackedInt32Array([k, k + 1, k + columns + 1, k, k + columns + 1, k + columns]))


func commit() -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vertices
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_TEX_UV] = _uvs
	arrays[Mesh.ARRAY_TEX_UV2] = _sizes
	arrays[Mesh.ARRAY_TANGENT] = _tangents
	arrays[Mesh.ARRAY_INDEX] = _indices
	var format: int = 0
	if not _mark_starts.is_empty():
		arrays[Mesh.ARRAY_CUSTOM0] = _spread(_dark_marks)
		arrays[Mesh.ARRAY_CUSTOM1] = _spread(_house_marks)
		format = Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | Mesh.ARRAY_CUSTOM_RG_HALF << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, format)
	return mesh


## The large faces a body can stand on or lean against, three corners each, in the
## coordinates of the drawing, bent like the shader bends them. `place` = where the
## drawing stands in the world, `lowest` gives the height at a spot from which faces count.
func solid_faces(place: Transform3D, least: float, lowest: Callable, with_walls: bool) -> PackedVector3Array:
	const FLOORLIKE: float = 0.15
	var found := PackedVector3Array()
	var back: Basis = place.basis.transposed()
	var up: Vector3 = back * Vector3.UP
	var mark: int = -1
	var next: int = _mark_starts[0] if not _mark_starts.is_empty() else _vertices.size()
	var street: float = 0.0
	var bent: bool = false
	var bytes := PackedByteArray([0, 0, 0, 0])
	var twice: float = least * 2.0
	for i: int in range(0, _indices.size(), 3):
		var first: int = _indices[i]
		var a: Vector3 = _vertices[first]
		var b: Vector3 = _vertices[_indices[i + 1]]
		var c: Vector3 = _vertices[_indices[i + 2]]
		var out: Vector3 = (c - a).cross(b - a)
		var size: float = out.length()
		# Half of a rectangle counts as much as the whole; of walls only the large ones.
		if size < twice * 0.5:
			continue
		var level: float = out.dot(up) / size
		if level < FLOORLIKE and (not with_walls or level < -0.15 or size < twice):
			continue
		var middle: Vector3 = place * ((a + b + c) / 3.0)
		if middle.y < lowest.call(middle):
			continue
		if first < next and mark >= 0 and first < _mark_starts[mark]:
			mark = -1
			next = _mark_starts[0]
		while first >= next and mark + 1 < _mark_starts.size():
			mark += 1
			next = _mark_starts[mark + 1] if mark + 1 < _mark_starts.size() else _vertices.size()
			bytes.encode_s32(0, _house_marks[mark])
			street = bytes.decode_half(0)
			bent = bytes.decode_half(2) >= 3.0
		if bent and mark >= 0:
			a += back * bent_by(place * a, a.y - street)
			b += back * bent_by(place * b, b.y - street)
			c += back * bent_by(place * c, c.y - street)
		found.append(a)
		found.append(b)
		found.append(c)
	return found


func _spread(marks: PackedInt32Array) -> PackedByteArray:
	var result := PackedInt32Array()
	result.resize(_mark_starts[0])
	for i: int in marks.size():
		var end: int = _mark_starts[i + 1] if i + 1 < marks.size() else _vertices.size()
		if end > _mark_starts[i]:
			var part := PackedInt32Array()
			part.resize(end - _mark_starts[i])
			part.fill(marks[i])
			result.append_array(part)
	return result.to_byte_array()
