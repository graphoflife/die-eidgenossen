class_name AnimalSketch
extends RefCounted
## Builds the mesh of an animal out of smooth sheets: a closed skin from tail
## to muzzle, legs, single feathers, eyes. Animals look towards -z and stand on
## y = 0. Every corner knows its body part and how far along it lies, so that
## animal.gdshader can bend neck, legs, wings and tail.

const SPINE: int = 0            ## share 0 = body, 1 = end of the neck, 2 = skull
const WING: int = 1
const FRONT_LEG: int = 2        ## share: whole number = joint, see `BeastModel`
const HIND_LEG: int = 3
const TAIL: int = 4
const EAR: int = 5             ## `folded` holds its root

## What the shader paints, see fragment() in animal.gdshader.
const PLAIN: int = 0
const EDGED: int = 1            ## body feathers with a second colour at the edge
const STREAKED: int = 2         ## ... along the shaft
const BARRED: int = 3           ## ... in bars across
const DOTTED: int = 4           ## ... as a dot at the tip
const WAVED: int = 5            ## ... in fine wavy lines
const QUILL: int = 10           ## a single flight or tail feather
const BARRED_QUILL: int = 11
const FUR: int = 20
const STRIPED_FUR: int = 21
const TICKED_FUR: int = 22
const PATCHED_FUR: int = 23
const HORN: int = 30            ## beak, claw, hoof, horn, snail shell
const SCALY_LEG: int = 31
const EYE: int = 40
const MEMBRANE: int = 50
const FISH_SKIN: int = 60
const WET_SKIN: int = 61


## One corner of a sheet. The same object is filled again and again.
class SkinPoint:
	var at := Vector3.ZERO
	## Where it lies when the wing or tail is folded.
	var folded := Vector3.INF
	## A known normal; its length says how much it counts. Zero = from the neighbours.
	var normal := Vector3.ZERO
	var uv := Vector2.ZERO
	var part: int = SPINE
	var share: float = 0.0
	var base := Color.WHITE
	var second := Color.WHITE
	## How strong the second colour is.
	var amount: float = 0.0
	var kind: int = PLAIN
	var gloss: float = 0.1
	var sheen: float = 0.0
	## 1 = light shines through.
	var thin: float = 0.0
	## Size of the pattern in metres, for its relief.
	var size: float = 0.005


	func blend(color: Color, weight: float) -> void:
		base = base.lerp(color, clampf(weight, 0.0, 1.0))


var _at := PackedVector3Array()
var _normal := PackedVector3Array()
var _folded := PackedFloat32Array()
var _folded_normal := PackedFloat32Array()
var _uv := PackedVector2Array()
var _uv2 := PackedVector2Array()
var _paint := PackedFloat32Array()
var _base := PackedByteArray()
var _second := PackedByteArray()
var _index := PackedInt32Array()


## Sheet of rows x columns corners. ring: the last column joins the first.
## fill: (corner, row, column). outward: a rough direction the front looks to;
## zero = away from the middle of its row. Returns the points.
func sheet(rows: int, columns: int, ring: bool, fill: Callable, outward := Vector3.ZERO, folded_outward := Vector3.ZERO) -> PackedVector3Array:
	var corner := SkinPoint.new()
	var first: int = _at.size()
	var at := PackedVector3Array()
	var folded := PackedVector3Array()
	var known := PackedVector3Array()
	for row: int in rows:
		for column: int in columns:
			corner.folded = Vector3.INF
			corner.normal = Vector3.ZERO
			fill.call(corner, row, column)
			at.append(corner.at)
			known.append(corner.normal)
			folded.append(corner.at if corner.folded == Vector3.INF else corner.folded)
			_uv.append(corner.uv)
			_uv2.append(Vector2(corner.part, corner.share))
			_paint.append_array([corner.size, corner.kind, corner.gloss, corner.sheen])
			_base.append_array(_bytes(corner.base, corner.thin))
			_second.append_array(_bytes(corner.second, corner.amount))
	var normals: PackedVector3Array = _normals(at, rows, columns, ring, outward)
	var other: PackedVector3Array = _normals(folded, rows, columns, ring, folded_outward if folded_outward != Vector3.ZERO else outward)
	for i: int in known.size():
		if known[i] != Vector3.ZERO:
			normals[i] = normals[i].lerp(known[i].normalized(), minf(known[i].length(), 1.0)).normalized()
	_at.append_array(at)
	_normal.append_array(normals)
	for i: int in at.size():
		_folded.append_array([folded[i].x, folded[i].y, folded[i].z])
		_folded_normal.append_array([other[i].x, other[i].y, other[i].z, 1.0])
	for row: int in rows - 1:
		for column: int in (columns if ring else columns - 1):
			var a: int = row * columns + column
			var b: int = row * columns + (column + 1) % columns
			var c: int = a + columns
			var d: int = b + columns
			_face(first, at, normals, a, b, d)
			_face(first, at, normals, a, d, c)
	return at


func _bytes(color: Color, last: float) -> PackedByteArray:
	# Square roots keep dark colours exact in eight bits.
	return PackedByteArray([roundi(sqrt(clampf(color.r, 0.0, 1.0)) * 255.0), roundi(sqrt(clampf(color.g, 0.0, 1.0)) * 255.0),
			roundi(sqrt(clampf(color.b, 0.0, 1.0)) * 255.0), roundi(clampf(last, 0.0, 1.0) * 255.0)])


func _face(first: int, at: PackedVector3Array, normals: PackedVector3Array, a: int, b: int, c: int) -> void:
	var n: Vector3 = (at[c] - at[a]).cross(at[b] - at[a])
	if n.length_squared() < 1e-20:
		return
	if n.dot(normals[a] + normals[b] + normals[c]) >= 0.0:
		_index.append_array([first + a, first + b, first + c])
	else:
		_index.append_array([first + a, first + c, first + b])


func _normals(at: PackedVector3Array, rows: int, columns: int, ring: bool, outward: Vector3) -> PackedVector3Array:
	var result := PackedVector3Array()
	var middles := PackedVector3Array()
	for row: int in rows:
		var sum := Vector3.ZERO
		for column: int in columns:
			sum += at[row * columns + column]
		middles.append(sum / columns)
	for row: int in rows:
		var above: int = maxi(row - 1, 0)
		var below: int = mini(row + 1, rows - 1)
		for column: int in columns:
			var left: int = posmod(column - 1, columns) if ring else maxi(column - 1, 0)
			var right: int = (column + 1) % columns if ring else mini(column + 1, columns - 1)
			var here: Vector3 = at[row * columns + column]
			var along: Vector3 = at[below * columns + column] - at[above * columns + column]
			var across: Vector3 = at[row * columns + right] - at[row * columns + left]
			if across.length_squared() < 1e-14:
				# The pole of a ball or the tip of a muzzle.
				across = at[below * columns + right] - at[below * columns + left] + at[above * columns + right] - at[above * columns + left]
			var n: Vector3 = along.cross(across)
			var out: Vector3 = outward if outward != Vector3.ZERO else here - middles[row]
			if ring and out.length_squared() < 1e-12:
				n = middles[row] - middles[row + 1 if row == 0 else row - 1]
				out = n
			n = n.normalized() if n.length_squared() > 1e-24 else out.normalized()
			result.append(-n if n.dot(out) < 0.0 else n)
	return result


## Rounded tube through points. share_from, share_to: position in its part.
## paint: (corner, share along 0-1, angle 0 = top).
func tube(points: PackedVector3Array, wide: PackedFloat32Array, part: int, shares: PackedFloat32Array, paint: Callable, sides: int, steps: int = 2, high: PackedFloat32Array = PackedFloat32Array()) -> void:
	var pieces: int = (points.size() - 1) * steps
	var middles := PackedVector3Array()
	for i: int in pieces + 1:
		middles.append(_curve(points, float(i) / steps))
	var length: float = 0.0
	var lengths := PackedFloat32Array([0.0])
	for i: int in pieces:
		length += middles[i].distance_to(middles[i + 1])
		lengths.append(length)
	# Closed at both ends by one more row on the axis.
	sheet(pieces + 3, sides, true, func(corner: SkinPoint, row: int, column: int) -> void:
		var i: int = clampi(row - 1, 0, pieces)
		var at_control: float = float(i) / steps
		var axis: Vector3 = (middles[mini(i + 1, pieces)] - middles[maxi(i - 1, 0)]).normalized()
		var side: Vector3 = (Vector3.RIGHT - axis * axis.x).normalized() if absf(axis.x) < 0.85 else axis.cross(Vector3.UP).normalized()
		var up: Vector3 = side.cross(axis)
		var angle: float = TAU * column / sides
		var r: float = _blend(wide, at_control)
		var h: float = r if high.is_empty() else _blend(high, at_control)
		var closed: float = 0.0 if row == 0 or row == pieces + 2 else 1.0
		var tip: Vector3 = axis * minf(r, h) * 0.5 * (-1.0 if row == 0 else (1.0 if row == pieces + 2 else 0.0))
		corner.at = middles[i] + (side * sin(angle) * r + up * cos(angle) * h) * closed + tip
		corner.uv = Vector2(angle / TAU * TAU * r, lengths[i])
		corner.part = part
		corner.share = _blend(shares, at_control)
		corner.amount = 0.0
		corner.sheen = 0.0
		corner.thin = 0.0
		paint.call(corner, float(i) / pieces, angle))


static func _blend(values: PackedFloat32Array, at: float) -> float:
	var i: int = clampi(int(at), 0, values.size() - 2)
	return lerpf(values[i], values[i + 1], clampf(at - i, 0.0, 1.0))


static func _curve(points: PackedVector3Array, at: float) -> Vector3:
	var i: int = clampi(int(at), 0, points.size() - 2)
	var t: float = at - i
	if points.size() < 3:
		return points[i].lerp(points[i + 1], t)
	return points[i].cubic_interpolate(points[i + 1], points[maxi(i - 1, 0)], points[mini(i + 2, points.size() - 1)], t)


## Eyeball that looks to `out`. uv.x: 0 = middle of the pupil, 1 = behind.
func eye(middle: Vector3, radius: float, out: Vector3, share: float, iris: Color, pupil: float, slit: float, rows: int = 9, sides: int = 12) -> void:
	var axis: Vector3 = out.normalized()
	var side: Vector3 = axis.cross(Vector3.UP).normalized()
	var up: Vector3 = side.cross(axis)
	sheet(rows, sides, true, func(corner: SkinPoint, row: int, column: int) -> void:
		# The hidden back is left out.
		var angle: float = PI * 0.68 * row / (rows - 1)
		var around: float = TAU * column / sides
		corner.at = middle + (axis * cos(angle) + (side * sin(around) + up * cos(around)) * sin(angle)) * radius
		corner.uv = Vector2(sin(around), cos(around)) * angle / PI
		corner.part = SPINE
		corner.share = share
		corner.base = iris
		corner.second = Color(0.0, 0.0, 0.0)
		corner.amount = pupil
		corner.size = slit
		corner.kind = EYE
		corner.gloss = 1.0
		corner.sheen = 0.0
		corner.thin = 0.0, axis)


func commit() -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _at
	arrays[Mesh.ARRAY_NORMAL] = _normal
	arrays[Mesh.ARRAY_TANGENT] = _folded_normal
	arrays[Mesh.ARRAY_TEX_UV] = _uv
	arrays[Mesh.ARRAY_TEX_UV2] = _uv2
	arrays[Mesh.ARRAY_CUSTOM0] = _folded
	arrays[Mesh.ARRAY_CUSTOM1] = _paint
	arrays[Mesh.ARRAY_CUSTOM2] = _base
	arrays[Mesh.ARRAY_CUSTOM3] = _second
	arrays[Mesh.ARRAY_INDEX] = _index
	var format: int = Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT \
			| Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT | Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM3_SHIFT
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, format)
	return mesh
