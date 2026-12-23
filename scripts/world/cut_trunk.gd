class_name CutTrunk
extends RefCounted
## The trunk of one tree, drawn anew with the cuts of the axe in it. It takes
## line, thickness and bark from the mesh of the kind, so nobody sees that the
## tree of the forest has been exchanged. All in the space of that mesh.

## A wedge out of the wood. way = side it is cut from (level), depth = share
## of the whole thickness, at = height.
class Cut:
	var way := Vector3.RIGHT
	var depth: float = 0.0
	var at: float = 0.6

	func _init(new_way: Vector3, new_at: float) -> void:
		way = new_way
		at = new_at

	func to_data() -> Array:
		return [way, depth, at]

	static func from_data(data: Array) -> Cut:
		var cut := Cut.new(data[0], data[2])
		cut.depth = data[1]
		return cut


## Half the opening of a cut for each part of its depth.
const OPENING: float = 0.60
const FRESH := Color(0.560, 0.395, 0.205)
const HEART := Color(0.470, 0.300, 0.140)
const COLUMNS: int = 26
const FINE_ROW: float = 0.045
const ROW: float = 0.55

## Height, middle, radius for each corner of the rings.
var _heights := PackedFloat32Array()
var _middles := PackedVector3Array()
var _rings: Array[PackedFloat32Array] = []
var _bark := Color.WHITE
var _rough: float = 1.0
## Number of vertices and indices the trunk has in the mesh of the tree.
var vertices: int = 0
var indices: int = 0


## arrays: of the mesh of a tree. Its trunk always comes first, see
## tree_meshes.gd and leaf_trees.gd.
func _init(arrays: Array) -> void:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var kinds: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var moves: PackedByteArray = arrays[Mesh.ARRAY_CUSTOM0]
	var row: int = 1
	while points[row].distance_squared_to(points[0]) > 0.000001:
		row += 1
	row += 1
	while vertices < points.size() and kinds[vertices].x > 8.5 and moves[vertices * 4] == 0:
		vertices += row
		if vertices > row and points[vertices - row].y < points[vertices - row * 2].y:
			vertices -= row
			break
	_bark = (arrays[Mesh.ARRAY_COLOR] as PackedColorArray)[0]
	_rough = kinds[0].y
	@warning_ignore("integer_division")
	var count: int = vertices / row
	indices = (count - 1) * (row - 1) * 6
	for k: int in count:
		var middle := Vector3.ZERO
		for i: int in row - 1:
			middle += points[k * row + i] / (row - 1)
		var radii := PackedFloat32Array()
		radii.resize(COLUMNS)
		for c: int in COLUMNS:
			radii[c] = _radius_towards(points, k * row, row, middle, TAU * c / COLUMNS)
		_heights.append(middle.y)
		_middles.append(middle)
		_rings.append(radii)


## Where a ray from the middle meets the many-sided ring.
func _radius_towards(points: PackedVector3Array, first: int, row: int, middle: Vector3, angle: float) -> float:
	var ray := Vector2(cos(angle), sin(angle))
	for i: int in row - 1:
		var a := Vector2(points[first + i].x - middle.x, points[first + i].z - middle.z)
		var b := Vector2(points[first + i + 1].x - middle.x, points[first + i + 1].z - middle.z)
		var hit: Variant = Geometry2D.segment_intersects_segment(Vector2.ZERO, ray * 9.0, a, b)
		if hit != null:
			# A little rounder than the coarse mesh.
			return lerpf((hit as Vector2).length(), (a.length() + b.length()) * 0.5, 0.5)
	return Vector2(points[first].x - middle.x, points[first].z - middle.z).length()


func top() -> float:
	return _heights[-1]


func middle_at(y: float) -> Vector3:
	var k: int = _ring_below(y)
	return _middles[k].lerp(_middles[k + 1], _share(k, y))


func radius_at(y: float) -> float:
	var k: int = _ring_below(y)
	var sum: float = 0.0
	for c: int in COLUMNS:
		sum += lerpf(_rings[k][c], _rings[k + 1][c], _share(k, y))
	return sum / COLUMNS


func _ring_below(y: float) -> int:
	for k: int in _heights.size() - 2:
		if y < _heights[k + 1]:
			return k
	return _heights.size() - 2


func _share(k: int, y: float) -> float:
	return clampf(inverse_lerp(_heights[k], _heights[k + 1], y), 0.0, 1.0)


## Piece of the trunk from one height to another. Its ends are closed with
## fresh wood; torn = the wood broke there: 1 at the top, -1 at the lower end.
func draw(from: float, to: float, cuts: Array[Cut], torn: int = 0, seed_number: int = 1) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_number
	var sketch := PlantSketch.new()
	var rows: PackedFloat32Array = _rows(from, to, cuts)
	var before := PackedVector3Array()
	var cut_before := PackedByteArray()
	var along: float = rows[0]
	for r: int in rows.size():
		var y: float = rows[r]
		var points := PackedVector3Array()
		var is_cut := PackedByteArray()
		var middle: Vector3 = middle_at(y)
		var k: int = _ring_below(y)
		var share: float = _share(k, y)
		var thick: float = radius_at(y)
		for c: int in COLUMNS:
			var angle: float = TAU * c / COLUMNS
			var out := Vector3(cos(angle), 0, sin(angle)) * lerpf(_rings[k][c], _rings[k + 1][c], share)
			var touched: bool = false
			for cut: Cut in cuts:
				var open: float = cut.depth * 2.0 * thick * OPENING
				if cut.depth <= 0.0 or absf(y - cut.at) >= open:
					continue
				# Every blow leaves a small flat of its own.
				var bite: float = 0.012 * sin(c * 2.1 + r * 1.3) + 0.009 * sin(r * 2.9 + cut.at * 40.0)
				var limit: float = thick - 2.0 * thick * cut.depth * (1.0 - absf(y - cut.at) / open) + bite
				var over: float = out.dot(cut.way) - limit
				if over > 0.0:
					out -= cut.way * over
					touched = true
			points.append(middle + out)
			is_cut.append(1 if touched else 0)
		if r > 0:
			_band(sketch, before, points, cut_before, is_cut, along, y, middle, rng)
		if r == 0:
			_close(sketch, points, -1.0, rng, torn == -1)
		if r == rows.size() - 1:
			_close(sketch, points, 1.0, rng, torn == 1)
		before = points
		cut_before = is_cut
		along = y
	return sketch.commit()


func _rows(from: float, to: float, cuts: Array[Cut]) -> PackedFloat32Array:
	var rows: Array[float] = [from, to]
	var y: float = from
	while y < to - ROW * 0.6:
		rows.append(y)
		y += ROW
	for height: float in _heights:
		if height > from + 0.05 and height < to - 0.05:
			rows.append(height)
	for cut: Cut in cuts:
		if cut.depth <= 0.0:
			continue
		var open: float = cut.depth * 2.0 * radius_at(cut.at) * OPENING
		var steps: int = maxi(ceili(open / FINE_ROW), 2)
		for i: int in range(-steps, steps + 1):
			var at: float = cut.at + open * i / steps
			if at > from and at < to:
				rows.append(at)
	rows.sort()
	var result := PackedFloat32Array()
	for one: float in rows:
		if result.is_empty() or one - result[-1] > 0.006:
			result.append(one)
	return result


func _band(sketch: PlantSketch, low: PackedVector3Array, high: PackedVector3Array, cut_low: PackedByteArray, cut_high: PackedByteArray, y_low: float, y_high: float,
		middle: Vector3, rng: RandomNumberGenerator) -> void:
	for c: int in COLUMNS:
		var d: int = (c + 1) % COLUMNS
		var corners := PackedVector3Array([low[c], high[c], high[d], low[d]])
		var bare: int = cut_low[c] + cut_low[d] + cut_high[c] + cut_high[d]
		if bare >= 3:
			var n: Vector3 = (corners[1] - corners[0]).cross(corners[2] - corners[0]) + (corners[2] - corners[0]).cross(corners[3] - corners[0])
			if n.length_squared() < 0.0000000001:
				continue
			n = n.normalized()
			var tone: float = rng.randf_range(0.86, 1.12)
			var deep: float = clampf((corners[0] - middle).length() * 4.0, 0.0, 1.0)
			var color := Color(HEART.lerp(FRESH, 0.35 + 0.65 * deep) * tone, 0.0)
			_quad(sketch, corners, PackedVector3Array([n, n, n, n]), color, PackedVector2Array(), 0.0, 0.5)
			continue
		var normals := PackedVector3Array()
		for corner: Vector3 in corners:
			normals.append(Vector3(corner.x - middle.x, 0.0, corner.z - middle.z).normalized())
		const GIRTH: float = 1.7
		var u: float = GIRTH * c / COLUMNS
		var v: float = GIRTH * (c + 1) / COLUMNS
		_quad(sketch, corners, normals, _bark, PackedVector2Array([Vector2(y_low, u), Vector2(y_high, u), Vector2(y_high, v), Vector2(y_low, v)]), PlantSketch.WOOD, _rough)


func _quad(sketch: PlantSketch, p: PackedVector3Array, n: PackedVector3Array, color: Color, uv: PackedVector2Array, kind: float, extra: float) -> void:
	var colors := PackedColorArray([color, color, color])
	for turn: Array in [[0, 1, 2], [0, 2, 3]]:
		var a: int = turn[0]
		var b: int = turn[1]
		var c: int = turn[2]
		var uvs := PackedVector2Array([uv[a], uv[b], uv[c]]) if not uv.is_empty() else PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
		sketch.triangle(PackedVector3Array([p[a], p[b], p[c]]), PackedVector3Array([n[a], n[b], n[c]]), colors, uvs, kind, extra)


## End face with rings; broken fibres stand up where the last wood tore.
func _close(sketch: PlantSketch, ring: PackedVector3Array, side: float, rng: RandomNumberGenerator, torn: bool) -> void:
	var middle := Vector3.ZERO
	for p: Vector3 in ring:
		middle += p / COLUMNS
	var up := Vector3(0, side, 0)
	for c: int in COLUMNS:
		var a: Vector3 = ring[c]
		var b: Vector3 = ring[(c + 1) % COLUMNS]
		# Rings of the years: dark and light.
		var rings: int = 4
		for k: int in rings:
			var inner: float = float(k) / rings
			var outer: float = float(k + 1) / rings
			var color := Color((FRESH if k % 2 == 1 else FRESH.lerp(HEART, 0.6)) * rng.randf_range(0.93, 1.05), 0.0)
			var corners := PackedVector3Array([middle.lerp(a, inner), middle.lerp(a, outer), middle.lerp(b, outer), middle.lerp(b, inner)])
			if side < 0.0:
				corners.reverse()
			_quad(sketch, corners, PackedVector3Array([up, up, up, up]), color, PackedVector2Array(), 0.0, 0.5)
	if not torn:
		return
	for i: int in 26:
		var at: Vector3 = middle.lerp(ring[rng.randi() % COLUMNS], sqrt(rng.randf()) * 0.92)
		var tall: float = rng.randf_range(0.03, 0.19) * (1.0 - at.distance_to(middle))
		var wide: Vector3 = Vector3(rng.randfn(), 0, rng.randfn()).normalized() * rng.randf_range(0.008, 0.022)
		var tip: Vector3 = at + Vector3(rng.randfn() * 0.012, side * tall, rng.randfn() * 0.012)
		var n: Vector3 = (wide.cross(up).normalized() + up * 0.4).normalized()
		var color := Color(FRESH * rng.randf_range(0.85, 1.25), 0.0)
		sketch.triangle(PackedVector3Array([at - wide, tip, at + wide]), PackedVector3Array([n, n, n]), PackedColorArray([color * 0.8, color, color * 0.8]))
