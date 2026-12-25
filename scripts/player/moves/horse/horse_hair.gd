class_name HorseHair
extends RefCounted
## Mane, forelock and tail as a few large locks, like the hair of the people.
## The mane parts on the crest: most of it falls to the left, some to the right.

## Locks along the crest and in the tail, near and from afar.
const MANE: Vector2i = Vector2i(40, 12)
const TAIL: Vector2i = Vector2i(34, 9)
## How far loose hair is thrown about, 0-1 at its tip, see `mane_swings` in animal.gdshader.
const LOOSE: float = 1.0
## Ring positions of the first lock at the withers and the last at the poll.
const FROM: float = 9.4
const TO: float = 15.1

var _sketch: AnimalSketch
var _skin: BodySkin
var _coat: HorsePlan.Coat
var _simple: bool


func _init(sketch: AnimalSketch, skin: BodySkin, coat: HorsePlan.Coat, simple: bool) -> void:
	_sketch = sketch
	_skin = skin
	_coat = coat
	_simple = simple


func grow() -> void:
	_mane()
	_forelock()
	_tail()


func _dice(i: int, k: float) -> float:
	return fposmod(i * 0.618034 + k * 0.371, 1.0)


func _mane() -> void:
	_bed()
	var many: int = MANE.y if _simple else MANE.x
	for i: int in many:
		var t: float = float(i) / (many - 1)
		var ring: float = lerpf(FROM, TO, t)
		var long: float = lerpf(15.0, 33.0, sin(PI * clampf(0.12 + 0.80 * t, 0.0, 1.0))) * lerpf(0.82, 1.12, _dice(i, 1.0))
		_fall(ring, -1.0, long, _dice(i, 2.0))
		if i % 3 != 1:
			_fall(ring + 0.08, 1.0, long * 0.66, _dice(i, 3.0))


## Dark ground under the locks, so that no neck shows between them.
func _bed() -> void:
	var rows: int = 8 if _simple else 26
	var columns: int = 5 if _simple else 11
	_sketch.sheet(rows, columns, false, func(c: AnimalSketch.SkinPoint, row: int, column: int) -> void:
		var t: float = float(row) / (rows - 1)
		var u: float = float(column) / (columns - 1) * 2.0 - 1.0
		var ring: float = lerpf(FROM, TO, t)
		var ends: float = sin(PI * clampf(0.04 + 0.92 * t, 0.0, 1.0))
		var at: Vector3 = _skin.point(ring, u * (0.85 if u < 0.0 else 0.80) * lerpf(0.3, 1.0, ends))
		var out: Vector3 = (at - _skin.middle(ring)).normalized()
		c.at = at + out * lerpf(0.014, -0.004, u * u)
		Beasts._fur(c, _coat.mane, 0.6, 0.4)
		c.part = AnimalSketch.SPINE
		c.share = clampf(_skin._value(ring, 4), 0.0, 2.0)
		c.folded = Vector3(0, 0, c.share)
		c.uv = Vector2(u * 0.1, t * 0.7)
		c.size = 0.003, Vector3.UP)


## One lock from the crest down along the neck.
func _fall(ring: float, side: float, long: float, luck: float) -> void:
	var top: Vector3 = _skin.point(ring, 0.0)
	var up: Vector3 = (top - _skin.middle(ring)).normalized()
	var points := PackedVector3Array([top - up * 0.012 - Vector3(side * 0.012, 0, 0), top + up * 0.016 + Vector3(side * 0.020, 0, 0)])
	const STEPS: int = 4
	for k: int in STEPS:
		var down: float = long * 0.01 * (k + 1) / STEPS
		var angle: float = 0.25
		var at: Vector3 = _skin.point(ring, angle * side)
		while angle < 2.0 and at.y > top.y - down:
			angle += 0.08
			at = _skin.point(ring, angle * side)
		var out: Vector3 = (at - _skin.middle(ring)).normalized()
		# A slight wave, and the tips stand off a little.
		points.append(at + out * (0.013 + 0.010 * luck + 0.004 * k) + Vector3(0, 0, (0.10 + 0.16 * luck) * down + 0.010 * sin(k * 1.9 + luck * 6.0)))
	var wide: float = lerpf(2.3, 3.3, luck) * (2.2 if _simple else 1.0)
	_lock(points, [0.7, 1.0, 1.05, 0.95, 0.66, 0.06], wide, 0.85, AnimalSketch.SPINE, clampf(_skin._value(ring, 4), 0.0, 2.0), luck)


func _forelock() -> void:
	for i: int in (2 if _simple else 6):
		var x: float = (i - (0.5 if _simple else 2.5)) * (2.2 if _simple else 1.1)
		var luck: float = _dice(i, 5.0)
		var points := PackedVector3Array([_skin.point(15.3, 0.10 * x) + Vector3(0, 0.004, 0.01)])
		for k: int in 4:
			var ring: float = 15.75 + k * lerpf(0.42, 0.56, luck)
			var at: Vector3 = _skin.point(ring, 0.11 * x * (1.0 + 0.25 * k))
			points.append(at + (at - _skin.middle(ring)).normalized() * (0.016 - 0.002 * k))
		_lock(points, [0.8, 1.05, 1.0, 0.7, 0.06], 1.9, 0.8, AnimalSketch.SPINE, 2.0, luck)


## Falls from the dock in a full, long brush; the outer locks lie over the inner ones.
func _tail() -> void:
	var many: int = TAIL.y if _simple else TAIL.x
	for i: int in many:
		var luck: float = _dice(i, 7.0)
		var a: float = i * 2.39996
		var out: float = sqrt((i + 0.5) / many)
		var x: float = sin(a) * out
		var back: float = cos(a) * out
		# The lower the root, the shorter the way down.
		var start: float = _dice(i, 9.0) * 0.55
		var root := Vector3(x * 3.2, lerpf(133.0, 112.0, start), lerpf(80.0, 87.5, start) + back * 2.6)
		var end: float = lerpf(33.0, 60.0, luck * luck) + 10.0 * out * out
		var points := PackedVector3Array([root * 0.01])
		for k: int in range(1, 6):
			var t: float = k / 5.0
			var full: float = sin(PI * clampf(0.10 + 0.72 * t, 0.0, 1.0))
			points.append(Vector3(x * lerpf(3.0, 11.5, full), lerpf(root.y, end, pow(t, 1.15)), 88.5 + back * lerpf(3.0, 8.0, full) + 1.6 * sin(t * 4.0 + luck * 5.0) - 3.0 * t) * 0.01)
		var tone: float = clampf(0.25 + 0.5 * luck + 0.25 * back, 0.0, 1.0)
		_lock(points, [0.7, 1.0, 1.25, 1.2, 0.85, 0.08], (5.2 if _simple else 2.7) * lerpf(0.85, 1.2, luck), 1.3, AnimalSketch.TAIL, -1.0, tone)


## share: place along the neck; -1 = tail, there it follows from the length.
func _lock(points: PackedVector3Array, shape: Array, wide: float, thick: float, part: int, share: float, luck: float) -> void:
	var broad := PackedFloat32Array()
	var flat := PackedFloat32Array()
	var shares := PackedFloat32Array()
	for i: int in shape.size():
		broad.append(float(shape[i]) * wide * 0.01)
		flat.append(float(shape[i]) * thick * 0.01)
		shares.append(clampf((1.34 - points[i].y) / 1.0, 0.02, 1.0) if share < 0.0 else share)
	var tone: Color = _coat.mane.lerp(_coat.mane_light, luck * luck * 0.8)
	# On the neck the broad side runs along it, in the tail across.
	var on_neck: bool = share >= 0.0 and share < 2.0
	_sketch.tube(points, flat if on_neck else broad, part, shares, func(c: AnimalSketch.SkinPoint, along: float, angle: float) -> void:
		Beasts._fur(c, tone * lerpf(0.72, 1.18, smoothstep(0.0, 0.5, along)), 0.45, 0.45)
		c.gloss = 0.22
		c.size = 0.003
		c.folded = Vector3(LOOSE * smoothstep(0.25, 1.0, along), 0.0, -1.0)
		c.base *= 0.86 + 0.18 * absf(cos(angle)), 5 if _simple else 6, 1 if _simple else 2, broad if on_neck else flat)
