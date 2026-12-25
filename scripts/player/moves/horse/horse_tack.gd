class_name HorseTack
extends RefCounted
## Saddle, cloth and bridle of a riding horse of about 1478.

const LEATHER := Color(0.150, 0.066, 0.028)
const DARK_LEATHER := HorseBody.REIN
const WOOL := Color(0.050, 0.085, 0.130)
const WOOL_EDGE := Color(0.480, 0.330, 0.120)
const IRON := Color(0.20, 0.20, 0.20)


# --- Saddle ---------------------------------------------------------------------------

static func _leather(c: AnimalSketch.SkinPoint, color: Color, gloss: float = 0.35) -> void:
	c.base = color
	c.second = color * 0.55
	c.amount = 0.35
	c.kind = AnimalSketch.PLAIN
	c.gloss = gloss
	c.sheen = 0.0
	c.thin = 0.0
	c.size = 0.004
	c.part = AnimalSketch.SPINE
	c.share = 0.0


## Ring position for a place along the back, metres.
static func _ring_at(skin: BodySkin, z: float) -> float:
	var ring: float = 1.0
	while ring < 10.0 and skin.middle(ring).z > z:
		ring += 0.02
	return ring


static func _over(skin: BodySkin, z: float, angle: float, out: float) -> Vector3:
	var ring: float = _ring_at(skin, z)
	var at: Vector3 = skin.point(ring, angle)
	return at + (at - skin.middle(ring)).normalized() * out


## A saddle with high boards in front and behind, on a woollen cloth.
static func saddle(sketch: AnimalSketch, skin: BodySkin, simple: bool) -> void:
	var fine: int = 1 if simple else 2
	# Cloth.
	sketch.sheet(7 * fine, 13 * fine, false, func(c: AnimalSketch.SkinPoint, row: int, column: int) -> void:
		var v: float = float(row) / (7 * fine - 1)
		var u: float = float(column) / (13 * fine - 1) * 2.0 - 1.0
		_leather(c, WOOL, 0.05)
		c.at = _over(skin, lerpf(-0.345, 0.205, v), u * 1.22, 0.018 + 0.004 * sin(v * 19.0) * absf(u))
		c.uv = Vector2(u * 0.6, v * 0.6)
		var rim: float = maxf(absf(u), absf(v * 2.0 - 1.0))
		c.blend(WOOL_EDGE, smoothstep(0.84, 0.86, rim) * smoothstep(0.95, 0.93, rim)), Vector3.UP)
	# Flaps on both sides.
	for side: float in [-1.0, 1.0]:
		sketch.sheet(5 * fine, 6 * fine, false, func(c: AnimalSketch.SkinPoint, row: int, column: int) -> void:
			var v: float = float(row) / (5 * fine - 1)
			var down: float = float(column) / (6 * fine - 1)
			_leather(c, LEATHER)
			var narrow: float = lerpf(1.0, 0.72, down * down)
			c.at = _over(skin, -0.13 + (v - 0.5) * 0.36 * narrow, side * lerpf(0.35, 1.72, down), 0.036 - 0.008 * down)
			c.uv = Vector2(v, down) * 0.4
			c.blend(DARK_LEATHER, 0.7 * smoothstep(0.86, 1.0, maxf(absf(v * 2.0 - 1.0), down))), Vector3(side, 0.3, 0))
	# Seat: rises to a board in front and a wider one behind.
	var rows: int = 9 * fine
	var columns: int = 9 * fine
	for under: bool in [false, true]:
		sketch.sheet(rows, columns, false, func(c: AnimalSketch.SkinPoint, row: int, column: int) -> void:
			var v: float = float(row) / (rows - 1)
			var u: float = float(column) / (columns - 1) * 2.0 - 1.0
			_leather(c, LEATHER * 1.25, 0.5)
			var front: float = smoothstep(0.24, 0.0, v)
			var back: float = smoothstep(0.70, 1.0, v)
			var z: float = lerpf(-0.285, 0.165, v)
			var at: Vector3 = _over(skin, z, u * lerpf(0.52, 0.72, back), 0.040)
			var high: float = (0.125 * front * (1.0 - 0.75 * u * u) + 0.150 * back * (1.0 - 0.62 * u * u))
			c.at = at + Vector3(0, high - (0.022 if under else 0.0), 0.05 * back * back - 0.03 * front * front)
			c.uv = Vector2(u * 0.3, v * 0.5)
			c.blend(DARK_LEATHER, 0.75 * maxf(smoothstep(0.9, 1.0, absf(u)), maxf(smoothstep(0.05, 0.0, v), smoothstep(0.95, 1.0, v)))), Vector3.DOWN if under else Vector3.UP)
	# Girth, and a strap round the chest.
	sketch.sheet(3, 16 * fine, true, func(c: AnimalSketch.SkinPoint, row: int, column: int) -> void:
		_leather(c, DARK_LEATHER)
		c.at = _over(skin, -0.165 + (row - 1) * 0.036, TAU * column / (16.0 * fine), 0.011 if row == 1 else 0.004)
		c.uv = Vector2(column * 0.06, row * 0.03))
	for side: float in [-1.0, 1.0]:
		var foot: Vector3 = HorseBody.STIRRUP * Vector3(side, 1, 1)
		var from: Vector3 = _over(skin, -0.150, side * 0.95, 0.050)
		_strap(sketch, PackedVector3Array([from, from.lerp(foot, 0.5) + Vector3(side * 0.02, 0.05, 0), foot + Vector3(0, 0.125, 0)]), 0.013, 0.004, DARK_LEATHER, 0.0, simple)
		# The iron: a bow over the foot and a flat tread.
		var bow := PackedVector3Array()
		for i: int in 7:
			var a: float = lerpf(-0.15, PI + 0.15, i / 6.0)
			bow.append(foot + Vector3(cos(a) * 0.060, 0.012 + sin(a) * 0.115, 0))
		_strap(sketch, bow, 0.006, 0.005, IRON, 0.0, simple, 0.65)
		_strap(sketch, PackedVector3Array([foot + Vector3(-0.062, -0.004, 0), foot + Vector3(0, -0.006, 0), foot + Vector3(0.062, -0.004, 0)]), 0.017, 0.004, IRON, 0.0, simple, 0.65)


static func _strap(sketch: AnimalSketch, points: PackedVector3Array, wide: float, thick: float, color: Color, share: float, simple: bool, gloss: float = 0.35) -> void:
	var a := PackedFloat32Array()
	var b := PackedFloat32Array()
	var shares := PackedFloat32Array()
	for i: int in points.size():
		a.append(thick)
		b.append(wide)
		shares.append(share)
	# Levelled bars are wide along z, hanging ones as well.
	sketch.tube(points, a, AnimalSketch.SPINE, shares, func(c: AnimalSketch.SkinPoint, _along: float, _angle: float) -> void:
		var own: float = c.share
		_leather(c, color, gloss)
		c.share = own, 4 if simple else 7, 1 if simple else 3, b)


# --- Bridle ---------------------------------------------------------------------------

static func bridle(sketch: AnimalSketch, skin: BodySkin, simple: bool) -> void:
	var sides: int = 10 if simple else 24
	# Around nose, brow and throat: [ring in front, ring behind].
	for band: Vector2 in [Vector2(19.35, 19.0), Vector2(15.75, 15.35)]:
		sketch.sheet(3, sides, true, func(c: AnimalSketch.SkinPoint, row: int, column: int) -> void:
			var angle: float = TAU * column / sides
			var ring: float = lerpf(band.x, band.y, 0.5 - 0.5 * cos(angle)) + (row - 1) * 0.11
			_leather(c, DARK_LEATHER)
			c.share = 2.0
			var at: Vector3 = skin.point(ring, angle)
			var out: Vector3 = (at - skin.middle(ring)).normalized()
			c.at = at + out * (0.0135 if row == 1 else 0.008)
			c.uv = Vector2(angle, row) * 0.03)
	for side: float in [-1.0, 1.0]:
		var bit: Vector3 = HorseBody.BIT * Vector3(side, 1, 1)
		# Cheek strap from behind the ears down to the bit.
		var cheek := PackedVector3Array()
		for step: Array in [[15.45, 0.05], [15.6, 0.75], [16.6, 1.45], [17.8, 1.55], [19.0, 1.65]]:
			var at: Vector3 = skin.point(step[0], float(step[1]) * side)
			cheek.append(at + (at - skin.middle(step[0])).normalized() * 0.012)
		cheek.append(bit + Vector3(0, 0.012, 0.004))
		_strap(sketch, cheek, 0.0095, 0.0045, DARK_LEATHER, 2.0, simple)
		var ring_points := PackedVector3Array()
		for i: int in 9:
			var a: float = TAU * i / 8.0
			ring_points.append(bit + Vector3(0, sin(a), cos(a)) * 0.026)
		_strap(sketch, ring_points, 0.0036, 0.0036, IRON * 1.6, 2.0, simple, 0.7)
	_strap(sketch, PackedVector3Array([HorseBody.BIT * Vector3(-1, 1, 1), HorseBody.BIT * Vector3(0, 1, 1), HorseBody.BIT]), 0.006, 0.006, IRON * 1.4, 2.0, simple, 0.7)
