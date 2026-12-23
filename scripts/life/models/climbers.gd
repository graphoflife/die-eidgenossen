class_name Climbers
extends RefCounted
## Goat, chamois, ibex and deer: light hoofed animals with a high neck. All
## are painted 100 high at the withers and then brought to their own size.

enum Coat {CHESTNUT, WHITE, PIED, GREY}

const FRONT: int = AnimalSketch.FRONT_LEG
const HIND: int = AnimalSketch.HIND_LEG


## belly: how full it hangs; neck: how thick; leg: how thick; face: length of the face.
static func _body(belly: float, neck: float, leg: float, face: float = 1.0) -> HoofPlan:
	var p := HoofPlan.new()
	p.square = 2.15
	p.rings = [
		[57.0, 84.0, 3.0, 3.0, 0.0, 0.0, 0.0], [55.0, 84.0, 10.0, 6.6, 0.0, 0.1, 0.0], [48.0, 82.0, 15.5, 10.4, 0.0, 0.15, 0.0], [38.0, 80.0, 18.4, 12.6, 0.0, 0.1, 0.0], [24.0, 77.5, 21.0, 14.2, 0.0, -0.1, 0.0],
		[8.0, 75.0, 24.0, 16.6, 0.0, -0.25, 0.0], [-9.0, 74.8, 24.6, 15.6, 0.0, -0.22, 0.0], [-23.0, 76.5, 23.6, 12.8, 0.0, -0.1, 4.0], [-34.0, 80.5, 20.0, 10.4, 0.0, -0.1, 14.0], [-42.0, 87.5, 15.6, 8.2, 0.30, -0.1, 32.0],
		[-48.0, 96.5, 11.8, 6.4, 0.72, -0.05, 46.0], [-53.0, 106.5, 9.6, 5.5, 0.92, 0.0, 42.0], [-57.5, 115.0, 8.4, 5.1, 1.0, 0.05, 18.0]]
	for i: int in range(3, 7):
		p.rings[i][1] += (1.0 - belly) * 3.5
		p.rings[i][2] -= (1.0 - belly) * 3.5
		p.rings[i][3] *= lerpf(0.72, 1.0, belly)
	for i: int in range(8, 13):
		p.rings[i][2] *= lerpf(1.0, neck, minf(p.rings[i][4] * 3.0, 1.0))
		p.rings[i][3] *= lerpf(1.0, neck, minf(p.rings[i][4] * 3.0, 1.0))
	p.neck_ring = 8.8
	p.skull_ring = 12.5
	p.neck_bends = 2.3
	p.withers = Vector2(-32.0, 90.0)
	p.neck_long = 34.0
	p.graze_step = 9.0
	p.graze = Vector3(0.2, 0.70, 0.10)
	p.head_ring = 13
	p.poll = Vector2(-61.0, 126.5)
	p.head_hangs = 38.0
	p.head_ring_at(3.4, -6.4, 7.0, 5.3, 1.55, -10.0, 0.1)
	p.head_ring_at(8.0, -6.2, 6.8, 5.5, 2.0, -32.0, 0.15)
	p.head_ring_at(13.0, -5.7, 5.8, 4.7, 2.0, -38.0, 0.1)
	p.head_ring_at(13.0 + 5.5 * face, -5.0, 4.4, 3.4, 2.0, -40.0, 0.0)
	p.head_ring_at(13.0 + 11.0 * face, -4.6, 3.5, 2.75, 2.0, -40.0, 0.0)
	p.head_ring_at(13.0 + 14.6 * face, -4.5, 3.1, 2.75, 2.0, -38.0, 0.0)
	p.head_ring_at(13.0 + 16.8 * face, -4.7, 2.4, 2.3, 2.0, -38.0, 0.0)
	p.head_ring_at(13.0 + 17.8 * face, -4.8, 1.2, 1.2, 2.0, -38.0, 0.0)
	p.head_ring_at(13.0 + 18.1 * face, -4.8, 0.15, 0.15, 2.0, -38.0, 0.0)
	# Hip and sit bones, back, withers, neck.
	p.lump(Vector3(9.6, 96.0, 33.0), Vector3(10.4, 95.0, 29.5), 1.7, 1.6, 5.0)
	p.lump(Vector3(5.0, 88.0, 52.0), Vector3(5.4, 87.0, 53.0), 1.7, 1.5, 4.0)
	p.lump(Vector3(0, 96.6, 40.0), Vector3(0, 95.6, 54.0), 1.6, 1.6, 4.0)
	p.lump(Vector3(0, 98.2, -25.0), Vector3(0, 97.4, -6.0), 1.9, 1.3, 6.0)
	p.lump(Vector3(0, 97.2, 0.0), Vector3(0, 97.2, 36.0), 1.3, 1.3, 5.0)
	p.lump(Vector3(0, 98.0, -26.0), Vector3(0, 116.0, -46.0), 2.2, 2.4, 9.0)
	p.lump(Vector3(4.2, 100.0, -48.0), Vector3(7.4, 88.0, -34.0), 3.0 * neck, 3.8 * neck, 6.0)
	p.lump(Vector3(0, 62.0, -44.0), Vector3(0, 53.0, -32.0), 4.4, 4.0, 7.0).breast = true
	p.hollow(Vector3(18.8 - 3.0 * (1.0 - belly), 87.0, 21.0), Vector3(18.6 - 3.0 * (1.0 - belly), 80.0, 24.0), 4.6, 3.4, 6.0)
	p.hollow(Vector3(18.6 - 3.0 * (1.0 - belly), 78.0, -11.0), Vector3(18.0 - 3.0 * (1.0 - belly), 62.0, -13.0), 4.2, 3.6, 6.0)
	# Shoulder blade, upper arm, muscle behind it, elbow.
	p.lump(Vector3(6.0, 93.0, -22.0), Vector3(10.6, 71.0, -37.0), 3.4, 4.7, 5.0, FRONT, 0.05, 0.45)
	p.lump(Vector3(9.4, 69.0, -38.5), Vector3(8.6, 54.0, -27.5), 4.3, 4.0, 5.5, FRONT, 0.45, 0.85)
	p.lump(Vector3(10.2, 76.0, -22.0), Vector3(9.4, 57.0, -25.0), 5.0, 4.2, 5.0, FRONT, 0.22, 0.85)
	p.lump(Vector3(8.6, 54.0, -26.5), Vector3(8.0, 42.0, -28.4), 4.2 * leg, 2.7 * leg, 5.0, FRONT, 0.9, 1.0)
	# Thigh, buttock, knee fold, shank.
	p.lump(Vector3(8.6, 82.0, 39.0), Vector3(10.6, 61.0, 31.0), 8.0, 5.9, 5.5, HIND, 0.08, 0.72)
	p.lump(Vector3(5.8, 84.0, 49.0), Vector3(8.2, 58.0, 45.0), 5.0, 4.2, 6.0, HIND, 0.10, 0.75)
	p.lump(Vector3(9.8, 61.0, 28.5), Vector3(9.9, 57.0, 27.5), 4.4, 3.8, 5.5, HIND, 0.7, 0.85)
	p.lump(Vector3(9.4, 58.0, 32.0), Vector3(8.8, 44.0, 43.0), 5.0 * leg, 2.7 * leg, 5.0, HIND, 0.85, 1.0)
	p.lump(Vector3(9.2, 59.0, 25.0), Vector3(9.0, 55.0 + (1.0 - belly) * 4.0, 15.0), 2.0, 1.4, 5.0, HIND, 0.5, 0.0)
	var add := func(a: Vector3, b: Vector3, thick_a: float, thick_b: float, soft: float) -> void:
		p.lump(p.on_head(a.x, a.y, a.z), p.on_head(b.x, b.y, b.z), thick_a, thick_b, soft)
	var cut := func(a: Vector3, b: Vector3, thick_a: float, thick_b: float, soft: float) -> void:
		p.hollow(p.on_head(a.x, a.y, a.z), p.on_head(b.x, b.y, b.z), thick_a, thick_b, soft)
	var nose: float = 13.0 + 17.0 * face
	# Forehead, rim of the eye socket, cheek, jaw, bridge of the nose.
	add.call(Vector3(1.2, 4.0, -1.2), Vector3(2.0, 8.0, -1.0), 2.4, 2.2, 3.0)
	add.call(Vector3(4.5, 8.4, -2.4), Vector3(4.8, 11.0, -2.7), 1.3, 1.15, 2.0)
	add.call(Vector3(4.6, 12.8, -4.4), Vector3(4.2, 9.0, -6.0), 0.9, 0.9, 1.8)
	add.call(Vector3(3.2, 6.8, -9.4), Vector3(2.7, 13.0, -8.0), 2.6, 2.2, 3.0)
	add.call(Vector3(3.0, 4.0, -10.6), Vector3(2.4, 8.0, -11.0), 1.8, 1.5, 3.0)
	add.call(Vector3(0.9, 11.0, -0.9), Vector3(0.75, nose - 4.0, -1.8), 1.1, 1.0, 1.8)
	# Muzzle, nostrils, lips, chin.
	add.call(Vector3(1.0, nose - 1.4, -3.4), Vector3(1.6, nose - 2.0, -4.2), 1.9, 1.6, 1.6)
	cut.call(Vector3(1.3, nose + 1.4, -3.4), Vector3(2.4, nose - 0.4, -3.2), 0.62, 0.42, 0.5)
	cut.call(Vector3(2.4, nose - 0.4, -3.2), Vector3(3.0, nose - 2.0, -2.8), 0.42, 0.2, 0.5)
	add.call(Vector3(0.0, nose - 1.2, -6.6), Vector3(0.0, nose - 5.0, -7.0), 1.15, 1.2, 1.4)
	cut.call(Vector3(0.0, nose + 0.9, -5.6), Vector3(2.4, nose - 1.6, -5.7), 0.26, 0.24, 0.5)
	cut.call(Vector3(2.4, nose - 1.6, -5.7), Vector3(3.1, nose - 7.0, -5.7), 0.24, 0.18, 0.5)
	p.jaw_from = nose / 3.0 - 0.3
	p.mouth_up = -5.7
	p.eye_at = p.on_head(4.5, 10.4, -4.0)
	p.eye_size = 1.55
	p.eye_deep = 0.36
	p.eye_out = p.on_head(1.0, 0.30, 0.05) - p.on_head(0.0, 0.0, 0.0)
	p.lash = 1.1
	p.lid = Color(0.028, 0.021, 0.018)
	p.ear_at = p.on_head(4.4, 3.4, -4.2)
	p.ear_long = 13.5
	p.ear_wide = 6.0
	p.ear_round = 0.4
	p.front = [Vector3(6.6, 86.0, -25.0), Vector3(8.6, 52.5, -25.8), Vector3(7.6, 29.0, -29.8), Vector3(7.4, 9.4, -29.6)]
	p.hind = [Vector3(7.4, 82.0, 41.0), Vector3(9.8, 56.5, 27.5), Vector3(8.2, 36.5, 48.5), Vector3(8.0, 9.6, 45.0)]
	p.front_shape = [
		[1.10, 0.3, 4.3, 3.3], [1.30, 0.4, 3.6, 2.9], [1.60, 0.2, 2.8, 2.35], [1.84, 0.0, 2.35, 2.2], [2.0, -0.1, 2.5, 2.45], [2.16, 0.1, 2.1, 2.05], [2.40, 0.2, 1.75, 1.45], [2.70, 0.2, 1.7, 1.4],
		[2.90, 0.3, 2.1, 1.8], [3.04, 0.2, 2.3, 2.05], [3.35, 0.0, 1.9, 1.95], [3.75, 0.0, 2.3, 2.5], [3.95, 0.1, 2.6, 2.75]]
	p.hind_shape = [
		[1.22, 0.0, 5.0, 3.1], [1.45, 0.3, 3.7, 2.45], [1.68, 0.8, 2.8, 1.9], [1.86, 1.35, 2.9, 1.85], [2.0, 1.0, 3.1, 2.2], [2.14, 0.4, 2.6, 2.05], [2.38, 0.3, 2.0, 1.6], [2.70, 0.2, 1.85, 1.5],
		[2.90, 0.3, 2.2, 1.85], [3.04, 0.2, 2.4, 2.1], [3.35, 0.0, 1.95, 1.95], [3.75, 0.0, 2.3, 2.5], [3.95, 0.1, 2.6, 2.75]]
	for shape: Array in [p.front_shape, p.hind_shape]:
		for row: Array in shape:
			row[2] *= leg
			row[3] *= leg
	# A compact body: everything behind the shoulder moves forwards.
	const SHORT: float = 0.90
	for ring: Array in p.rings:
		ring[0] = _shorter(ring[0], SHORT)
	for lump: SculptSkin.Lump in p.lumps:
		lump.a.z = _shorter(lump.a.z, SHORT)
		lump.b.z = _shorter(lump.b.z, SHORT)
	for i: int in 4:
		p.hind[i].z = _shorter(p.hind[i].z, SHORT)
	p.hoof_long = 7.6
	p.hoof_wide = 3.1
	p.hoof_high = 5.4
	p.stride = 112.0
	p.stride_run = 270.0
	p.front_lying = [Vector2(-25.0, 44.0), Vector2(-20.0, 10.0), Vector2(-42.0, 5.0), Vector2(-23.0, 4.0)]
	p.hind_lying = [Vector2(35.0, 38.0), Vector2(14.0, 20.0), Vector2(36.0, 7.0), Vector2(12.0, 4.0)]
	p.tail_points = [[46.0, 95.0, 2.4], [51.0, 94.0, 2.6], [54.0, 88.0, 2.0], [54.5, 82.0, 0.7]]
	p.fur_long = 2.4
	p.look = {&"tail_sway": 0.25, &"tail_speed": 0.5, &"ear_flick": 0.5, &"front_bend": 1.5, &"hind_bend": 0.8, &"hind_crouch": 0.6, &"step_high": 0.18, &"stance_walk": 0.62, &"stance_run": 0.24,
		&"breath": 0.013, &"breaths": 0.45, &"sleek": 0.45, &"upright": 0.85, &"chew_wide": 0.009, &"shadow_slimmer": 0.004}
	return p


static func _shorter(z: float, share: float) -> float:
	return z if z < -20.0 else -20.0 + (z + 20.0) * share


## Nose, mouth and nostrils, for every coat.
static func _finish_face(c: AnimalSketch.SkinPoint, on: Vector3, nose: float, skin: Color) -> void:
	var tip: float = nose + 0.2
	var bare: float = smoothstep(tip - 1.7, tip - 0.9, on.y + 0.18 * on.x) * smoothstep(-5.4, -4.9, on.z)
	if bare > 0.5:
		BirdPlan.paint(c, skin, skin * 0.5, 0.35, AnimalSketch.WET_SKIN, 0.55)
	else:
		c.blend(skin, bare)
	c.blend(Color(0.014, 0.010, 0.009), 0.9 * smoothstep(0.42, 0.14, absf(on.z + 5.7)) * smoothstep(nose - 8.0, nose - 6.0, on.y))
	c.blend(Color(0.006, 0.004, 0.004), BirdPlan.spot(on, Vector3(1.9, nose + 0.1, -3.3), Vector3(0.8, 1.3, 0.55), 0.35))


static func _shade_folds(c: AnimalSketch.SkinPoint, at: Vector3) -> void:
	var fold: float = maxf(BirdPlan.spot(at, Vector3(2.6, 52.0, -27.0), Vector3(6.0, 6.0, 10.0), 0.8), BirdPlan.spot(at, Vector3(2.0, 64.0, 47.0), Vector3(4.0, 14.0, 7.0), 0.8))
	c.base *= 1.0 - 0.45 * fold


# --- Goat --------------------------------------------------------------------------

## Small farm goat, 62 cm; colours are plausible, no source found.
static func goat(coat: Coat, kid: bool = false) -> HoofPlan:
	var p: HoofPlan = _body(0.55 if kid else 1.0, 0.92, 1.12 if kid else 1.0, 0.72 if kid else 0.92)
	var main: Color = [Color(0.30, 0.125, 0.045), Color(0.70, 0.65, 0.55), Color(0.085, 0.060, 0.046), Color(0.215, 0.175, 0.140)][coat]
	var mark: Color = [Color(0.026, 0.019, 0.016), Color(0.60, 0.52, 0.40), Color(0.68, 0.63, 0.54), Color(0.045, 0.036, 0.031)][coat]
	var skin: Color = Color(0.30, 0.17, 0.14) if coat == Coat.WHITE else Color(0.045, 0.034, 0.031)
	var nose: float = 13.0 + 17.0 * (0.72 if kid else 0.92)
	p.iris = Color(0.30, 0.185, 0.055)
	p.pupil = 0.74
	p.slit = -1.0
	p.eye_size = 1.75 if kid else 1.55
	p.ear_way = Vector3(1.0, 0.16, -0.10) if not kid else Vector3(1.0, -0.10, 0.05)
	p.ear_front = Vector3(0.15, -0.1, -1.0)
	p.ear_inside = Color(0.46, 0.29, 0.22)
	p.hoof_color = Color(0.075, 0.058, 0.046)
	p.tail_points = [[46.0, 95.5, 2.8], [51.0, 100.0, 3.2], [55.0, 106.0, 2.6], [56.5, 112.0, 0.8]]
	p.tail_colors = [mark if coat != Coat.WHITE else main, mark if coat == Coat.CHESTNUT else main, main]
	p.look[&"pattern_size"] = 0.34
	p.look[&"tail_speed"] = 0.8
	p.coat = func(c: AnimalSketch.SkinPoint, at: Vector3, ring: float, angle: float) -> void:
		Beasts._fur(c, main, 0.58, 0.45)
		var on: Vector3 = p.from_head(at * p.grown) / p.grown
		var head: float = smoothstep(12.2, 13.2, ring)
		c.blend(main * 1.5, 0.25 * smoothstep(66.0, 54.0, at.y) * (1.0 - head))
		match coat:
			Coat.CHESTNUT, Coat.GREY:
				# Eel stripe, dark belly, striped face.
				c.blend(mark, smoothstep(0.24, 0.12, angle) * (1.0 - head) + smoothstep(2.55, 2.8, angle) * smoothstep(9.0, 8.0, ring))
				c.blend(mark, 0.85 * head * BirdPlan.spot(on, Vector3(2.8, 16.5, -3.6), Vector3(1.3, 7.5, 1.4), 0.4))
				c.blend(mark, 0.5 * head * smoothstep(nose - 5.0, nose - 2.0, on.y))
			Coat.PIED:
				# Dark in front, white behind, as some old goats of the Alps.
				var line: float = -4.0 + 3.0 * sin(at.y * 0.21) + 1.5 * sin(at.y * 0.53)
				c.blend(mark, smoothstep(line - 1.2, line + 1.2, at.z))
		if coat != Coat.WHITE:
			c.blend(Color(0.55, 0.45, 0.34), 0.35 * head * BirdPlan.spot(on, Vector3(3.8, 11.0, -1.9), Vector3(1.6, 2.6, 0.9), 0.5))
		_shade_folds(c, at)
		if head > 0.0:
			_finish_face(c, on, nose, skin)
	p.leg_coat = func(c: AnimalSketch.SkinPoint, front: bool, share: float, _at: Vector3) -> void:
		Beasts._fur(c, main, 0.58, 0.45)
		if coat == Coat.PIED:
			c.blend(mark, 0.0 if front else 1.0)
		elif coat != Coat.WHITE:
			c.blend(mark, smoothstep(1.4, 2.0, share))
	p.extras = func(sketch: AnimalSketch, _skin: BodySkin, simple: bool) -> void:
		if kid:
			return
		for side: float in [-1.0, 1.0]:
			var line: Array = []
			for at: Vector3 in [Vector3(1.9, 3.0, -0.6), Vector3(2.1, 1.0, 5.0), Vector3(2.8, -4.0, 11.5), Vector3(4.0, -12.0, 16.0), Vector3(5.4, -21.0, 17.0), Vector3(6.4, -28.0, 15.0)]:
				line.append(p.on_head(at.x * side * p.grown, at.y * p.grown, at.z * p.grown))
			Beasts._horn(sketch, line, [1.9 * p.grown, 1.8 * p.grown, 1.55 * p.grown, 1.2 * p.grown, 0.8 * p.grown, 0.12], Color(0.22, 0.17, 0.12), Color(0.10, 0.075, 0.06), simple, 0.55)
		_beard(sketch, p, nose, main if coat != Coat.CHESTNUT else mark * 1.6, 11.0, simple)
	p.scale_by(0.42 if kid else 0.64)
	return p


## Tufts of long hair under the chin.
static func _beard(sketch: AnimalSketch, p: HoofPlan, nose: float, color: Color, long: float, simple: bool) -> void:
	for i: int in (3 if simple else 12):
		var x: float = 0.9 * sin(i * 2.4)
		var t: float = nose - 5.4 + 2.6 * fposmod(i * 0.618, 1.0)
		var root: Vector3 = p.on_head(x * p.grown, t * p.grown, -7.4 * p.grown)
		var high: float = long * lerpf(0.65, 1.0, fposmod(i * 0.37, 1.0)) * p.grown
		sketch.tube(PackedVector3Array([root * 0.01, (root + Vector3(x * 0.3, -high * 0.5, 0.4)) * 0.01, (root + Vector3(x * 0.1, -high, high * 0.22)) * 0.01]), PackedFloat32Array([0.0062 * p.grown, 0.0068 * p.grown, 0.0005]), AnimalSketch.SPINE, PackedFloat32Array([2, 2, 2]),
				func(c: AnimalSketch.SkinPoint, _along: float, _angle: float) -> void:
					c.folded = Vector3(0, 1, 2)
					Beasts._fur(c, color * (0.8 + 0.4 * fposmod(i * 0.53, 1.0)), 0.5, 0.5), 4 if simple else 5, 2)


# --- Chamois --------------------------------------------------------------------------

## Red-brown in summer, nearly black in its long winter coat. 76 cm.
static func chamois(winter: bool) -> HoofPlan:
	var p: HoofPlan = _body(0.72 if winter else 0.55, 1.28 if winter else 1.05, 1.08 if winter else 1.0, 0.80)
	var main: Color = Color(0.040, 0.027, 0.021) if winter else Color(0.270, 0.140, 0.062)
	var dark := Color(0.026, 0.019, 0.016)
	var pale := Color(0.66, 0.54, 0.38)
	var nose: float = 26.6
	p.iris = Color(0.10, 0.052, 0.022)
	p.pupil = 0.7
	p.slit = -0.6
	p.ear_way = Vector3(0.42, 1.0, 0.22)
	p.ear_front = Vector3(0.65, 0.0, -1.0)
	p.ear_long = 14.0
	p.ear_wide = 5.6
	p.ear_round = 0.2
	p.ear_inside = Color(0.52, 0.42, 0.31)
	p.hoof_color = Color(0.040, 0.034, 0.030)
	p.tail_points = [[46.0, 94.0, 2.4], [50.0, 90.0, 2.2], [51.5, 83.0, 0.8]]
	p.tail_colors = [dark, dark, dark]
	p.fur_long = 3.6 if winter else 2.0
	p.coat = func(c: AnimalSketch.SkinPoint, at: Vector3, ring: float, angle: float) -> void:
		Beasts._fur(c, main, 0.5, 0.45)
		var on: Vector3 = p.from_head(at * p.grown) / p.grown
		var head: float = smoothstep(11.4, 13.0, ring)
		c.blend(pale, (0.75 if winter else 0.55) * smoothstep(2.45, 2.85, angle) * (1.0 - head) * smoothstep(9.5, 8.0, ring))
		c.blend(dark, smoothstep(0.22, 0.10, angle) * (1.0 - head))
		c.blend(dark, 0.4 * smoothstep(8.0, 10.0, ring) * (1.0 - head))
		# The pale mirror on the rump.
		c.blend(pale, smoothstep(1.4, 0.5, ring) * smoothstep(7.5, 5.5, at.x))
		# Pale face with a dark band from the ear over the eye to the nose.
		c.blend(pale, head * 0.95)
		c.blend(dark, head * maxf(BirdPlan.spot(on, Vector3(4.3, 9.6, -3.9), Vector3(2.4, 5.4, 1.9), 0.3), BirdPlan.spot(on, Vector3(3.0, 18.0, -3.8), Vector3(1.7, 7.5, 1.35), 0.3)))
		c.blend(main, head * smoothstep(5.5, 2.5, on.y))
		_shade_folds(c, at)
		if head > 0.0:
			_finish_face(c, on, nose, Color(0.030, 0.024, 0.022))
	p.leg_coat = func(c: AnimalSketch.SkinPoint, _front: bool, share: float, _at: Vector3) -> void:
		Beasts._fur(c, main.lerp(dark, smoothstep(1.1, 1.8, share)), 0.5, 0.45)
	p.extras = func(sketch: AnimalSketch, _skin: BodySkin, simple: bool) -> void:
		for side: float in [-1.0, 1.0]:
			var line: Array = []
			for at: Vector3 in [Vector3(1.7, 5.0, -0.4), Vector3(2.0, 3.6, 8.0), Vector3(2.6, 1.4, 16.0), Vector3(3.4, -1.4, 21.0), Vector3(4.0, -5.4, 21.6), Vector3(4.2, -7.6, 17.6)]:
				line.append(p.on_head(at.x * side * p.grown, at.y * p.grown, at.z * p.grown))
			Beasts._horn(sketch, line, [1.25 * p.grown, 1.05 * p.grown, 0.85 * p.grown, 0.65 * p.grown, 0.42 * p.grown, 0.06], Color(0.028, 0.022, 0.020), Color(0.020, 0.017, 0.015), simple, 0.35)
	p.look[&"shaggy"] = 1.0 if winter else 0.75
	p.look[&"sleek"] = 0.15
	p.scale_by(0.76)
	return p


# --- Ibex ----------------------------------------------------------------------------

## Buck 90 cm with horns of 75 cm, goat 72 cm with short ones.
static func ibex(buck: bool) -> HoofPlan:
	var p: HoofPlan = _body(1.0 if buck else 0.85, 1.42 if buck else 1.05, 1.22 if buck else 1.05, 0.74)
	var main: Color = Color(0.150, 0.088, 0.048) if buck else Color(0.270, 0.170, 0.092)
	var dark := Color(0.040, 0.026, 0.018)
	var pale := Color(0.56, 0.45, 0.32)
	var nose: float = 13.0 + 17.0 * 0.74
	p.iris = Color(0.27, 0.155, 0.045)
	p.pupil = 0.72
	p.slit = -1.0
	p.ear_way = Vector3(1.0, 0.42, 0.10)
	p.ear_long = 11.0
	p.ear_wide = 5.6
	p.ear_round = 0.5
	p.ear_inside = Color(0.52, 0.42, 0.31)
	p.hoof_color = Color(0.045, 0.036, 0.030)
	p.tail_points = [[46.0, 95.0, 2.2], [51.0, 95.0, 2.2], [55.0, 90.0, 0.8]]
	p.tail_colors = [dark, dark, dark]
	p.coat = func(c: AnimalSketch.SkinPoint, at: Vector3, ring: float, angle: float) -> void:
		Beasts._fur(c, main, 0.55, 0.5)
		var on: Vector3 = p.from_head(at * p.grown) / p.grown
		var head: float = smoothstep(12.2, 13.2, ring)
		c.blend(pale, 0.30 * BirdPlan.spot(at, Vector3(12.0, 80.0, 5.0), Vector3(16.0, 16.0, 30.0), 0.8))
		c.blend(pale, 0.95 * smoothstep(2.55, 2.85, angle) * smoothstep(8.6, 7.4, ring))
		c.blend(dark, 0.7 * BirdPlan.spot(at, Vector3(14.0, 57.0, -2.0), Vector3(9.0, 4.0, 26.0), 0.6))
		c.blend(dark, 0.6 * smoothstep(1.0, 2.2, angle) * smoothstep(7.4, 9.2, ring) * (1.0 - head))
		c.blend(pale, smoothstep(1.2, 0.5, ring) * 0.8)
		c.blend(main * 0.75, 0.4 * head * smoothstep(10.0, 18.0, on.y))
		c.blend(pale, 0.4 * head * smoothstep(nose - 4.5, nose - 2.5, on.y))
		_shade_folds(c, at)
		if head > 0.0:
			_finish_face(c, on, nose, Color(0.050, 0.038, 0.034))
	p.leg_coat = func(c: AnimalSketch.SkinPoint, _front: bool, share: float, at: Vector3) -> void:
		Beasts._fur(c, main.lerp(dark, smoothstep(1.0, 1.7, share)), 0.5, 0.45)
		# A light line runs down behind.
		c.blend(pale, 0.45 * smoothstep(2.1, 2.3, share) * smoothstep(3.0, 2.8, share) * float(at.z > (-28.0 if at.z < 0.0 else 41.0)))
	p.extras = func(sketch: AnimalSketch, _skin: BodySkin, simple: bool) -> void:
		var g: float = p.grown
		for side: float in [-1.0, 1.0]:
			var line: Array = []
			var places: Array = [Vector3(2.7, 4.5, -1.4), Vector3(3.4, 2.4, 9.0), Vector3(5.4, -4.0, 23.0), Vector3(9.0, -17.0, 36.0), Vector3(13.0, -35.0, 42.0), Vector3(15.6, -52.0, 39.0)] if buck \
					else [Vector3(2.2, 4.0, -1.0), Vector3(2.5, 2.4, 4.0), Vector3(3.2, -0.6, 9.0), Vector3(4.2, -5.0, 13.0), Vector3(5.2, -10.0, 15.0), Vector3(5.8, -14.0, 15.4)]
			for at: Vector3 in places:
				line.append(p.on_head(at.x * side * g, at.y * g, at.z * g))
			var thick: Array = [3.9 * g, 3.8 * g, 3.4 * g, 2.7 * g, 1.8 * g, 0.35] if buck else [1.9 * g, 1.75 * g, 1.45 * g, 1.1 * g, 0.7 * g, 0.1]
			Beasts._horn(sketch, line, thick, Color(0.150, 0.115, 0.080), Color(0.075, 0.058, 0.046), simple, 0.5)
			if not buck or simple:
				continue
			# Knots across the front of the horn.
			var points := PackedVector3Array()
			for at: Vector3 in line:
				points.append(at * 0.01)
			for i: int in 17:
				var at: float = 0.35 + i * 0.245
				var here: Vector3 = AnimalSketch._curve(points, at)
				var along: Vector3 = (AnimalSketch._curve(points, at + 0.05) - AnimalSketch._curve(points, at - 0.05)).normalized()
				var across: Vector3 = (Vector3.RIGHT - along * along.x).normalized()
				var ahead: Vector3 = across.cross(along).normalized()
				if ahead.z > 0.0 and at < 2.0 or ahead.y < 0.0 and at >= 2.0:
					ahead = -ahead
				var r: float = AnimalSketch._blend(PackedFloat32Array(thick), at) * 0.01
				sketch.tube(PackedVector3Array([here + ahead * r * 0.80 - across * r * 0.95, here + ahead * r * 1.10, here + ahead * r * 0.80 + across * r * 0.95]), PackedFloat32Array([r * 0.16, r * 0.27, r * 0.16]), AnimalSketch.SPINE, PackedFloat32Array([2, 2, 2]),
						func(c: AnimalSketch.SkinPoint, _along: float, _angle: float) -> void:
							c.folded = Vector3(0, 0, 2)
							BirdPlan.paint(c, Color(0.185, 0.145, 0.10), Color(0.09, 0.07, 0.05), 0.3, AnimalSketch.HORN, 0.35), 6, 3)
		_beard(sketch, p, nose, dark * 1.4, 6.0 if buck else 2.5, simple)
	p.look[&"shaggy"] = 0.9
	p.look[&"sleek"] = 0.15
	p.scale_by(0.90 if buck else 0.72)
	return p


# --- Deer ------------------------------------------------------------------------------

## Roe: fox red in summer, grey in winter, 68 cm.
static func roe(buck: bool, winter: bool) -> HoofPlan:
	var p: HoofPlan = _body(0.55, 0.88 if not winter else 1.05, 0.82, 0.78)
	var main: Color = Color(0.125, 0.092, 0.066) if winter else Color(0.400, 0.165, 0.052)
	var white := Color(0.76, 0.71, 0.62)
	var nose: float = 13.0 + 17.0 * 0.78
	_deer_face(p)
	p.tail_points = [[46.0, 94.0, 1.6], [48.5, 91.0, 1.4], [49.5, 88.0, 0.5]]
	p.tail_colors = [white, white]
	p.coat = func(c: AnimalSketch.SkinPoint, at: Vector3, ring: float, angle: float) -> void:
		Beasts._fur(c, main, 0.6, 0.4)
		var on: Vector3 = p.from_head(at * p.grown) / p.grown
		var head: float = smoothstep(12.2, 13.2, ring)
		c.blend(main.lerp(white, 0.55), 0.7 * smoothstep(2.3, 2.8, angle) * smoothstep(9.0, 7.5, ring))
		c.blend(white, smoothstep(1.7, 1.0, ring) * smoothstep(9.0, 7.0, at.x) * smoothstep(74.0, 78.0, at.y))
		c.blend(Color(0.20, 0.15, 0.11), 0.6 * head * smoothstep(3.6, 1.6, on.x) * smoothstep(9.0, 4.0, on.y))
		c.blend(Color(0.028, 0.022, 0.020), head * BirdPlan.spot(on, Vector3(1.8, nose - 2.4, -3.0), Vector3(2.4, 1.5, 2.2), 0.4))
		c.blend(white, head * maxf(BirdPlan.spot(on, Vector3(0.6, nose - 3.0, -7.4), Vector3(2.6, 3.4, 1.4), 0.4), 0.6 * BirdPlan.spot(on, Vector3(2.3, nose - 0.6, -4.9), Vector3(1.0, 1.2, 0.8), 0.4)))
		_shade_folds(c, at)
		if head > 0.0:
			_finish_face(c, on, nose, Color(0.024, 0.020, 0.019))
	p.leg_coat = func(c: AnimalSketch.SkinPoint, _front: bool, _share: float, _at: Vector3) -> void:
		Beasts._fur(c, main.lerp(Color(0.34, 0.22, 0.12), 0.35), 0.6, 0.4)
	p.extras = func(sketch: AnimalSketch, _skin: BodySkin, simple: bool) -> void:
		if buck:
			_antlers(sketch, p, [[Vector3(1.8, 4.6, 0.4), Vector3(2.6, 3.8, 12.0), Vector3(4.0, 3.0, 22.0), Vector3(4.2, 1.0, 31.0)], [Vector3(3.4, 3.4, 16.0), Vector3(4.6, 7.0, 21.0), Vector3(4.8, 8.6, 25.0)], [Vector3(4.1, 2.6, 23.0), Vector3(5.0, -2.0, 26.0), Vector3(5.2, -5.0, 29.0)]], 1.15, simple)
	p.look[&"shaggy"] = 0.8 if winter else 0.5
	p.look[&"sleek"] = 0.3
	p.scale_by(0.68)
	return p


## Red deer: stag 125 cm with antlers, hind 105 cm.
static func red_deer(stag: bool, winter: bool) -> HoofPlan:
	var p: HoofPlan = _body(0.75, 1.30 if stag else 0.98, 0.90, 1.02)
	var main: Color = (Color(0.170, 0.108, 0.066) if winter else Color(0.300, 0.128, 0.050)) * (0.9 if stag else 1.0)
	var pale := Color(0.62, 0.46, 0.27)
	var dark := Color(0.075, 0.046, 0.030)
	var nose: float = 13.0 + 17.0 * 1.02
	_deer_face(p)
	p.tail_points = [[46.0, 94.5, 2.0], [50.0, 90.0, 2.0], [51.5, 83.0, 0.7]]
	p.tail_colors = [pale, pale, pale]
	p.coat = func(c: AnimalSketch.SkinPoint, at: Vector3, ring: float, angle: float) -> void:
		Beasts._fur(c, main, 0.6, 0.45)
		var on: Vector3 = p.from_head(at * p.grown) / p.grown
		var head: float = smoothstep(12.2, 13.2, ring)
		c.blend(pale, smoothstep(1.9, 1.2, ring) * smoothstep(9.5, 7.5, at.x) * smoothstep(70.0, 76.0, at.y))
		c.blend(dark, (0.65 if stag else 0.25) * smoothstep(8.2, 10.0, ring) * (1.0 - head) * smoothstep(0.4, 1.2, angle))
		c.blend(dark, 0.4 * smoothstep(0.24, 0.08, angle) * (1.0 - head) + 0.4 * smoothstep(2.5, 2.9, angle) * smoothstep(8.0, 7.0, ring))
		c.blend(pale, 0.35 * head * smoothstep(-6.4, -8.0, on.z))
		c.blend(dark, 0.4 * head * smoothstep(nose - 7.0, nose - 3.0, on.y))
		_shade_folds(c, at)
		if head > 0.0:
			_finish_face(c, on, nose, Color(0.024, 0.020, 0.019))
	p.leg_coat = func(c: AnimalSketch.SkinPoint, _front: bool, share: float, _at: Vector3) -> void:
		Beasts._fur(c, main.lerp(dark, 0.45 * smoothstep(1.4, 2.4, share)), 0.6, 0.4)
	p.extras = func(sketch: AnimalSketch, _skin: BodySkin, simple: bool) -> void:
		if stag:
			_antlers(sketch, p, [[Vector3(2.4, 3.6, 0.0), Vector3(7.0, 0.0, 12.0), Vector3(16.0, -7.0, 26.0), Vector3(21.0, -9.0, 44.0), Vector3(19.0, -3.0, 62.0)], [Vector3(3.2, 3.4, 2.4), Vector3(6.0, 12.0, 6.0), Vector3(8.4, 19.0, 15.0)], [Vector3(6.0, 1.0, 9.6), Vector3(10.0, 9.0, 14.0), Vector3(13.0, 14.0, 23.0)],
					[Vector3(17.0, -7.4, 28.0), Vector3(23.0, 1.0, 34.0), Vector3(26.0, 6.0, 43.0)], [Vector3(20.6, -7.6, 49.0), Vector3(27.0, -8.0, 57.0), Vector3(30.0, -7.0, 66.0)], [Vector3(20.2, -6.0, 54.0), Vector3(20.0, -13.0, 62.0), Vector3(21.0, -17.0, 70.0)]], 1.9, simple)
	p.look[&"shaggy"] = 0.85 if winter or stag else 0.6
	p.look[&"sleek"] = 0.25
	p.scale_by(1.22 if stag else 1.04)
	return p


static func _deer_face(p: HoofPlan) -> void:
	p.iris = Color(0.055, 0.028, 0.014)
	p.pupil = 0.75
	p.slit = -0.4
	p.eye_size = 1.75
	p.lash = 1.6
	p.ear_way = Vector3(0.75, 0.90, 0.20)
	p.ear_front = Vector3(0.6, -0.1, -1.0)
	p.ear_long = 18.0
	p.ear_wide = 8.0
	p.ear_round = 0.45
	p.ear_inside = Color(0.56, 0.46, 0.35)
	p.hoof_color = Color(0.030, 0.025, 0.022)
	p.fur_long = 1.8
	p.look[&"sleek"] = 0.65
	p.neck_up = 4.0


## beams: the main beam and its tines, on the head, right side.
static func _antlers(sketch: AnimalSketch, p: HoofPlan, beams: Array, thick: float, simple: bool) -> void:
	for side: float in [-1.0, 1.0]:
		for i: int in beams.size():
			var line: Array = []
			var wide: Array = []
			for k: int in (beams[i] as Array).size():
				var at: Vector3 = beams[i][k] * p.grown
				line.append(p.on_head(at.x * side, at.y, at.z))
				wide.append(lerpf(thick if i == 0 else thick * 0.62, thick * (0.45 if i == 0 else 0.10), float(k) / (beams[i].size() - 1)) * p.grown)
			wide[-1] *= 0.35
			Beasts._horn(sketch, line, wide, Color(0.170, 0.110, 0.065), Color(0.52, 0.43, 0.32), simple, 0.2)
