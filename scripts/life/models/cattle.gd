class_name Cattle
extends RefCounted
## Cattle as they stood on the meadows of 1478: small and sturdy, about 108 cm
## at the withers (late medieval bones: around 100 cm, HLS 013944), all horned,
## each with its own coat. No breeds of today.

enum Coat {RED, DARK, FAWN, PIED, STRIPED}

const PINK := Color(0.46, 0.26, 0.20)
const DARK_SKIN := Color(0.045, 0.036, 0.034)


static func cow(coat: Coat, belled: bool = false) -> HoofPlan:
	var p := HoofPlan.new()
	_shape_trunk(p)
	_shape_head(p)
	_shape_legs(p)
	p.nose_color = PINK * 0.85 if coat in [Coat.PIED, Coat.STRIPED] else DARK_SKIN
	_paint_coat(p, coat)
	p.tail_points = [[66.0, 104.5, 3.6], [71.5, 98.5, 2.9], [73.5, 84.0, 2.1], [73.0, 66.0, 1.6], [72.0, 50.0, 1.35], [71.5, 40.0, 1.5]]
	p.tuft = 25.0
	p.fur_long = 1.7
	p.look = {&"pattern_size": 0.55, &"tail_sway": 0.16, &"tail_speed": 0.11, &"tail_swish": 1.1, &"ear_flick": 0.55, &"front_bend": 1.5, &"hind_bend": 0.75, &"hind_crouch": 0.5, &"step_high": 0.13,
		&"breath": 0.011, &"breaths": 0.33, &"stance_walk": 0.68, &"sleek": 0.85, &"upright": 0.85, &"chew_wide": 0.016, &"shadow_slimmer": 0.006}
	p.extras = func(sketch: AnimalSketch, skin: BodySkin, simple: bool) -> void:
		var tips: Array = [[2.3, 1.0], [1.0, 1.15], [1.7, 0.85], [2.9, 0.95], [0.4, 1.05]][coat]
		_horns(sketch, p, simple, tips[0], tips[1])
		_teats(sketch, simple)
		if not simple:
			_forelock(sketch, p)
		if belled:
			_bell(sketch, skin, p, simple)
	return p


## Six weeks old: long legs, slim body, short face, no horns.
static func calf(coat: Coat) -> HoofPlan:
	var p: HoofPlan = cow(coat)
	var warp := func(at: Vector3) -> Vector3:
		var head: float = smoothstep(-66.0, -84.0, at.z)
		var body := Vector3(at.x * 0.74, at.y * 1.32 if at.y < 50.0 else lerpf(66.0, 108.0, (at.y - 50.0) / 58.0), at.z * 0.86)
		return body.lerp(at + Vector3(0, 1.0, 12.4), head)
	var poll: Vector3 = p.on_head(0, 0, 0)
	var short_face := func(at: Vector3) -> Vector3:
		if at.z > -78.0:
			return at
		var on: Vector3 = p.from_head(at)
		return p.on_head(on.x, on.y if on.y < 17.0 else 17.0 + (on.y - 17.0) * 0.70, on.z)
	for i: int in p.rings.size():
		var ring: Array = p.rings[i]
		var at: Vector3 = warp.call(short_face.call(Vector3(0, ring[1], ring[0])))
		var head: float = smoothstep(-60.0, -84.0, ring[0])
		ring[0] = at.z
		ring[1] = at.y
		ring[2] *= lerpf(0.72, 1.0, head)
		ring[3] *= lerpf(0.72, 1.02, head)
	for lump: SculptSkin.Lump in p.lumps:
		var head: float = smoothstep(-60.0, -84.0, lump.a.z)
		lump.a = warp.call(short_face.call(lump.a))
		lump.b = warp.call(short_face.call(lump.b))
		lump.thick_a *= lerpf(0.74, 1.0, head)
		lump.thick_b *= lerpf(0.74, 1.0, head)
		lump.soft *= lerpf(0.85, 1.0, head)
	p.eye_at = warp.call(p.eye_at)
	p.ear_at = warp.call(p.ear_at)
	p.eye_size *= 1.12
	poll = warp.call(poll)
	p.poll = Vector2(poll.z, poll.y)
	for legs: Array[Vector3] in [p.front, p.hind]:
		for i: int in legs.size():
			legs[i] = warp.call(legs[i])
	for lying: Array[Vector2] in [p.front_lying, p.hind_lying]:
		for i: int in lying.size():
			lying[i] = Vector2(lying[i].x * 0.86, lying[i].y * 0.80)
	for shape: Array in [p.front_shape, p.hind_shape]:
		for row: Array in shape:
			row[2] *= 0.98
			row[3] *= 0.98
	for point: Array in p.tail_points:
		point[0] *= 0.86
		point[1] = lerpf(66.0, 108.0, (point[1] - 50.0) / 58.0)
		point[2] *= 0.8
	p.tuft = 13.0
	var painted: Callable = p.coat
	var face_end: float = 17.0 + 27.0 * 0.70
	p.coat = func(c: AnimalSketch.SkinPoint, at: Vector3, ring: float, angle: float) -> void:
		# Back to the cow's measures, whose coat it wears.
		var on: Vector3 = p.from_head(at * p.grown) / p.grown
		var place: Vector3 = Vector3(at.x / 0.74, 50.0 + (at.y - 66.0) / 42.0 * 58.0, at.z / 0.86)
		if ring > 11.4:
			place = p.on_head(on.x * p.grown, (on.y if on.y < 17.0 else 17.0 + (on.y - 17.0) / 0.70) * p.grown, on.z * p.grown) / p.grown
		elif place.z > 20.0 and place.y < 58.0:
			place.y = 58.0
		painted.call(c, place, ring, angle)
	p.jaw_from = face_end / 3.0
	p.extras = func(sketch: AnimalSketch, _skin: BodySkin, simple: bool) -> void:
		if not simple:
			_forelock(sketch, p)
	p.fur_long = 2.4
	p.stride = 112.0
	p.scale_by(0.68)
	p.look[&"sleek"] = 0.6
	p.neck_long *= 0.9
	return p


static func _shape_trunk(p: HoofPlan) -> void:
	p.square = 2.25
	# z, y, half height, half width, share, wider above, tilt.
	p.rings = [
		[71.0, 87.0, 4.0, 3.6, 0.0, 0.0, 0.0], [69.0, 87.5, 13.5, 8.0, 0.0, 0.15, 0.0], [62.0, 87.0, 17.8, 13.5, 0.0, 0.25, 0.0], [50.0, 82.5, 23.0, 16.0, 0.0, 0.20, 0.0], [34.0, 79.5, 25.8, 19.0, 0.0, -0.05, 0.0],
		[14.0, 77.0, 29.2, 23.8, 0.0, -0.22, 0.0], [-6.0, 76.5, 30.0, 23.8, 0.0, -0.20, 0.0], [-25.0, 77.5, 29.5, 18.6, 0.0, -0.10, 2.0], [-40.0, 80.0, 26.8, 14.5, 0.0, -0.15, 6.0], [-52.0, 84.0, 22.0, 11.2, 0.22, -0.15, 15.0],
		[-64.5, 90.5, 17.0, 8.4, 0.62, -0.10, 20.0], [-75.5, 97.0, 13.8, 7.0, 0.88, 0.0, 12.0], [-84.0, 102.0, 12.2, 6.7, 1.0, 0.1, -4.0]]
	p.neck_ring = 8.6
	p.skull_ring = 12.6
	p.neck_bends = 2.4
	p.withers = Vector2(-47.0, 94.0)
	p.neck_long = 22.0
	p.graze_step = 9.0
	p.graze = Vector3(0.25, 0.52, 0.06)
	p.head_ring = 13
	# Hip bones, sit bones, root of the tail, spine and withers.
	p.lump(Vector3(16.6, 101.6, 45.0), Vector3(18.2, 99.4, 40.0), 2.8, 2.6, 7.0)
	p.lump(Vector3(7.6, 96.0, 65.5), Vector3(8.4, 94.5, 67.0), 2.6, 2.4, 5.0)
	p.lump(Vector3(0, 103.6, 52.0), Vector3(0, 102.6, 68.0), 2.4, 2.2, 5.0)
	p.lump(Vector3(0, 104.0, -37.0), Vector3(0, 104.0, -12.0), 2.6, 1.9, 9.0)
	p.lump(Vector3(0, 104.2, -4.0), Vector3(0, 103.6, 46.0), 1.7, 1.7, 6.0)
	p.lump(Vector3(6.0, 102.6, 4.0), Vector3(10.0, 101.6, 36.0), 1.6, 1.8, 6.0)
	# The hollow before the hip bone, and the one behind the shoulder.
	p.hollow(Vector3(27.5, 92.0, 27.0), Vector3(28.0, 84.0, 31.0), 7.4, 5.0, 8.0)
	p.hollow(Vector3(27.0, 82.0, -14.0), Vector3(25.5, 64.0, -17.0), 4.6, 4.0, 10.0)
	p.hollow(Vector3(18.5, 104.0, 55.0), Vector3(17.0, 100.0, 60.0), 5.0, 4.0, 6.0)
	# Brisket and dewlap.
	p.lump(Vector3(0, 62.0, -57.0), Vector3(0, 51.5, -41.0), 6.2, 5.6, 8.0).breast = true
	p.lump(Vector3(0, 53.5, -53.0), Vector3(0, 64.0, -65.0), 1.7, 1.5, 4.0).breast = true
	p.lump(Vector3(0, 64.0, -65.0), Vector3(0, 78.0, -77.0), 1.5, 1.5, 5.0).breast = true
	p.lump(Vector3(0, 78.0, -77.0), Vector3(0, 93.0, -87.0), 1.5, 1.8, 6.0).breast = true
	# The strong cord along the top of the neck.
	p.lump(Vector3(0, 104.0, -37.0), Vector3(0, 108.0, -76.0), 2.6, 2.4, 9.0)
	# Muscle of the neck towards the shoulder.
	p.lump(Vector3(5.4, 94.0, -66.0), Vector3(10.0, 90.0, -46.0), 4.2, 5.4, 11.0)
	# Udder, in the fold between the thighs.
	p.lump(Vector3(3.6, 55.6, 31.0), Vector3(4.4, 56.5, 44.0), 6.6, 7.6, 3.5)
	const FRONT: int = AnimalSketch.FRONT_LEG
	const HIND: int = AnimalSketch.HIND_LEG
	# Shoulder blade, upper arm, the big muscle behind it, elbow.
	p.lump(Vector3(8.0, 100.0, -29.0), Vector3(14.0, 74.0, -47.0), 4.6, 5.6, 6.0, FRONT, 0.05, 0.42)
	p.hollow(Vector3(18.5, 95.0, -17.0), Vector3(23.5, 74.0, -20.0), 3.6, 4.2, 7.0)
	p.lump(Vector3(13.6, 72.0, -49.0), Vector3(12.6, 56.0, -33.5), 5.8, 5.6, 10.0, FRONT, 0.45, 0.85)
	p.lump(Vector3(12.6, 82.0, -30.0), Vector3(12.8, 58.0, -30.0), 6.0, 5.4, 12.0, FRONT, 0.22, 0.85)
	p.lump(Vector3(12.6, 56.0, -32.0), Vector3(12.2, 43.0, -33.6), 5.6, 3.6, 6.0, FRONT, 0.9, 1.0)
	# Thigh, buttock, knee fold, shank.
	p.lump(Vector3(11.0, 88.0, 49.0), Vector3(14.6, 63.0, 37.0), 9.6, 7.0, 9.0, HIND, 0.08, 0.72)
	p.lump(Vector3(8.2, 90.0, 61.0), Vector3(12.0, 60.0, 56.0), 6.4, 5.4, 8.0, HIND, 0.10, 0.75)
	p.lump(Vector3(14.4, 63.0, 34.0), Vector3(14.6, 58.0, 33.0), 5.6, 5.0, 7.0, HIND, 0.7, 0.85)
	p.lump(Vector3(13.6, 60.0, 39.0), Vector3(12.8, 46.0, 53.0), 6.4, 3.6, 6.0, HIND, 0.85, 1.0)
	p.lump(Vector3(13.4, 60.0, 30.0), Vector3(13.0, 55.5, 17.0), 3.0, 2.0, 7.0, HIND, 0.5, 0.0)


static func _shape_head(p: HoofPlan) -> void:
	p.poll = Vector2(-90.0, 115.5)
	p.head_hangs = 44.0
	p.head_ring_at(5.0, -9.2, 10.2, 7.7, 1.55, -26.0, 0.10)
	p.head_ring_at(11.5, -8.8, 9.7, 8.0, 2.0, -40.0, 0.18)
	p.head_ring_at(18.0, -8.2, 8.6, 7.0, 2.0, -44.0, 0.15)
	p.head_ring_at(25.0, -7.4, 6.9, 5.5, 2.0, -46.0, 0.0)
	p.head_ring_at(32.0, -6.8, 5.6, 4.6, 2.0, -46.0, -0.05)
	p.head_ring_at(37.5, -6.6, 5.2, 5.1, 2.0, -44.0, 0.0)
	p.head_ring_at(41.5, -6.7, 4.7, 5.3, 2.0, -44.0, 0.05)
	p.head_ring_at(43.6, -6.9, 3.6, 4.4, 2.0, -44.0, 0.05)
	p.head_ring_at(44.7, -7.0, 1.7, 2.2, 2.0, -44.0, 0.05)
	p.head_ring_at(44.9, -7.0, 0.2, 0.25, 2.0, -44.0, 0.05)
	var add := func(a: Vector3, b: Vector3, thick_a: float, thick_b: float, soft: float) -> void:
		p.lump(p.on_head(a.x, a.y, a.z), p.on_head(b.x, b.y, b.z), thick_a, thick_b, soft)
	var cut := func(a: Vector3, b: Vector3, thick_a: float, thick_b: float, soft: float) -> void:
		p.hollow(p.on_head(a.x, a.y, a.z), p.on_head(b.x, b.y, b.z), thick_a, thick_b, soft)
	# Crest of the poll where the horns grow, the brow, the rim of the eye socket.
	add.call(Vector3(0, 1.5, -1.6), Vector3(5.6, 2.4, -2.6), 3.2, 2.8, 4.0)
	add.call(Vector3(6.3, 13.0, -3.6), Vector3(6.9, 17.0, -4.0), 2.0, 1.7, 3.0)
	add.call(Vector3(6.6, 19.6, -6.6), Vector3(6.0, 14.0, -8.6), 1.3, 1.3, 2.4)
	# Cheek, corner of the jaw, cheek bone, bridge of the nose.
	add.call(Vector3(4.6, 10.0, -13.4), Vector3(4.2, 19.0, -11.6), 3.9, 3.4, 4.0)
	add.call(Vector3(4.4, 6.0, -15.0), Vector3(3.8, 11.0, -16.0), 2.9, 2.4, 4.0)
	add.call(Vector3(5.4, 21.0, -7.4), Vector3(3.9, 30.0, -6.2), 1.2, 1.0, 2.6)
	add.call(Vector3(1.5, 17.0, -1.9), Vector3(1.3, 36.0, -2.7), 1.7, 1.5, 2.6)
	# Broad wet muzzle, nostrils with a raised rim.
	add.call(Vector3(1.8, 40.6, -5.2), Vector3(3.3, 40.4, -5.8), 3.3, 2.7, 2.4)
	add.call(Vector3(3.3, 41.9, -4.0), Vector3(4.6, 40.2, -4.9), 1.35, 1.15, 1.4)
	cut.call(Vector3(2.9, 45.2, -4.9), Vector3(4.5, 43.2, -5.4), 1.25, 0.95, 0.7)
	cut.call(Vector3(4.5, 43.2, -5.4), Vector3(6.2, 40.8, -4.6), 0.85, 0.35, 0.7)
	# Lips and chin.
	add.call(Vector3(0.0, 41.2, -10.0), Vector3(2.4, 38.6, -10.4), 1.9, 1.7, 1.6)
	add.call(Vector3(0.0, 33.0, -11.0), Vector3(0.0, 40.5, -10.9), 1.8, 1.7, 2.6)
	cut.call(Vector3(0.0, 44.4, -8.7), Vector3(4.4, 41.4, -8.9), 0.42, 0.42, 0.8)
	cut.call(Vector3(4.4, 41.4, -8.9), Vector3(5.6, 34.0, -8.9), 0.42, 0.30, 0.8)
	p.jaw_from = 14.0
	p.mouth_up = -8.8
	p.eye_at = p.on_head(6.15, 15.8, -6.1)
	p.eye_size = 2.05
	p.eye_out = p.on_head(1.0, 0.30, 0.05) - p.on_head(0.0, 0.0, 0.0)
	p.iris = Color(0.060, 0.030, 0.015)
	p.pupil = 0.78
	p.slit = -0.45
	p.lid = Color(0.030, 0.022, 0.020)
	p.lash = 2.2
	p.ear_at = p.on_head(6.6, 6.2, -5.6)
	p.ear_way = Vector3(1.0, 0.02, 0.16)
	p.ear_front = Vector3(0.25, -0.30, -1.0)
	p.ear_long = 17.0
	p.ear_wide = 10.0
	p.ear_round = 0.6
	p.ear_inside = Color(0.44, 0.27, 0.20)


static func _shape_legs(p: HoofPlan) -> void:
	p.front = [Vector3(9.5, 92.0, -33.0), Vector3(12.4, 54.0, -31.0), Vector3(11.6, 30.0, -35.6), Vector3(11.4, 10.4, -35.4)]
	p.hind = [Vector3(11.0, 87.0, 50.0), Vector3(14.4, 57.0, 33.0), Vector3(12.0, 38.5, 59.0), Vector3(11.8, 10.6, 55.0)]
	p.front_shape = [
		[1.10, 0.4, 6.0, 4.5], [1.30, 0.6, 5.2, 4.1], [1.60, 0.4, 4.1, 3.5], [1.84, 0.0, 3.5, 3.3], [2.0, -0.2, 3.7, 3.7], [2.16, 0.2, 3.2, 3.2], [2.40, 0.4, 2.7, 2.25], [2.70, 0.4, 2.6, 2.15],
		[2.90, 0.5, 3.1, 2.7], [3.04, 0.4, 3.4, 3.1], [3.35, 0.0, 2.8, 2.9], [3.75, 0.0, 3.3, 3.7], [3.95, 0.2, 3.7, 4.1]]
	p.hind_shape = [
		[1.22, 0.0, 6.8, 4.3], [1.45, 0.4, 5.2, 3.5], [1.68, 1.1, 4.1, 2.8], [1.86, 1.9, 4.3, 2.8], [2.0, 1.4, 4.5, 3.3], [2.14, 0.6, 3.9, 3.1], [2.38, 0.5, 3.0, 2.4], [2.70, 0.4, 2.8, 2.3],
		[2.90, 0.5, 3.2, 2.8], [3.04, 0.4, 3.5, 3.2], [3.35, 0.0, 2.9, 2.9], [3.75, 0.0, 3.3, 3.7], [3.95, 0.2, 3.7, 4.1]]
	p.hoof_long = 10.4
	p.hoof_wide = 4.5
	p.hoof_high = 6.4
	p.stride = 118.0
	p.stride_run = 210.0
	# z, y: folded under the breast; hind legs beside the belly.
	p.front_lying = [Vector2(-33.0, 47.0), Vector2(-27.0, 9.5), Vector2(-51.0, 5.0), Vector2(-32.0, 4.0)]
	p.hind_lying = [Vector2(50.0, 40.0), Vector2(22.0, 21.0), Vector2(51.0, 7.0), Vector2(24.0, 4.0)]


# --- Coats -----------------------------------------------------------------------

static func _paint_coat(p: HoofPlan, coat: Coat) -> void:
	var main: Color = [Color(0.190, 0.078, 0.036), Color(0.070, 0.042, 0.027), Color(0.400, 0.235, 0.110), Color(0.185, 0.070, 0.034), Color(0.120, 0.052, 0.026)][coat]
	var dark: Color = [Color(0.085, 0.034, 0.018), Color(0.022, 0.016, 0.013), Color(0.185, 0.090, 0.038), Color(0.088, 0.032, 0.017), Color(0.045, 0.022, 0.014)][coat]
	var pale: Color = [Color(0.35, 0.19, 0.105), Color(0.22, 0.135, 0.080), Color(0.60, 0.46, 0.30), Color(0.72, 0.65, 0.54), Color(0.72, 0.65, 0.54)][coat]
	var white := Color(0.72, 0.66, 0.56)
	var skin: Color = p.nose_color
	p.hoof_color = Color(0.050, 0.040, 0.033) if coat != Coat.PIED else Color(0.17, 0.125, 0.080)
	p.tail_colors = [main, main, main, main, dark, white if coat >= Coat.PIED else dark]
	p.coat = func(c: AnimalSketch.SkinPoint, at: Vector3, ring: float, angle: float) -> void:
		Beasts._fur(c, main, 0.62, 0.40)
		c.gloss = 0.20
		var on: Vector3 = p.from_head(at * p.grown) / p.grown
		var head: float = smoothstep(11.6, 12.8, ring)
		var low: float = smoothstep(66.0, 50.0, at.y) * (1.0 - head)
		# Sun-bleached above, darker neck, shoulder and shanks; soft light belly.
		c.blend(pale, (0.30 * smoothstep(0.5, 0.0, angle) + 0.45 * low) * (1.0 - head))
		c.blend(dark, 0.55 * smoothstep(8.0, 10.5, ring) * smoothstep(0.3, 1.2, angle) * (1.0 - 0.4 * head))
		c.blend(dark, 0.35 * BirdPlan.spot(at, Vector3(14.0, 74.0, -44.0), Vector3(9.0, 22.0, 14.0), 0.9))
		if coat == Coat.PIED:
			c.kind = AnimalSketch.PATCHED_FUR
			c.second = white
			c.amount = 1.0 - head
			c.blend(white, low)
		elif coat == Coat.STRIPED:
			# White along back, belly and tail, coloured sides.
			var ragged: float = 0.10 * sin(at.z * 0.31) + 0.07 * sin(at.z * 0.83 + 1.0)
			c.blend(white, (smoothstep(0.42 + ragged, 0.30 + ragged, angle) * smoothstep(-34.0, -22.0, at.z) + smoothstep(63.0, 57.0, at.y + ragged * 24.0)) * (1.0 - head))
		if head > 0.0:
			c.blend(dark, 0.45 * head * smoothstep(12.0, 26.0, on.y))
			# Whorl and curls on the brow.
			c.blend(pale, 0.30 * BirdPlan.spot(on, Vector3(0, 11.0, 0.5), Vector3(4.5, 6.0, 5.0), 0.8))
			if coat == Coat.PIED:
				var blaze: float = 2.6 + 1.0 * sin(on.y * 0.45)
				c.blend(white, smoothstep(blaze + 0.6, blaze - 0.4, on.x) * smoothstep(5.0, 8.0, on.y) * smoothstep(-6.5, -5.0, on.z))
			elif coat == Coat.STRIPED:
				c.blend(white, BirdPlan.spot(on, Vector3(0, 12.0, 0.0), Vector3(2.0, 3.4, 5.0), 0.3))
			# Pale ring around the muzzle, darker rim of the eye.
			c.blend(white * 0.92 if coat != Coat.PIED else white, 0.72 * smoothstep(28.0, 35.5, on.y - 0.25 * absf(on.x)))
			c.blend(pale if coat != Coat.PIED else white, 0.55 * smoothstep(-10.5, -13.0, on.z) * smoothstep(8.0, 16.0, on.y))
			c.blend(dark * 0.6, 0.6 * BirdPlan.spot(on, Vector3(6.6, 15.8, -6.2), Vector3(3.0, 3.3, 2.7), 0.5))
			# Bare wet skin of the muzzle; the lips.
			var bare: float = maxf(smoothstep(39.0, 40.3, on.y + 0.10 * absf(on.x) - 0.35 * maxf(-7.6 - on.z, 0.0)), 0.0) * smoothstep(-10.8, -9.6, on.z)
			if bare > 0.5:
				BirdPlan.paint(c, skin, skin * 0.55, 0.35, AnimalSketch.WET_SKIN, 0.66)
			else:
				c.blend(skin, bare)
			var mouth: float = smoothstep(0.75, 0.25, absf(on.z + 8.85)) * smoothstep(33.0, 36.0, on.y)
			c.blend(Color(0.018, 0.011, 0.010), mouth * 0.9)
			c.blend(Color(0.006, 0.004, 0.004), BirdPlan.spot(on, Vector3(3.6, 43.6, -5.1), Vector3(1.5, 2.2, 1.05), 0.30))
		# Udder: bare rosy skin with a little down.
		var udder: float = smoothstep(57.5, 54.5, at.y) * smoothstep(22.5, 26.0, at.z) * smoothstep(54.0, 51.0, at.z) * smoothstep(12.5, 10.5, at.x)
		if udder > 0.0 and ring < 6.0:
			c.blend(PINK, udder)
			c.amount *= 1.0 - udder * 0.8
			c.kind = AnimalSketch.FUR
			c.second = c.base * 0.8
		# Dark in the folds: armpit, groin, between the legs.
		var fold: float = maxf(BirdPlan.spot(at, Vector3(4.0, 51.0, -33.0), Vector3(8.0, 7.0, 13.0), 0.8), BirdPlan.spot(at, Vector3(3.0, 66.0, 60.0), Vector3(5.5, 17.0, 9.0), 0.8))
		c.base *= 1.0 - 0.45 * fold * (1.0 - udder)
	p.leg_coat = func(c: AnimalSketch.SkinPoint, _front: bool, share: float, at: Vector3) -> void:
		Beasts._fur(c, main, 0.62, 0.40)
		c.gloss = 0.18
		var down: float = smoothstep(1.4, 2.1, share)
		match coat:
			Coat.PIED:
				c.blend(white, smoothstep(1.15, 1.35, share + 0.06 * sin(at.x * 1.4 + at.z)))
			Coat.STRIPED:
				c.blend(white, smoothstep(2.6, 2.75, share))
			_:
				c.blend(dark, 0.75 * down)
				c.blend(pale, 0.35 * smoothstep(3.3, 3.7, share))


# --- Horns, teats, bell ------------------------------------------------------------

## bend: how far the tips turn up; long: length.
static func _horns(sketch: AnimalSketch, p: HoofPlan, simple: bool, bend: float, long: float) -> void:
	for side: float in [-1.0, 1.0]:
		var line: Array = []
		for at: Vector3 in [Vector3(5.0, 2.4, -2.6), Vector3(8.8, 1.8, -1.6), Vector3(12.8 * lerpf(1.0, long, 0.5), 1.6, 0.8 + bend * 0.5), Vector3(15.2 * long, 2.4, 4.6 + bend), Vector3(15.4 * long, 2.6, 9.0 * long + bend * 1.4), Vector3(14.0 * long, 1.0, 12.8 * long + bend * 1.6)]:
			line.append(p.on_head(at.x * side, at.y, at.z))
		Beasts._horn(sketch, line, [2.35, 2.25, 1.95, 1.45, 0.85, 0.12], Color(0.52, 0.42, 0.28), Color(0.040, 0.030, 0.026), simple, 0.12)


static func _teats(sketch: AnimalSketch, simple: bool) -> void:
	for x: float in ([] if simple else [-4.4, 4.4]):
		for z: float in [32.0, 42.5]:
			sketch.tube(PackedVector3Array([Vector3(x, 50.6, z) * 0.01, Vector3(x * 1.06, 47.4, z - 0.4) * 0.01, Vector3(x * 1.08, 44.8, z - 0.5) * 0.01]), PackedFloat32Array([0.017, 0.0115, 0.0085]), AnimalSketch.SPINE, PackedFloat32Array([0, 0, 0]),
					func(c: AnimalSketch.SkinPoint, _along: float, _angle: float) -> void:
						c.folded = Vector3.ZERO
						BirdPlan.paint(c, PINK * 0.95, PINK * 0.6, 0.4, AnimalSketch.PLAIN, 0.25), 9, 3)


## Curly hair between the horns.
static func _forelock(sketch: AnimalSketch, p: HoofPlan) -> void:
	for i: int in 90:
		var x: float = (fposmod(i * 0.618, 1.0) * 2.0 - 1.0) * 5.0
		var t: float = -0.4 + 7.0 * fposmod(i * 0.37, 1.0)
		var root: Vector3 = p.on_head(x * p.grown, t * p.grown, (0.7 - 0.055 * x * x) * p.grown)
		var mid: Vector3 = p.on_head((x * 1.1 + 0.5 * sin(i * 2.1)) * p.grown, (t + 2.0) * p.grown, (1.9 - 0.055 * x * x) * p.grown)
		var tip: Vector3 = p.on_head((x * 1.05 + 0.9 * sin(i * 1.7)) * p.grown, (t + 4.4) * p.grown, (1.0 - 0.055 * x * x) * p.grown)
		sketch.tube(PackedVector3Array([root * 0.01, mid * 0.01, tip * 0.01]), PackedFloat32Array([0.0030, 0.0028, 0.0004]), AnimalSketch.SPINE, PackedFloat32Array([2, 2, 2]), func(c: AnimalSketch.SkinPoint, _along: float, _angle: float) -> void:
			c.folded = Vector3(0, 0, 2)
			p.coat.call(c, p.on_head(4.6 * p.grown, 9.0 * p.grown, -1.0 * p.grown) / p.grown, 13.5, 0.2)
			c.base *= 0.7 + 0.5 * fposmod(i * 0.77, 1.0), 4, 2)


## Leather collar and a small bell of forged iron, for the cow that leads.
static func _bell(sketch: AnimalSketch, skin: BodySkin, p: HoofPlan, simple: bool) -> void:
	const AT: float = 10.0
	var share: float = p.rings[int(AT)][4]
	var sides: int = 14 if simple else 36
	var leather := Color(0.090, 0.045, 0.022)
	sketch.sheet(4, sides, true, func(c: AnimalSketch.SkinPoint, row: int, column: int) -> void:
		var a: float = TAU * column / sides
		var ring: float = AT + [-0.20, -0.17, 0.17, 0.20][row]
		var on: Vector3 = skin.point(ring, a)
		c.at = on + (on - skin.middle(ring)).normalized() * [-0.004, 0.006, 0.006, -0.004][row]
		c.part = AnimalSketch.SPINE
		c.share = share
		c.folded = Vector3(0, 0, share)
		c.uv = Vector2(a * 0.1, ring * 0.1)
		c.size = 0.004
		c.sheen = 0.0
		c.thin = 0.0
		BirdPlan.paint(c, leather, leather * 0.4, 0.5, AnimalSketch.PLAIN, 0.35))
	var top: Vector3 = skin.point(AT, PI) + Vector3(0, -0.004, 0)
	var iron := Color(0.075, 0.062, 0.054)
	sketch.sheet(7, 8 if simple else 18, true, func(c: AnimalSketch.SkinPoint, row: int, column: int) -> void:
		var a: float = TAU * column / (8.0 if simple else 18.0)
		var wide: float = [0.0, 0.020, 0.030, 0.036, 0.040, 0.043, 0.038][row]
		var down: float = [0.0, 0.0, 0.012, 0.045, 0.080, 0.100, 0.098][row]
		# Folded sheet iron: flat at the sides.
		c.at = top + Vector3(signf(sin(a)) * pow(absf(sin(a)), 0.7) * wide * 1.15, -down, signf(cos(a)) * pow(absf(cos(a)), 0.7) * wide * 0.8)
		c.part = AnimalSketch.SPINE
		c.share = share
		c.folded = Vector3(0, 0, share)
		c.uv = Vector2(a * 0.04, down)
		c.size = 0.03
		c.sheen = 0.0
		c.thin = 0.0
		BirdPlan.paint(c, iron, Color(0.15, 0.075, 0.035), 0.5, AnimalSketch.PLAIN, 0.5))
