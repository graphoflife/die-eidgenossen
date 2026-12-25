class_name Shingles
extends RefCounted
## Roofs of split boards, nailed or laid in overlapping rows. Every board is
## its own piece, so the edges of the roof are as uneven as in real life.

## Distance between two rows, range of widths, how far a board overlaps.
var course: float = 0.42
var widths := Vector2(0.17, 0.34)
var overlap: float = 1.75
var thick: float = 0.026
var color := BuildingParts.SHINGLE
## How far the middle of the ridge has sunk with age.
var sag: float = 0.0

var _sketch: MeshSketch
## The single boards, which only show near by; the boarding below stays.
var _fine: MeshSketch
var _snow: MeshSketch
var _rng: RandomNumberGenerator


func _init(sketch: MeshSketch, snow: MeshSketch, rng: RandomNumberGenerator, fine: MeshSketch = null) -> void:
	_sketch = sketch
	_fine = fine if fine != null else sketch
	_snow = snow
	_rng = rng


## Both slopes of a roof. ridge = middle of the ridge, which runs along
## turn.z for `long` metres; slant = length of a slope, slope = its angle.
func draw(ridge: Vector3, turn: Basis, slope: float, slant: float, long: float) -> void:
	for side: float in [-1.0, 1.0]:
		var lie: Basis = turn * Basis(Vector3.BACK, -side * slope)
		_draw_slope(ridge, lie, side, slant, long)
	# Two boards cover the ridge, one reaching over the other.
	var parts: int = maxi(int(long / 1.4), 2)
	for side: float in [-1.0, 1.0]:
		var lie: Basis = turn * Basis(Vector3.BACK, -side * slope)
		for i: int in parts:
			var a: float = (float(i) / parts - 0.5) * long
			var b: float = (float(i + 1) / parts - 0.5) * long + 0.05
			var p: Vector3 = ridge + turn.z * a + _sunk(a, 0.0, long, slant)
			var q: Vector3 = ridge + turn.z * b + _sunk(b, 0.0, long, slant)
			var along: Vector3 = (q - p).normalized()
			var way := Basis(lie.x, along.cross(lie.x).normalized(), along)
			_sketch.box((p + q) * 0.5 + lie * Vector3(side * (0.075 - 0.02 * side), 0.084 + 0.014 * (i % 2), 0), Vector3(0.19, 0.028, p.distance_to(q)), BuildingParts.shade(color, _rng, 0.2), way)


func _sunk(z: float, along: float, long: float, slant: float) -> Vector3:
	return Vector3.DOWN * sag * (1.0 - pow(2.0 * z / long, 2.0)) * (1.0 - 0.6 * along / slant)


## Place on the slope: along = metres down from the ridge, z along the ridge.
func _at(ridge: Vector3, lie: Basis, side: float, along: float, z: float, long: float, slant: float, up: float = 0.0) -> Vector3:
	return ridge + lie * Vector3(side * along, up, z) + _sunk(z, along, long, slant)


func _draw_slope(ridge: Vector3, lie: Basis, side: float, slant: float, long: float) -> void:
	var rows: int = maxi(roundi(slant / course), 2)
	var step: float = slant / rows
	# The lower end lies on the row below.
	var tilt: float = side * 1.25 * thick / step
	# Seen on: top, sides and the lower end.
	var faces: int = 8 + 16 + 32 + (2 if side > 0.0 else 1)
	for row: int in rows:
		var z: float = -long * 0.5
		var lower: float = (row + 1) * step
		while z < long * 0.5 - 0.02:
			var wide: float = minf(_rng.randf_range(widths.x, widths.y), long * 0.5 - z)
			if long * 0.5 - z - wide < widths.x * 0.6:
				wide = long * 0.5 - z
			var tall: float = minf(step * overlap, lower) + 0.02
			var end: float = lower + _rng.randf_range(-0.03, 0.035) + (0.05 if _rng.randf() < 0.05 else 0.0)
			var lift: float = thick * 1.9 + _rng.randf_range(0.0, 0.008)
			# The short boards at the ridge turn around another middle; without this they sink into the row below.
			lift += absf(tilt) * (step * overlap + 0.02 - tall) * 0.5
			# Hardly turned: a board that reached over its neighbour would lie in one plane with it and flicker.
			var turn: Basis = lie * Basis.from_euler(Vector3(_rng.randf_range(-0.02, 0.02), _rng.randf_range(-0.011, 0.011), tilt))
			_fine.box(_at(ridge, lie, side, end - tall * 0.5, z + wide * 0.5, long, slant, lift), Vector3(tall, thick, wide - _rng.randf_range(0.012, 0.022)),
					BuildingParts.shade(color, _rng, 0.30), turn, faces + (4 if row == rows - 1 else 0))
			z += wide
	# Closed boarding below, and its edges.
	var parts: int = maxi(int(long / 1.7), 2)
	var n: Vector3 = lie.y
	_sketch.grain = lie.z
	for i: int in parts:
		var a: float = (float(i) / parts - 0.5) * long
		var b: float = (float(i + 1) / parts - 0.5) * long
		for half: int in 2:
			var from: float = half * slant * 0.5
			var to: float = (half + 1) * slant * 0.5
			var points: Array[Vector3] = [_at(ridge, lie, side, from, a, long, slant), _at(ridge, lie, side, from, b, long, slant), _at(ridge, lie, side, to, b, long, slant), _at(ridge, lie, side, to, a, long, slant)]
			_quad(points[0] - n * thick, points[1] - n * thick, points[2] - n * thick, points[3] - n * thick, -n, color * 0.8)
			_quad(points[0], points[1], points[2], points[3], n, color * 0.8)
			if half == 1:
				_quad(points[2], points[3], points[3] - n * thick, points[2] - n * thick, lie.x * side, color * 0.8)
			if i == 0:
				_quad(points[0], points[3], points[3] - n * thick, points[0] - n * thick, -lie.z, color * 0.8)
			if i == parts - 1:
				_quad(points[1], points[2], points[2] - n * thick, points[1] - n * thick, lie.z, color * 0.8)
	_sketch.grain = Vector3.ZERO
	if _snow == null:
		return
	for i: int in parts:
		var a: float = (float(i) / parts - 0.5) * long
		var b: float = (float(i + 1) / parts - 0.5) * long
		RoofSnow.patch(_snow, _at(ridge, lie, side, slant, a, long, slant, 0.02), _at(ridge, lie, side, slant, b, long, slant, 0.02),
				_at(ridge, lie, side, 0.0, b, long, slant, 0.02), _at(ridge, lie, side, 0.0, a, long, slant, 0.02), true, i == 0, i == parts - 1, _sketch.is_bent())


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3, tone: Color) -> void:
	tone.a = 0.0
	if (c - a).cross(b - a).dot(out) > 0.0:
		_sketch.quad(a, b, c, d, tone)
	else:
		_sketch.quad(b, a, d, c, tone)
