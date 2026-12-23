class_name HorsePlan
extends RefCounted
## Measures and coat of a small, slender horse of the late Middle Ages in the
## Alps: about 145 cm at the withers, with saddle, bridle, mane and tail.
## Built with the tools of scripts/life/models.

const LEATHER := Color(0.135, 0.058, 0.024)
const DARK_LEATHER := HorseBody.REIN
const WOOL := Color(0.330, 0.045, 0.030)
const WOOL_EDGE := Color(0.560, 0.430, 0.210)
const IRON := Color(0.20, 0.20, 0.20)


static func plan() -> BeastPlan:
	var p := BeastPlan.new()
	p.square = 2.2
	p.rings = [
		[82.5, 116.0, 6.0, 6.0, 0.0], [80.0, 115.0, 14.5, 12.0, 0.0, 0.05], [73.0, 114.0, 21.5, 18.5, 0.0, 0.08], [59.0, 115.5, 25.2, 23.5, 0.0, 0.10], [37.0, 114.5, 24.8, 25.0, 0.0, 0.0], [9.0, 109.5, 27.5, 27.0, 0.0, -0.10], [-19.0, 109.5, 30.5, 25.0, 0.0, -0.14],
		[-38.0, 113.0, 31.5, 20.0, 0.03, -0.20], [-54.0, 119.0, 26.0, 14.5, 0.20, -0.20], [-67.0, 129.0, 20.5, 10.3, 0.48], [-79.0, 143.0, 16.0, 8.2, 0.78], [-89.0, 156.5, 12.8, 7.3, 1.10], [-96.5, 165.5, 10.6, 7.6, 1.5],
		[-104.0, 166.5, 11.2, 8.9, 2.0], [-113.0, 159.0, 11.0, 7.8, 2.0], [-123.5, 149.0, 8.0, 5.5, 2.0], [-133.0, 140.0, 6.5, 4.8, 2.0], [-139.0, 134.5, 6.0, 5.1, 2.0], [-143.0, 131.0, 3.4, 3.8, 2.0]]
	p.neck_ring = 7.9
	p.skull_ring = 11.9
	p.neck_bends = 1.30
	p.front = [Vector3(11.5, 104.0, -47.0), Vector3(14.0, 82.0, -34.0), Vector3(12.0, 45.0, -38.5), Vector3(11.5, 8.0, -39.5)]
	p.hind = [Vector3(12.0, 112.0, 55.0), Vector3(16.5, 88.0, 41.0), Vector3(12.8, 57.0, 69.0), Vector3(12.0, 8.0, 64.0)]
	p.front_thick = [16.0, 14.0, 10.0, 6.2, 4.6, 2.9, 4.0]
	p.hind_thick = [25.0, 24.0, 16.5, 9.0, 6.0, 3.6, 4.2]
	p.leg_flat = Vector2(0.52, 0.80)
	p.hoof = true
	p.solid_hoof = true
	p.paw = 6.6
	p.stride = 155.0
	p.stride_run = 480.0
	p.eye_ring = 13.75
	p.eye_angle = 1.02
	p.eye_size = 2.5
	p.eye_out = Vector3(1.0, 0.14, -0.30)
	p.iris = Color(0.060, 0.026, 0.012)
	p.pupil = 0.72
	p.slit = -0.55
	p.ear_ring = 12.35
	p.ear_angle = 0.42
	p.ear_way = Vector3(0.20, 1.0, -0.16)
	p.ear_front = Vector3(0.45, 0.0, -1.0)
	p.ear_long = 15.5
	p.ear_wide = 7.2
	p.ear_round = 0.30
	p.ear_inside = Color(0.12, 0.070, 0.045)
	p.nose_size = Vector3.ZERO
	p.fur_long = 0.8
	p.tail_points = [[68.0, 134.0, 3.6], [77.5, 131.5, 4.0], [84.0, 121.5, 4.6], [87.0, 102.0, 6.0], [87.0, 80.0, 6.8], [86.0, 58.0, 5.8], [85.0, 41.0, 3.2], [84.5, 33.0, 0.5]]
	var bay := Color(0.128, 0.050, 0.024)
	var warm := Color(0.188, 0.082, 0.040)
	var black := Color(0.022, 0.016, 0.013)
	var white := Color(0.72, 0.68, 0.61)
	p.lid = Color(0.016, 0.012, 0.010)
	p.hoof_color = Color(0.085, 0.066, 0.050)
	p.tail_colors = [bay * 0.6, black, black * 1.4, black, black * 1.3, black, black]
	p.look = {&"tail_sway": 0.42, &"tail_speed": 0.17, &"tail_raised": 0.22, &"tail_curl": 0.05, &"leg_melts": 0.8, &"front_bend": 1.75, &"hind_bend": 0.95, &"hind_crouch": 0.9, &"step_high": 0.17,
		&"breath": 0.006, &"breaths": 0.25, &"air_front": Vector2(-0.52, -0.26), &"air_hind": Vector2(-0.62, 0.42), &"air_toes": 0.9, &"pattern_size": 0.06}
	p.bulge = func(at: Vector3, ring: float) -> float:
		# Withers, shoulder blade, chest, point of the hip, round croup; cheek, nostril, chin.
		return 3.2 * BirdPlan.spot(at, Vector3(0.0, 142.0, -33.0), Vector3(7.0, 8.0, 16.0), 0.8) \
				+ 1.4 * BirdPlan.spot(at, Vector3(17.0, 114.0, -41.0), Vector3(14.0, 24.0, 15.0), 1.0) \
				+ 2.0 * BirdPlan.spot(at, Vector3(9.0, 101.0, -62.0), Vector3(8.0, 11.0, 10.0), 0.8) \
				+ 1.0 * BirdPlan.spot(at, Vector3(17.0, 130.0, 40.0), Vector3(10.0, 9.0, 13.0), 1.0) \
				- 1.5 * BirdPlan.spot(at, Vector3(22.0, 119.0, 26.0), Vector3(14.0, 15.0, 12.0), 1.0) \
				- 1.2 * BirdPlan.spot(at, Vector3(10.0, 128.0, -58.0), Vector3(8.0, 15.0, 6.0), 0.8) \
				+ 1.5 * BirdPlan.spot(at, Vector3(7.0, 156.0, -103.5), Vector3(5.0, 8.0, 7.0), 0.8) \
				+ 0.9 * BirdPlan.spot(at, Vector3(4.6, 135.0, -141.0), Vector3(2.6, 3.2, 3.0), 0.7) \
				+ 0.9 * BirdPlan.spot(at, Vector3(0.0, 128.0, -134.5), Vector3(4.0, 3.0, 5.0), 0.7) \
				- 0.7 * smoothstep(13.6, 14.8, ring) * smoothstep(16.6, 15.6, ring) * smoothstep(3.0, 5.0, at.x)
	var muscles := HorseMuscles.new(p)
	# Barrel and upper legs: the colour hangs on the place alone, so no seam shows.
	var trunk := func(c: AnimalSketch.SkinPoint) -> void:
		var at: Vector3 = c.at * 100.0
		at.x = absf(at.x)
		Beasts._fur(c, bay, 0.62, 0.10)
		c.gloss = 0.42
		c.blend(warm, 0.60 * smoothstep(130.0, 94.0, at.y))
		c.blend(bay * 0.55, 0.55 * smoothstep(130.0, 142.0, at.y))
		c.blend(warm, 0.16 * smoothstep(0.2, 0.9, sin(at.z * 0.42) * sin(at.y * 0.47 + at.z * 0.11)))
	p.coat = func(c: AnimalSketch.SkinPoint, at: Vector3, ring: float, angle: float) -> void:
		if c.part == AnimalSketch.FRONT_LEG or c.part == AnimalSketch.HIND_LEG:
			trunk.call(c)
			return
		if ring < 7.4 and c.part == AnimalSketch.SPINE:
			muscles.melt(c, ring)
		if ring < 6.0:
			trunk.call(c)
			return
		Beasts._fur(c, bay, 0.62, 0.10)
		c.gloss = 0.42
		# Neck and head: light below, dark along the crest. Runs in from the trunk.
		c.blend(warm, lerpf(0.60 * smoothstep(130.0, 94.0, at.y), 0.45 * smoothstep(1.2, 2.4, angle), smoothstep(6.0, 8.0, ring)))
		c.blend(bay * 0.55, lerpf(0.55 * smoothstep(130.0, 142.0, at.y), 0.55 * smoothstep(0.55, 0.12, angle), smoothstep(6.0, 8.0, ring)))
		c.blend(warm, 0.16 * smoothstep(0.2, 0.9, sin(at.z * 0.42) * sin(at.y * 0.47 + at.z * 0.11)) * smoothstep(8.0, 6.0, ring))
		if ring > 12.4:
			c.amount *= 0.4
			# Dark muzzle, a star and a narrow blaze, the line of the mouth and the nostril.
			c.blend(black * 1.6, 0.92 * smoothstep(15.3, 16.6, ring))
			c.blend(warm, 0.4 * BirdPlan.spot(at, Vector3(5.0, 163.0, -113.0), Vector3(4.0, 3.0, 5.0), 0.6))
			c.blend(white, smoothstep(0.30, 0.18, angle * (1.0 + 0.4 * sin(at.y * 0.35))) * smoothstep(13.2, 13.7, ring) * smoothstep(16.2, 15.6, ring))
			c.blend(black * 0.3, 0.95 * BirdPlan.spot(at, Vector3(4.7, 135.2, -142.2), Vector3(1.6, 1.9, 1.7), 0.5))
			c.blend(black * 0.4, 0.8 * BirdPlan.spot(at, Vector3(3.6, 130.0, -138.0), Vector3(3.4, 0.55, 6.5), 0.5))
	p.leg_coat = func(c: AnimalSketch.SkinPoint, front: bool, share: float, _at: Vector3) -> void:
		muscles.melt(c, -1.0, front)
		trunk.call(c)
		c.blend(black * 1.3, smoothstep(1.25, 2.0, share))
		# One white sock behind is the usual kind of luck.
		if not front:
			c.blend(white, smoothstep(2.62, 2.72, share))
	p.extras = _dress
	return p


static func _dress(sketch: AnimalSketch, skin: BodySkin, simple: bool) -> void:
	_mane(sketch, skin, simple)
	_saddle(sketch, skin, simple)
	_bridle(sketch, skin, simple)


# --- Hair ---------------------------------------------------------------------------

## Locks that part on the crest and hang to the left, and a forelock.
static func _mane(sketch: AnimalSketch, skin: BodySkin, simple: bool) -> void:
	var many: int = 12 if simple else 46
	for i: int in many:
		var t: float = float(i) / (many - 1)
		var ring: float = lerpf(7.6, 12.45, t)
		var luck: float = fposmod(i * 0.618, 1.0)
		var side: float = -1.0
		var long: float = lerpf(0.75, 1.0, luck) * lerpf(17.0, 27.0, sin(clampf(t * 1.25, 0.0, 1.0) * PI * 0.62))
		_lock(sketch, skin, ring, side, long, (4.6 if simple else 1.75) * lerpf(0.8, 1.2, luck), luck, simple)
	for i: int in (2 if simple else 7):
		var luck: float = fposmod(i * 0.618 + 0.3, 1.0)
		var x: float = (i - (0.5 if simple else 3.0)) * (2.0 if simple else 0.75)
		var root: Vector3 = skin.point(12.7, 0.0) + Vector3(x, 0.4, 0.0) * 0.01
		var down: Vector3 = skin.point(13.8 + 0.5 * luck, 0.12 * x) + Vector3(0, 1.0, -0.6) * 0.01
		_hair(sketch, PackedVector3Array([root, root.lerp(down, 0.5) + Vector3(0, 0.018, -0.006), down]), [1.0, 0.85, 0.12], 2.0, 2.0, luck, simple)


static func _lock(sketch: AnimalSketch, skin: BodySkin, ring: float, side: float, long: float, thick: float, luck: float, simple: bool) -> void:
	var points := PackedVector3Array()
	var middle: Vector3 = skin.middle(ring)
	var top: Vector3 = skin.point(ring, 0.0)
	points.append(top - (top - middle).normalized() * 0.012)
	points.append(top + (top - middle).normalized() * 0.016 + Vector3(side * 0.022, 0, 0))
	# Down along the skin of the neck, a little further back with every step.
	for k: int in 3:
		var fall: float = long * 0.01 * (k + 1) / 3.0
		var want: Vector3 = top + Vector3(0, -fall, 0.10 * fall * (luck - 0.2))
		var angle: float = 0.30
		var at: Vector3 = skin.point(ring - 0.10 * k, angle * side)
		while angle < 2.2 and at.y > want.y:
			angle += 0.06
			at = skin.point(ring - 0.10 * k, angle * side)
		points.append(at + Vector3(side * (0.016 + 0.008 * luck), 0, want.z - top.z))
	var share: float = clampf(skin._value(ring, 4), 0.0, 2.0)
	_hair(sketch, points, [thick * 0.6, thick, thick, thick * 0.75, thick * 0.12], share, share, luck, simple)


static func _hair(sketch: AnimalSketch, points: PackedVector3Array, thick: Array, share_from: float, share_to: float, luck: float, simple: bool) -> void:
	var wide := PackedFloat32Array()
	var high := PackedFloat32Array()
	var shares := PackedFloat32Array()
	for i: int in thick.size():
		wide.append(float(thick[i]) * 0.0055)
		high.append(float(thick[i]) * 0.010)
		shares.append(lerpf(share_from, share_to, float(i) / (thick.size() - 1)))
	var tone: Color = Color(0.026, 0.018, 0.014).lerp(Color(0.085, 0.045, 0.022), luck * luck * 0.8)
	sketch.tube(points, wide, AnimalSketch.SPINE, shares, func(c: AnimalSketch.SkinPoint, _along: float, _angle: float) -> void:
		Beasts._fur(c, tone, 0.4, 0.6)
		c.gloss = 0.45
		c.size = 0.003, 4 if simple else 7, 1 if simple else 3, high)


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
	while ring < 9.0 and skin.middle(ring).z > z:
		ring += 0.02
	return ring


static func _over(skin: BodySkin, z: float, angle: float, out: float) -> Vector3:
	var ring: float = _ring_at(skin, z)
	var at: Vector3 = skin.point(ring, angle)
	return at + (at - skin.middle(ring)).normalized() * out


## A saddle with high boards in front and behind, on a woollen cloth.
static func _saddle(sketch: AnimalSketch, skin: BodySkin, simple: bool) -> void:
	var fine: int = 1 if simple else 2
	# Cloth.
	sketch.sheet(7 * fine, 13 * fine, false, func(c: AnimalSketch.SkinPoint, row: int, column: int) -> void:
		var v: float = float(row) / (7 * fine - 1)
		var u: float = float(column) / (13 * fine - 1) * 2.0 - 1.0
		_leather(c, WOOL, 0.05)
		c.at = _over(skin, lerpf(-0.355, 0.235, v), u * 1.42, 0.018 + 0.004 * sin(v * 19.0) * absf(u))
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

static func _bridle(sketch: AnimalSketch, skin: BodySkin, simple: bool) -> void:
	var sides: int = 10 if simple else 24
	# Around nose, brow and throat: [ring in front, ring behind].
	for band: Vector2 in [Vector2(15.45, 15.45), Vector2(13.25, 13.0)]:
		sketch.sheet(3, sides, true, func(c: AnimalSketch.SkinPoint, row: int, column: int) -> void:
			var angle: float = TAU * column / sides
			var ring: float = lerpf(band.x, band.y, 0.5 - 0.5 * cos(angle)) + (row - 1) * 0.085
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
		for step: Array in [[12.55, 0.05], [12.75, 0.75], [13.6, 1.30], [14.6, 1.45], [15.6, 1.62]]:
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
