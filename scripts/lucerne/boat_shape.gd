class_name BoatShape
extends RefCounted
## Flat-bottomed lake boat of thick planks, as they were built on the Swiss
## lakes: both ends rise and end in a narrow board, floor boards lie dry over
## the ribs, a rail runs around the rim. Drawn into a MeshSketch.

## Pieces from bow to stern, planks up each side and across the bottom.
const PIECES: int = 14
const STRAKES: int = 3
const BOTTOM: int = 4
const THICK: float = 0.030
## Heights as shares of the boat's height, seen from `at`.
const KEEL: float = -0.25
const RIM: float = 0.80
const THWART: float = 0.56
## Floor boards over the bottom, metres.
const DRY: float = 0.110
## Rowing benches as shares of the length; the oarsman sits on the second.
const THWARTS: Array[float] = [-0.24, 0.055, 0.29]


## size: width, height, length. The bow points along -z.
static func draw(sketch: MeshSketch, at: Vector3, turn: Basis, size: Vector3, rng: RandomNumberGenerator) -> void:
	var here := Transform3D(turn, at)
	var ahead: Vector3 = turn.z
	for side: float in [-1.0, 1.0]:
		for k: int in STRAKES:
			var tone: Color = BuildingParts.shade(BuildingParts.OLD_LOG, rng, 0.16)
			for i: int in PIECES:
				_strake(sketch, here, size, side, k, i, tone)
		for i: int in PIECES:
			var a: Vector3 = here * (_side(size, _t(i), 1.0, side) + Vector3(-side * THICK * 0.5, 0.012, 0))
			var b: Vector3 = here * (_side(size, _t(i + 1), 1.0, side) + Vector3(-side * THICK * 0.5, 0.012, 0))
			_beam(sketch, a, b, Vector2(0.066, 0.040), turn.y, BuildingParts.PLANK * (0.95 if i % 5 else 0.85))
	sketch.grain = ahead
	for k: int in BOTTOM:
		var tone: Color = BuildingParts.shade(BuildingParts.OLD_LOG, rng, 0.14)
		var dry: Color = BuildingParts.shade(BuildingParts.PLANK, rng, 0.16) * 0.85
		for i: int in PIECES:
			_bottom(sketch, here, size, k, i, tone, dry)
	sketch.grain = Vector3.ZERO
	for end: float in [-1.0, 1.0]:
		_close_end(sketch, here, size, end, rng)
	_ribs(sketch, here, size, rng)
	for z: float in THWARTS:
		var wide: float = _side(size, z * 2.0, 0.72, 1.0).x * 2.0 - 0.02
		var y: float = size.y * THWART - 0.0225
		sketch.box(here * Vector3(0, y, z * size.z), Vector3(wide, 0.045, 0.27), BuildingParts.shade(BuildingParts.PLANK, rng, 0.12), turn)
		for side: float in [-1.0, 1.0]:  # it rests on a small knee
			sketch.box(here * Vector3(side * (wide * 0.5 - 0.05), y - 0.065, z * size.z), Vector3(0.07, 0.085, 0.09), BuildingParts.OLD_LOG, turn)


static func _t(i: int) -> float:
	return float(i) / PIECES * 2.0 - 1.0


## Height of the bottom: flat amidships, rising to both ends.
static func _lift(size: Vector3, t: float) -> float:
	return size.y * (0.78 * pow(absf(t), 3.0) + 0.04 * absf(t))


## A point on the outside; up: 0 = bottom edge, 1 = rim; t: -1 = bow, 1 = stern.
static func _side(size: Vector3, t: float, up: float, side: float) -> Vector3:
	var full: float = pow(maxf(1.0 - pow(absf(t), 2.7), 0.0), 0.80)
	var low: float = lerpf(size.x * 0.055, size.x * 0.375, full)
	var high: float = lerpf(size.x * 0.105, size.x * 0.5, full)
	var bottom: float = size.y * KEEL + _lift(size, t)
	var rim: float = size.y * RIM + size.y * 0.52 * pow(absf(t), 2.6)
	return Vector3(side * (lerpf(low, high, up) + 0.035 * sin(up * PI) * full), lerpf(bottom, rim, up), t * size.z * 0.5 * (1.0 + 0.02 * up))


static func _strake(sketch: MeshSketch, here: Transform3D, size: Vector3, side: float, k: int, i: int, tone: Color) -> void:
	var points: Array[Vector3] = []
	# Every plank laps a little over the one below.
	for up: Vector2 in [Vector2(float(k) / STRAKES, 0.016), Vector2(float(k + 1) / STRAKES, 0.0)]:
		for t: float in [_t(i), _t(i + 1)]:
			points.append(_side(size, t, up.x, side) + Vector3(side * up.y, 0, 0))
	var into := Vector3(-side * THICK, 0, 0)
	sketch.grain = here.basis * (points[1] - points[0])
	var shade: float = 0.78 + 0.10 * k
	_face(sketch, here, [points[0], points[1], points[3], points[2]], Vector3(side, 0, 0), tone * shade)
	_face(sketch, here, [points[0] + into, points[1] + into, points[3] + into, points[2] + into], Vector3(-side, 0, 0), tone * (shade + 0.10))
	_face(sketch, here, [points[0], points[1], points[1] + into, points[0] + into], Vector3.DOWN, tone * 0.5)
	# The upper edge shows inside, under the next plank.
	_face(sketch, here, [points[2], points[3], points[3] + into, points[2] + into], Vector3.UP, tone * shade)
	sketch.grain = Vector3.ZERO


static func _bottom(sketch: MeshSketch, here: Transform3D, size: Vector3, k: int, i: int, tone: Color, dry: Color) -> void:
	var under: Array[Vector3] = []
	var over: Array[Vector3] = []
	for t: float in [_t(i), _t(i + 1)]:
		var edge: Vector3 = _side(size, t, 0.0, 1.0)
		# The dry boards are as wide as the hull is at their height.
		var share: float = DRY / (size.y * (RIM - KEEL))
		var wide: float = _side(size, t, share, 1.0).x - THICK
		for u: float in [float(k) / BOTTOM * 2.0 - 1.0, float(k + 1) / BOTTOM * 2.0 - 1.0]:
			under.append(Vector3(edge.x * u, edge.y, edge.z))
			const GAP: float = 0.006
			over.append(Vector3(wide * u + (GAP if over.size() % 2 == 0 else -GAP), edge.y + DRY, edge.z))
	_face(sketch, here, [under[0], under[1], under[3], under[2]], Vector3.DOWN, tone * 0.7)
	_face(sketch, here, [over[0], over[1], over[3], over[2]], Vector3.UP, dry)
	# Between the boards it is dark.
	var deep := Vector3(0, -0.020, 0)
	var spread := Vector3(0.012, 0, 0)
	_face(sketch, here, [over[0] + deep - spread, over[1] + deep + spread, over[3] + deep + spread, over[2] + deep - spread], Vector3.UP, dry * 0.22)


## The board that closes bow and stern, and a small deck behind it.
static func _close_end(sketch: MeshSketch, here: Transform3D, size: Vector3, end: float, rng: RandomNumberGenerator) -> void:
	var tone: Color = BuildingParts.shade(BuildingParts.OLD_LOG, rng, 0.10)
	var corners: Array[Vector3] = [_side(size, end, 0.0, -1.0), _side(size, end, 0.0, 1.0), _side(size, end, 1.0, 1.0), _side(size, end, 1.0, -1.0)]
	var out := Vector3(0, 0, end)
	var outer: Array[Vector3] = []
	var inner: Array[Vector3] = []
	for p: Vector3 in corners:
		outer.append(p + Vector3(signf(p.x) * 0.016, 0, end * 0.012))
		inner.append(p - out * THICK)
	_face(sketch, here, outer, out, tone * 0.9)
	_face(sketch, here, inner, -out, tone)
	_face(sketch, here, [outer[3], outer[2], inner[2], inner[3]], Vector3.UP, tone * 1.1)
	_beam(sketch, here * (corners[3] + Vector3(0, 0.012, 0)), here * (corners[2] + Vector3(0, 0.012, 0)), Vector2(0.075, 0.045), here.basis.y, BuildingParts.PLANK * 0.9)
	# Three boards across the narrow end.
	for k: int in 3:
		var t: float = end * (0.955 - k * 0.055)
		var rim: Vector3 = _side(size, t, 0.86, 1.0)
		sketch.box(here * Vector3(0, rim.y, rim.z), Vector3(rim.x * 2.0 - THICK, 0.026, size.z * 0.0265), BuildingParts.shade(BuildingParts.PLANK, rng, 0.14), here.basis * Basis(Vector3.RIGHT, end * -0.20))


## Bent timbers inside: up both sides, hidden under the floor boards.
static func _ribs(sketch: MeshSketch, here: Transform3D, size: Vector3, rng: RandomNumberGenerator) -> void:
	var count: int = maxi(int(size.z / 0.62), 5)
	for i: int in count:
		var t: float = lerpf(-0.80, 0.80, float(i) / (count - 1))
		var tone: Color = BuildingParts.shade(BuildingParts.OLD_LOG, rng, 0.12) * 1.15
		tone.a = 0.0
		for side: float in [-1.0, 1.0]:
			var before: Vector3 = _side(size, t, 0.08, side) - Vector3(side * (THICK + 0.018), 0, 0)
			for up: float in [0.36, 0.68, 0.97]:
				var next: Vector3 = _side(size, t, up, side) - Vector3(side * (THICK + 0.018), 0, 0)
				_beam(sketch, here * before, here * next, Vector2(0.050, 0.042), here.basis.z, tone)
				before = next


## A squared timber between two points. thick: along `flat` crosswise, and along it.
static func _beam(sketch: MeshSketch, a: Vector3, b: Vector3, thick: Vector2, up: Vector3, color: Color) -> void:
	var z: Vector3 = (b - a).normalized()
	var x: Vector3 = up.cross(z).normalized()
	sketch.box((a + b) * 0.5, Vector3(thick.x, thick.y, a.distance_to(b) + 0.008), color, Basis(x, z.cross(x), z))


static func _face(sketch: MeshSketch, here: Transform3D, points: Array[Vector3], out: Vector3, color: Color) -> void:
	color.a = 0.0
	if (points[2] - points[0]).cross(points[1] - points[0]).dot(out) > 0.0:
		sketch.quad(here * points[0], here * points[1], here * points[2], here * points[3], color)
	else:
		sketch.quad(here * points[3], here * points[2], here * points[1], here * points[0], color)
