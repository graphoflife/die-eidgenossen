class_name Turned
extends RefCounted
## Round things with a smooth skin: jugs, loaves, hams. A line of points
## (x = radius, y = height) is turned around the upright axis.

const SIDES: int = 14
const JUG: Array[Vector2] = [Vector2(0.0, 0.0), Vector2(0.050, 0.0), Vector2(0.072, 0.05), Vector2(0.080, 0.11), Vector2(0.066, 0.17), Vector2(0.040, 0.21), Vector2(0.038, 0.235), Vector2(0.050, 0.26), Vector2(0.036, 0.25), Vector2(0.0, 0.20)]
const LOAF: Array[Vector2] = [Vector2(0.0, -0.045), Vector2(0.10, -0.045), Vector2(0.135, -0.015), Vector2(0.125, 0.025), Vector2(0.08, 0.055), Vector2(0.0, 0.066)]
const HAM: Array[Vector2] = [Vector2(0.0, -0.40), Vector2(0.055, -0.385), Vector2(0.095, -0.33), Vector2(0.105, -0.26), Vector2(0.080, -0.17), Vector2(0.040, -0.08), Vector2(0.024, -0.03), Vector2(0.030, 0.0), Vector2(0.0, 0.006)]


static func draw(sketch: MeshSketch, place: Transform3D, line: Array[Vector2], color: Color) -> void:
	var before: float = sketch.piece
	sketch.piece = 8.0
	for k: int in line.size() - 1:
		var low: Vector2 = line[k]
		var high: Vector2 = line[k + 1]
		for i: int in SIDES:
			var a: Vector3 = _way(i)
			var b: Vector3 = _way(i + 1)
			var corners: Array[Vector3] = [_at(place, a, low), _at(place, b, low), _at(place, b, high), _at(place, a, high)]
			var out: Array[Vector3] = [_out(place, line, k, a), _out(place, line, k, b), _out(place, line, k + 1, b), _out(place, line, k + 1, a)]
			var tone: Array[Color] = [color, color, color]
			if low.x > 0.0:
				sketch.triangle(corners[0], corners[1], corners[2], [out[0], out[1], out[2]], tone)
			if high.x > 0.0:
				sketch.triangle(corners[0], corners[2], corners[3], [out[0], out[2], out[3]], tone)
	sketch.piece = before


## A jug with its handle.
static func jug(sketch: MeshSketch, foot: Vector3, color: Color, turn: float = 0.0) -> void:
	draw(sketch, Transform3D(Basis.IDENTITY, foot), JUG, color)
	var side: Vector3 = Basis(Vector3.UP, turn) * Vector3.RIGHT
	var last: Vector3 = foot + side * 0.046 + Vector3.UP * 0.235
	for bend: Vector2 in [Vector2(0.085, 0.235), Vector2(0.110, 0.19), Vector2(0.100, 0.13), Vector2(0.076, 0.10)]:
		var next: Vector3 = foot + side * bend.x + Vector3.UP * bend.y
		sketch.stick(last, next, 0.009, 0.009, 6, color)
		last = next


static func _way(i: int) -> Vector3:
	var angle: float = TAU * (i % SIDES) / SIDES
	return Vector3(cos(angle), 0, sin(angle))


static func _at(place: Transform3D, way: Vector3, p: Vector2) -> Vector3:
	return place * (way * p.x + Vector3.UP * p.y)


static func _out(place: Transform3D, line: Array[Vector2], k: int, way: Vector3) -> Vector3:
	var along: Vector2 = line[mini(k + 1, line.size() - 1)] - line[maxi(k - 1, 0)]
	return (place.basis * (way * along.y + Vector3.DOWN * along.x)).normalized()
