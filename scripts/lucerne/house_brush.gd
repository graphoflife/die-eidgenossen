class_name HouseBrush
extends RefCounted
## Draws pieces of a house in the coordinates of one of its walls: x to the
## right, y up from the street, z out of the wall. Large pieces go into
## `base`, which shows from afar, things into `near`, thin relief that throws no
## shadow into `fine`, leaves into `green`.

const PANE_ALPHA: float = 0.7
## Smaller pieces do not show from afar, square metres.
const FAR_PIECE: float = 0.22
## Doors and windows lie so deep in the wall at most; from afar they are painted on it.
const DEEP: float = 0.45

var base: MeshSketch
var near: MeshSketch
var fine: MeshSketch
var green: MeshSketch
## The same house as seen from afar: whole walls, panes painted on them, only
## the front of beams. May stay empty. Uses no random numbers.
var far: MeshSketch
var rng: RandomNumberGenerator
var at := Transform3D.IDENTITY
## Which sides of a slab are drawn; walls nobody passes save the edges.
var slab_faces: int = MeshSketch.NO_BACK
## Longest side of the pieces large faces are cut into, metres; 0 = not cut.
var face_piece: float = 0.0
## While a wall with holes is cut: `far` has it already as one piece.
var _in_wall: bool = false
## Nobody at home: no pane glows in the evening.
var unlit: bool = false
## Panes the sun shines through; null = they belong to `base`.
var glass_of_rooms: MeshSketch
## Volumes of what stands out of the wall: middle, size, turn. And seats: place, length.
## Only houses of the kit make bodies of them; all walls of a house share the lists.
var solids: Array[Array] = []
var seats: Array[Array] = []
var _wall_z: float = -INF


## The same sketches seen from another wall.
func seen_from(place: Transform3D) -> HouseBrush:
	var other := HouseBrush.new()
	other.base = base
	other.near = near
	other.fine = fine
	other.green = green
	other.far = far
	other.rng = rng
	other.face_piece = face_piece
	other.unlit = unlit
	other.glass_of_rooms = glass_of_rooms
	other.solids = solids
	other.seats = seats
	other.at = at * place
	return other


## Draws into nothing, but takes as many random numbers as ever.
func unseen() -> HouseBrush:
	var other: HouseBrush = seen_from(Transform3D.IDENTITY)
	other.base = MeshSketch.new()
	other.near = MeshSketch.new()
	other.fine = MeshSketch.new()
	other.green = MeshSketch.new()
	other.far = null
	other.solids = []
	other.seats = []
	return other


## A volume nobody walks through.
func solid(middle: Vector3, size: Vector3, place := Transform3D.IDENTITY) -> void:
	var there: Transform3D = at * place
	solids.append([there * middle, size, there.basis.orthonormalized()])


## A bench: solid, and one may sit down on it.
func seat(place: Transform3D, wide: float) -> void:
	solid(Vector3(0, 0.24, 0), Vector3(wide, 0.49, 0.36), place)
	seats.append([at * place, wide])


func chance(share: float) -> bool:
	return rng.randf() < share


func shade(color: Color, spread: float = 0.15) -> Color:
	return BuildingParts.shade(color, rng, spread)


## Darkness between two heights, for corners the sky does not reach.
func gloom(low: float, high: float, from: float, to: float) -> void:
	for sketch: MeshSketch in [base, near, fine] if far == null else [base, near, fine, far]:
		sketch.set_gloom(low, high, at.origin.y + from, at.origin.y + to)


## Piece fixed to the wall; the side towards the wall is left out. Long ones
## are worked by hand: their edges wander a little.
func slab(p: Vector3, size: Vector3, color: Color, turn := Basis.IDENTITY) -> void:
	if far != null and size.x * size.y > FAR_PIECE:
		far.box(at * p, size, color, at.basis * turn, MeshSketch.FRONT_ONLY)
	_piece(base, p, size, color, turn, slab_faces)


func _piece(sketch: MeshSketch, p: Vector3, size: Vector3, color: Color, turn: Basis, faces: int) -> void:
	var stone: bool = color.a > 0.75
	# Sides nobody walks past keep straight pieces.
	if slab_faces == MeshSketch.NO_BACK and size[size.max_axis_index()] > (0.6 if stone else 1.1):
		sketch.hewn(at * p, size, color, at.basis * turn, faces, rng, 0.012 if stone else 0.009, 0.7 if stone else 2.8)
	else:
		sketch.box(at * p, size, color, at.basis * turn, faces)


## The same, but only drawn near the camera.
func trim(p: Vector3, size: Vector3, color: Color, turn := Basis.IDENTITY) -> void:
	fine.box(at * p, size, color, at.basis * turn, MeshSketch.NO_BACK)


## Cut stone in the wall: only front and sides show.
func ashlar(p: Vector3, size: Vector3, color: Color, turn := Basis.IDENTITY) -> void:
	fine.box(at * p, size, color, at.basis * turn, MeshSketch.FRONT_AND_SIDES)


## Timber under a roof or ceiling, only seen from below.
func under(p: Vector3, size: Vector3, color: Color, turn := Basis.IDENTITY) -> void:
	fine.box(at * p, size, color, at.basis * turn, MeshSketch.FROM_BELOW)


func block(p: Vector3, size: Vector3, color: Color, turn := Basis.IDENTITY) -> void:
	if far != null and size.x * size.y > FAR_PIECE:
		far.box(at * p, size, color, at.basis * turn, MeshSketch.ALL_FACES)
	_piece(base, p, size, color, turn, MeshSketch.ALL_FACES)


func thing(p: Vector3, size: Vector3, color: Color, turn := Basis.IDENTITY) -> void:
	near.box(at * p, size, color, at.basis * turn)


func stick(a: Vector3, b: Vector3, radius: float, color: Color, sides: int = 5) -> void:
	near.stick(at * a, at * b, radius, radius, sides, color)


## Upright rectangle that looks out of the wall, in pieces that can bend.
## levels = heights where all pieces of this wall are cut. Neighbours with the
## same corners bend alike, otherwise fine cracks would open between them.
func sheet(x0: float, y0: float, x1: float, y1: float, z: float, color: Color, levels := PackedFloat32Array()) -> void:
	const PIECE: float = 2.4
	var columns: int = maxi(ceili((x1 - x0) / PIECE), 1)
	var heights := PackedFloat32Array([y0])
	if levels.is_empty():
		var rows: int = maxi(ceili((y1 - y0) / PIECE), 1)
		for k: int in rows - 1:
			heights.append(lerpf(y0, y1, float(k + 1) / rows))
	for level: float in levels:
		if level > y0 + 0.01 and level < y1 - 0.01:
			heights.append(level)
	heights.append(y1)
	_far_sheet(x0, y0, x1, y1, z, color)
	for i: int in columns:
		var a: float = lerpf(x0, x1, float(i) / columns)
		var b: float = lerpf(x0, x1, float(i + 1) / columns)
		for k: int in heights.size() - 1:
			var low: float = heights[k]
			var high: float = heights[k + 1]
			base.quad(at * Vector3(a, low, z), at * Vector3(a, high, z), at * Vector3(b, high, z), at * Vector3(b, low, z), color)


func _far_sheet(x0: float, y0: float, x1: float, y1: float, z: float, color: Color) -> void:
	if far != null and not _in_wall:
		far.grain = base.grain
		var middle: float = (x0 + x1) * 0.5
		# Two pieces, so that long walls lean and bulge like the near ones.
		for part: Vector2 in [Vector2(x0, middle), Vector2(middle, x1)]:
			far.quad(at * Vector3(part.x, y0, z), at * Vector3(part.x, y1, z), at * Vector3(part.y, y1, z), at * Vector3(part.y, y0, z), color)
		far.grain = Vector3.ZERO


## Wall below a sill: rain has left dark runs under its two ends.
func _stained(x0: float, y0: float, x1: float, y1: float, z: float, color: Color, drip: float, levels: PackedFloat32Array) -> void:
	if slab_faces != MeshSketch.NO_BACK:
		sheet(x0, y0, x1, y1, z, color, levels)
		return
	var wide: float = minf((x1 - x0) * 0.2, 0.16)
	var low: float = maxf(y0, y1 - drip)
	var xs: Array[float] = [x0, x0 + wide, (x0 + x1) * 0.5, x1 - wide, x1]
	var tones: Array[float] = [0.95, 0.66, 0.90, 0.70, 0.95]
	var n: Vector3 = at.basis * Vector3.BACK
	if low > y0 + 0.02:
		for i: int in 4:
			sheet(xs[i], y0, xs[i + 1], low, z, color, levels)
	base.piece = 10.0 if color.r > 0.42 else 9.0
	for i: int in 4:
		var a: Color = color * tones[i]
		var b: Color = color * tones[i + 1]
		a.a = color.a
		b.a = color.a
		var p: Array[Vector3] = [at * Vector3(xs[i], low, z), at * Vector3(xs[i], y1, z), at * Vector3(xs[i + 1], y1, z), at * Vector3(xs[i + 1], low, z)]
		base.triangle(p[0], p[1], p[2], [n, n, n], [color, a, b])
		base.triangle(p[0], p[2], p[3], [n, n, n], [color, b, color])
	base.piece = 9.0


## Any four corners in order around the edge; `out` tells the visible side.
func face(sketch: MeshSketch, a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3, color: Color) -> void:
	var turned: Vector3 = (c - a).cross(b - a)
	if sketch == base and far != null and not _in_wall and turned.length() > FAR_PIECE * 2.0:
		far.grain = base.grain
		if turned.dot(out) > 0.0:
			far.quad(at * a, at * b, at * c, at * d, color)
		else:
			far.quad(at * b, at * a, at * d, at * c, color)
		far.grain = Vector3.ZERO
	if face_piece > 0.0 and sketch == base:
		_face_in_pieces(a, b, c, d, turned.dot(out) > 0.0, color)
	elif turned.dot(out) > 0.0:
		sketch.quad(at * a, at * b, at * c, at * d, color)
	else:
		sketch.quad(at * b, at * a, at * d, at * c, color)


## A large wall of a bent house needs points between its corners, or the timbers
## in front of it, which bend, sink into it.
func _face_in_pieces(a: Vector3, b: Vector3, c: Vector3, d: Vector3, outside: bool, color: Color) -> void:
	var columns: int = maxi(ceili(maxf(a.distance_to(b), d.distance_to(c)) / face_piece), 1)
	var rows: int = maxi(ceili(maxf(a.distance_to(d), b.distance_to(c)) / face_piece), 1)
	var point := func(i: int, k: int) -> Vector3:
		var t: float = float(i) / columns
		return at * a.lerp(b, t).lerp(d.lerp(c, t), float(k) / rows)
	for k: int in rows:
		for i: int in columns:
			if outside:
				base.quad(point.call(i, k), point.call(i + 1, k), point.call(i + 1, k + 1), point.call(i, k + 1), color)
			else:
				base.quad(point.call(i + 1, k), point.call(i, k), point.call(i, k + 1), point.call(i + 1, k + 1), color)


## Glass that may glow in the evening.
func pane(p: Vector3, size: Vector2) -> void:
	# Drawn in any case: a dark house is the same house.
	var evening: float = rng.randf()
	var glass := Color(0.05, 0.05, 0.0 if unlit else evening, PANE_ALPHA)
	(base if glass_of_rooms == null else glass_of_rooms).box(at * (p - Vector3(0, 0, 0.01)), Vector3(size.x, size.y, 0.02), glass, at.basis, MeshSketch.FRONT_ONLY)
	if far != null:
		far.box(at * Vector3(p.x, p.y, maxf(p.z, _wall_z + 0.03 if p.z > _wall_z - DEEP else p.z)), Vector3(size.x, size.y, 0.02), glass, at.basis, MeshSketch.FRONT_ONLY)


## Straight timber between two points of the wall.
func strut(a: Vector2, b: Vector2, z: float, thick: float, proud: float, color: Color) -> void:
	var middle: Vector2 = (a + b) * 0.5
	slab(Vector3(middle.x, middle.y, z), Vector3(a.distance_to(b), thick, proud), color, Basis(Vector3.BACK, (b - a).angle()))


## Bent timber. bulge = how far its middle leaves the straight line.
func bent(a: Vector2, b: Vector2, bulge: float, z: float, thick: float, color: Color) -> void:
	const PARTS: int = 3
	var side: Vector2 = (b - a).normalized().rotated(PI * 0.5)
	var last: Vector2 = a
	for i: int in PARTS:
		var t: float = float(i + 1) / PARTS
		var next: Vector2 = a.lerp(b, t) + side * bulge * sin(PI * t)
		var n: Vector2 = (next - last).normalized().rotated(PI * 0.5) * thick * 0.5
		var corners: Array[Vector2] = [last - n, last + n, next + n, next - n]
		base.grain = at.basis * Vector3(next.x - last.x, next.y - last.y, 0.0)
		face(base, _raise(corners[0], z), _raise(corners[1], z), _raise(corners[2], z), _raise(corners[3], z), Vector3.BACK, color)
		for edge: int in [0, 1]:
			var p: Vector2 = corners[edge]
			var q: Vector2 = corners[3 - edge]
			face(base, _raise(p, z), _raise(q, z), _raise(q, z - 0.09), _raise(p, z - 0.09), Vector3(n.x, n.y, 0) * (edge * 2.0 - 1.0), color * 0.8)
		last = next
	base.grain = Vector3.ZERO


func _raise(p: Vector2, z: float) -> Vector3:
	return Vector3(p.x, p.y, z)


## Carved bracket that carries something from the wall outwards.
func bracket(p: Vector3, reach: float, drop: float, thick: float, color: Color) -> void:
	const PARTS: int = 3
	var last := Vector3(p.x, p.y - drop, p.z)
	var corner := Vector3(p.x, p.y, p.z)
	var half := Vector3(thick * 0.5, 0, 0)
	for i: int in PARTS:
		var angle: float = PI * 0.5 * (i + 1) / PARTS
		var next := Vector3(p.x, p.y - drop * cos(angle), p.z + reach * (1.0 - cos(angle)) * 0.35 + reach * sin(angle) * 0.65)
		face(near, last - half, last + half, next + half, next - half, Vector3(0, -1, 1), color)
		for side: float in [-1.0, 1.0]:
			face(near, corner + half * side, last + half * side, next + half * side, next + half * side, Vector3(side, 0, 0), color)
		last = next
	var end: float = reach
	face(near, corner - half, corner + half, corner + half + Vector3(0, 0, end), corner - half + Vector3(0, 0, end), Vector3.UP, color)
	face(near, corner - half, corner + half, corner + half - Vector3(0, drop, 0), corner - half - Vector3(0, drop, 0), Vector3.FORWARD, color)


## Wall with real holes for doors and windows, which must not overlap
## and come in order from left to right.
func wall(x0: float, x1: float, y0: float, y1: float, z: float, holes: Array[WallHole], deep: float, color: Color, lining: Color) -> void:
	if far != null:
		_far_sheet(x0, y0, x1, y1, z, color)
		_wall_z = z
		for hole: WallHole in holes:
			far.box(at * Vector3(hole.x, (hole.y + hole.top()) * 0.5, z + 0.01), Vector3(hole.w, hole.top() - hole.y, 0.01), lining * Color(0.4, 0.4, 0.4, 1.0), at.basis, MeshSketch.FRONT_ONLY)
	_in_wall = true
	var from: float = x0
	var drip: float = rng.randf_range(0.7, 1.3)
	var levels := PackedFloat32Array()
	for hole: WallHole in holes:
		for level: float in [hole.y - drip, hole.y, hole.spring()]:
			levels.append(level)
	levels.sort()
	for i: int in range(levels.size() - 1, 0, -1):
		if levels[i] - levels[i - 1] < 0.01:
			levels.remove_at(i)
	for hole: WallHole in holes:
		var left: float = hole.left()
		var right: float = hole.right()
		if left > from:
			sheet(from, y0, left, y1, z, color, levels)
		if hole.y > y0 + 0.01:
			if color.a > 0.75 and hole.y - y0 > 0.4 and base.is_marked():
				_stained(left, y0, right, hole.y, z, color, drip, levels)
			else:
				sheet(left, y0, right, hole.y, z, color, levels)
			face(base, Vector3(left, hole.y, z), Vector3(right, hole.y, z), Vector3(right, hole.y, z - deep), Vector3(left, hole.y, z - deep), Vector3.UP, lining)
		var curve: PackedVector2Array = arch_points(hole)
		for i: int in curve.size() - 1:
			var p: Vector2 = curve[i]
			var q: Vector2 = curve[i + 1]
			face(base, _raise(p, z), Vector3(p.x, y1, z), Vector3(q.x, y1, z), _raise(q, z), Vector3.BACK, color)
			face(base, _raise(p, z), _raise(q, z), _raise(q, z - deep), _raise(p, z - deep), Vector3(hole.x, hole.y, 0) - _raise((p + q) * 0.5, 0), lining * Color(0.7, 0.7, 0.7, 1.0))
		var spring: float = hole.spring()
		for side: float in [-1.0, 1.0]:
			var x: float = hole.x + side * hole.w * 0.5
			face(base, Vector3(x, hole.y, z), Vector3(x, spring, z), Vector3(x, spring, z - deep), Vector3(x, hole.y, z - deep), Vector3(-side, 0, 0), lining)
		from = right
	if x1 > from:
		sheet(from, y0, x1, y1, z, color, levels)
	_in_wall = false


## The upper edge of a hole from left to right.
static func arch_points(hole: WallHole, wider: float = 0.0) -> PackedVector2Array:
	var top: float = hole.top()
	var rise: float = hole.rise
	var half: float = hole.w * 0.5 + wider
	if rise <= 0.0:
		return [Vector2(hole.x - half, top), Vector2(hole.x + half, top)]
	var points := PackedVector2Array()
	var parts: int = 6 if hole.w < 1.6 else 8
	for i: int in parts + 1:
		var angle: float = PI * (1.0 - float(i) / parts)
		points.append(Vector2(hole.x + cos(angle) * half, top - rise + sin(angle) * (rise + wider)))
	return points


## Cut stones around a doorway or window, set into the wall. Those of the arch
## are wedges that hold each other.
func stone_frame(hole: WallHole, z: float, stone: Color, wide: float = 0.24) -> void:
	const PROUD: float = 0.045
	var place: Transform3D = at * Transform3D(Basis.IDENTITY, Vector3(0, 0, z))
	var spring: float = hole.h - hole.rise
	var courses: int = maxi(roundi(spring / 0.40), 1)
	for side: float in [-1.0, 1.0]:
		var foot: float = hole.y
		for i: int in courses:
			var top: float = hole.y + spring if i == courses - 1 else hole.y + (i + rng.randf_range(0.85, 1.15)) * spring / courses
			var long: float = wide + (0.13 if i % 2 == 0 else 0.0) + rng.randf_range(-0.02, 0.03)
			var inner: float = hole.x + side * (hole.w * 0.5 - 0.004)
			var a := Vector2(minf(inner, inner + side * long), foot)
			var b := Vector2(maxf(inner, inner + side * long), top)
			StoneWork.block(fine, place, a, Vector2(b.x, a.y), b, Vector2(a.x, b.y), PROUD * rng.randf_range(0.8, 1.3), StoneWork.tone(stone, rng, 0.13))
			foot = top
	if hole.rise <= 0.0:
		var half: float = hole.w * 0.5 + wide + 0.05
		StoneWork.block(fine, place, Vector2(hole.x - half, hole.top()), Vector2(hole.x + half, hole.top()), Vector2(hole.x + half - 0.02, hole.top() + 0.29),
				Vector2(hole.x - half + 0.01, hole.top() + 0.27), PROUD * 1.5, StoneWork.tone(stone, rng, 0.1))
		return
	var inside: PackedVector2Array = arch_points(hole, -0.004)
	var outside: PackedVector2Array = arch_points(hole, wide)
	var last: int = inside.size() - 2
	for i: int in last + 1:
		var key: bool = i == int(last / 2.0) and last % 2 == 0
		var further: Vector2 = Vector2(0, 0.06) if key else Vector2.ZERO
		StoneWork.block(fine, place, inside[i + 1], outside[i + 1] + further, outside[i] + further, inside[i], PROUD * (1.5 if key else rng.randf_range(0.8, 1.3)), StoneWork.tone(stone, rng, 0.14))


## Bunch of leaves that stands out from a wall or box.
func leaves(p: Vector3, out: Vector3, size: float, color: Color) -> void:
	var turn := Basis(out.normalized(), rng.randf() * TAU)
	var up: Vector3 = turn * (Vector3.UP if absf(out.normalized().y) < 0.8 else Vector3.RIGHT)
	var side: Vector3 = out.cross(up).normalized() * size * 0.45
	up = (up + out.normalized() * rng.randf_range(0.0, 0.7)).normalized() * size
	var n: Vector3 = (at.basis * (out.normalized() + Vector3.UP * 0.8)).normalized()
	var normals: Array[Vector3] = [n, n, n]
	var tone: Color = color * rng.randf_range(0.7, 1.35)
	tone.a = 0.5
	var colors: Array[Color] = [tone, tone, tone]
	var root: Vector3 = p - up * 0.4
	var corners: Array[Vector3] = [at * (root - side), at * (root - side + up), at * (root + side + up), at * (root + side)]
	green.patch([corners[0], corners[1], corners[2]], [Vector2(0, 0.02), Vector2(0, 0.98), Vector2(1, 0.98)], normals, colors, 2.0)
	green.patch([corners[0], corners[2], corners[3]], [Vector2(0, 0.02), Vector2(1, 0.98), Vector2(1, 0.02)], normals, colors, 2.0)


## Small blossom, a scrap of colour.
func blossom(p: Vector3, size: float, color: Color) -> void:
	var tone := Color(color, 0.4)
	var n: Vector3 = at.basis * Vector3(0, 0.8, 0.6)
	var side := Vector3(1.0, 0.15, -0.3) * size * 0.5
	var up := Vector3(-0.1, 0.9, 0.25) * size * 0.5
	green.triangle(at * (p - side), at * (p + up), at * (p + side), [n, n, n], [tone, tone, tone])
	green.triangle(at * (p - side), at * (p + side), at * (p - up), [n, n, n], [tone * 0.8, tone * 0.8, tone * 0.8])
