class_name IronShapes
extends RefCounted
## Broad, thick heads for tools and weapons, all in one spirit: strong iron, a clear curved outline,
## a brightly ground edge. The plate stands in the y-z plane, the shaft along y, edges look towards -z.

const ROWS: int = 8


## A blade between two lines, from the shaft to the edge. lower, upper: points (y, z), as many of each;
## thick: half thickness at each of them; bulge: how far the middle stands further out than the ends.
## The last strip is the ground edge and goes into `steel`.
static func blade(iron: MeshSketch, steel: MeshSketch, lower: Array[Vector2], upper: Array[Vector2], thick: Array[float], bulge: Array[float], dark: Color, bright: Color) -> void:
	var last: int = lower.size() - 1
	for k: int in last:
		var sketch: MeshSketch = steel if k == last - 1 else iron
		var color: Color = bright if k == last - 1 else dark
		for row: int in ROWS:
			var a: Vector2 = _at(lower, upper, bulge, k, row)
			var b: Vector2 = _at(lower, upper, bulge, k, row + 1)
			var c: Vector2 = _at(lower, upper, bulge, k + 1, row + 1)
			var d: Vector2 = _at(lower, upper, bulge, k + 1, row)
			for side: float in [-1.0, 1.0]:
				var near: float = side * thick[k]
				var far: float = side * thick[k + 1]
				face(sketch, [Vector3(near, a.x, a.y), Vector3(near, b.x, b.y), Vector3(far, c.x, c.y), Vector3(far, d.x, d.y)], Vector3(side, 0, 0), color)
		for end: int in [0, ROWS]:
			var a: Vector2 = _at(lower, upper, bulge, k, end)
			var b: Vector2 = _at(lower, upper, bulge, k + 1, end)
			face(sketch, [Vector3(-thick[k], a.x, a.y), Vector3(thick[k], a.x, a.y), Vector3(thick[k + 1], b.x, b.y), Vector3(-thick[k + 1], b.x, b.y)], Vector3(0, 1.0 if end > 0 else -1.0, 0), color)


static func _at(lower: Array[Vector2], upper: Array[Vector2], bulge: Array[float], k: int, row: int) -> Vector2:
	var along: float = float(row) / ROWS
	return lower[k].lerp(upper[k], along) + Vector2(0, -bulge[k] * (1.0 - pow(2.0 * along - 1.0, 2.0)))


## An arm of iron with a square section through several places: x = place along z, y = height, z = half
## height; wide: half width at each.
static func arm(iron: MeshSketch, places: Array[Vector3], wide: Array[float], color: Color) -> void:
	for k: int in places.size() - 1:
		var a: Array[Vector3] = _ring(places[k], wide[k])
		var b: Array[Vector3] = _ring(places[k + 1], wide[k + 1])
		for i: int in 4:
			var j: int = (i + 1) % 4
			var middle: Vector3 = (a[i] + a[j]) * 0.5 - Vector3(0, places[k].y, places[k].x)
			face(iron, [a[i], a[j], b[j], b[i]], middle, color)
	for k: int in [0, places.size() - 1]:
		var ring: Array[Vector3] = _ring(places[k], wide[k])
		var inner: float = places[1 if k == 0 else k - 1].x
		face(iron, ring, Vector3(0, 0, signf(places[k].x - inner)), color)


static func _ring(at: Vector3, wide: float) -> Array[Vector3]:
	return [Vector3(-wide, at.y - at.z, at.x), Vector3(wide, at.y - at.z, at.x), Vector3(wide, at.y + at.z, at.x), Vector3(-wide, at.y + at.z, at.x)]


## Four corners, turned so that they are seen from `out`.
static func face(sketch: MeshSketch, corners: Array[Vector3], out: Vector3, color: Color) -> void:
	var normal: Vector3 = (corners[2] - corners[0]).cross(corners[1] - corners[0])
	if normal.length_squared() < 1e-14:
		normal = (corners[3] - corners[0]).cross(corners[2] - corners[0])
	if normal.dot(out) < 0.0:
		sketch.quad(corners[3], corners[2], corners[1], corners[0], color)
	else:
		sketch.quad(corners[0], corners[1], corners[2], corners[3], color)
