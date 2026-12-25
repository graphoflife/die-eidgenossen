class_name HorsePlan
extends RefCounted
## Muscles, bones and coat of a small, noble horse of the late Middle Ages in
## the Alps: about 145 cm at the withers. Sculpted by HorseModel, in centimetres;
## it looks towards -z. Hair: HorseHair. Saddle and bridle: HorseTack.

const FRONT: int = AnimalSketch.FRONT_LEG
const HIND: int = AnimalSketch.HIND_LEG
## Length of the head from the poll to the nose.
const HEAD_LONG: float = 56.7


## Colours of one horse. Legs, mane and muzzle of a bay are black.
class Coat:
	var body := Color(0.165, 0.070, 0.031)
	## Where the light catches: shoulder, croup, belly.
	var warm := Color(0.245, 0.118, 0.054)
	## Folds, crest and back.
	var deep := Color(0.070, 0.029, 0.015)
	var points := Color(0.030, 0.021, 0.017)
	## How far up the legs that colour goes: 0 = not at all, 1 = knees and hocks.
	var stockings: float = 1.0
	var mane := Color(0.034, 0.024, 0.019)
	var mane_light := Color(0.105, 0.058, 0.030)
	var white := Color(0.74, 0.69, 0.60)
	var blaze: float = 1.0
	var sock: float = 1.0
	var hoof := Color(0.085, 0.066, 0.050)


static func plan(coat := Coat.new()) -> HoofPlan:
	var p := HoofPlan.new()
	_trunk(p)
	_head(p)
	_legs(p)
	_paint(p, coat)
	p.hoof_color = coat.hoof
	p.fur_long = 1.1
	p.stride = 155.0
	p.stride_run = 480.0
	p.look = {&"tail_sway": 0.34, &"tail_speed": 0.17, &"tail_raised": 0.22, &"tail_curl": 0.05, &"tail_swish": 0.5, &"ear_flick": 0.5, &"front_bend": 1.75, &"hind_bend": 0.95, &"hind_crouch": 0.9, &"step_high": 0.17,
		&"breath": 0.006, &"breaths": 0.25, &"air_front": Vector2(-0.52, -0.26), &"air_hind": Vector2(-0.62, 0.42), &"air_toes": 0.9, &"sleek": 0.9, &"shadow_slimmer": 0.006, &"mane_swings": 1.0, &"lying_high": Vector2.ZERO}
	p.extras = func(sketch: AnimalSketch, skin: BodySkin, simple: bool) -> void:
		HorseHair.new(sketch, skin, coat, simple).grow()
		HorseTack.saddle(sketch, skin, simple)
		HorseTack.bridle(sketch, skin, simple)
	return p


static func _trunk(p: HoofPlan) -> void:
	p.square = 2.12
	# z, y, half height, half width, share, wider above, tilt.
	p.rings = [
		[82.0, 117.0, 4.0, 4.0, 0.0, 0.0, 0.0], [80.0, 117.0, 13.0, 9.5, 0.0, 0.10, 0.0], [73.0, 117.0, 19.5, 17.5, 0.0, 0.15, 0.0], [60.0, 117.0, 24.0, 23.0, 0.0, 0.12, 0.0], [45.0, 115.0, 27.0, 24.5, 0.0, 0.05, 0.0],
		[27.0, 112.5, 25.5, 23.6, 0.0, -0.08, 0.0], [6.0, 107.0, 29.0, 26.4, 0.0, -0.16, 0.0], [-14.0, 105.5, 31.5, 25.2, 0.0, -0.16, 0.0], [-30.0, 108.8, 31.8, 21.5, 0.0, -0.15, 3.0], [-45.0, 113.0, 30.0, 18.0, 0.0, -0.15, 14.0],
		[-57.0, 120.0, 25.0, 13.8, 0.22, -0.12, 32.0], [-66.0, 131.0, 20.5, 10.6, 0.55, -0.08, 46.0], [-73.5, 142.0, 17.0, 8.8, 0.82, -0.05, 54.0], [-79.0, 152.0, 14.0, 7.8, 0.96, 0.0, 56.0], [-82.5, 161.0, 11.8, 7.2, 1.0, 0.05, 46.0]]
	p.neck_ring = 10.0
	p.skull_ring = 14.6
	p.neck_bends = 1.9
	p.withers = Vector2(-42.0, 124.0)
	p.neck_long = 26.0
	p.graze_step = 10.0
	p.graze = Vector3(0.25, 0.95, 0.10)
	# Withers, spine, dock.
	p.lump(Vector3(0, 141.5, -40.0), Vector3(0, 138.0, -12.0), 3.4, 2.0, 10.0)
	p.lump(Vector3(0, 134.0, -4.0), Vector3(0, 137.0, 34.0), 1.8, 1.8, 7.0)
	p.lump(Vector3(0, 138.0, 60.0), Vector3(0, 131.0, 79.0), 3.4, 3.2, 8.0)
	# Crest of the neck in one bow up to the poll.
	p.lump(Vector3(0, 142.0, -36.0), Vector3(0, 155.0, -54.0), 3.0, 3.2, 8.0)
	p.lump(Vector3(0, 155.0, -54.0), Vector3(0, 168.0, -70.0), 3.2, 3.2, 8.0)
	p.lump(Vector3(0, 168.0, -70.0), Vector3(0, 176.5, -88.0), 3.2, 2.8, 8.0)
	# Croup: two round halves; point of the hip, and the hollow of the flank before it.
	p.lump(Vector3(9.0, 127.0, 38.0), Vector3(9.5, 122.5, 66.0), 13.5, 11.5, 9.0)
	p.lump(Vector3(18.6, 130.5, 31.0), Vector3(20.0, 128.0, 27.0), 3.4, 3.0, 8.0)
	p.hollow(Vector3(30.0, 118.0, 19.0), Vector3(29.0, 106.0, 26.0), 6.6, 5.2, 10.0)
	# The muscle of the neck that runs into the shoulder, and the groove of the throat.
	p.lump(Vector3(5.0, 148.0, -69.0), Vector3(12.0, 124.0, -50.0), 6.0, 8.6, 12.0)
	p.hollow(Vector3(12.0, 137.0, -82.0), Vector3(17.0, 116.0, -72.0), 3.4, 3.6, 7.0)
	# Breast: two round muscles with a furrow between them.
	p.lump(Vector3(7.4, 106.0, -66.0), Vector3(8.6, 92.0, -55.0), 8.4, 7.4, 5.0).breast = true
	# Shoulder blade, the hollows before and behind it, upper arm, the big muscle behind, elbow.
	p.lump(Vector3(9.0, 134.0, -31.0), Vector3(16.4, 105.0, -57.0), 6.4, 7.8, 8.0, FRONT, 0.05, 0.42)
	p.hollow(Vector3(29.5, 126.0, -14.0), Vector3(29.5, 92.0, -19.0), 5.6, 5.0, 10.0)
	p.lump(Vector3(16.0, 103.0, -58.0), Vector3(15.0, 87.0, -38.0), 7.8, 7.2, 10.0, FRONT, 0.45, 0.85)
	p.lump(Vector3(15.6, 116.0, -33.0), Vector3(15.2, 89.0, -33.0), 8.6, 7.0, 11.0, FRONT, 0.22, 0.85)
	p.lump(Vector3(14.6, 87.0, -37.0), Vector3(13.4, 64.0, -40.5), 7.6, 4.9, 7.0, FRONT, 0.9, 1.0)
	# Thigh, buttock, stifle, gaskin, fold of the flank.
	p.lump(Vector3(12.4, 116.0, 53.0), Vector3(16.8, 91.0, 39.0), 14.6, 9.6, 9.0, HIND, 0.08, 0.72)
	p.lump(Vector3(9.6, 121.0, 72.0), Vector3(12.8, 88.0, 62.0), 9.4, 7.2, 8.0, HIND, 0.10, 0.78)
	p.lump(Vector3(16.6, 93.0, 36.0), Vector3(15.8, 83.0, 37.5), 8.0, 7.4, 8.0, HIND, 0.7, 0.92)
	p.lump(Vector3(15.6, 88.0, 42.0), Vector3(13.4, 66.0, 59.0), 9.6, 5.6, 7.0, HIND, 0.85, 1.0)
	p.lump(Vector3(15.6, 89.0, 30.0), Vector3(15.0, 83.0, 13.0), 3.0, 2.0, 8.0, HIND, 0.5, 0.0)


static func _head(p: HoofPlan) -> void:
	p.head_ring = 15
	p.poll = Vector2(-98.0, 181.0)
	p.head_hangs = 46.0
	p.head_ring_at(6.0, -11.5, 12.2, 7.6, 1.55, -10.0, 0.10)
	p.head_ring_at(14.0, -12.0, 12.0, 8.8, 2.0, -36.0, 0.18)
	p.head_ring_at(22.0, -11.2, 11.0, 8.4, 2.0, -45.0, 0.18)
	p.head_ring_at(30.0, -9.6, 8.8, 6.2, 2.0, -46.0, 0.05)
	p.head_ring_at(38.0, -8.2, 6.9, 4.9, 2.0, -46.0, 0.0)
	p.head_ring_at(45.0, -7.4, 6.0, 4.9, 2.0, -45.0, 0.0)
	p.head_ring_at(51.0, -7.2, 5.7, 5.3, 2.0, -44.0, 0.05)
	p.head_ring_at(54.6, -7.4, 4.5, 4.5, 2.0, -44.0, 0.05)
	p.head_ring_at(56.3, -7.6, 2.2, 2.6, 2.0, -44.0, 0.05)
	p.head_ring_at(HEAD_LONG, -7.6, 0.25, 0.25, 2.0, -44.0, 0.0)
	var add := func(a: Vector3, b: Vector3, thick_a: float, thick_b: float, soft: float) -> void:
		p.lump(p.on_head(a.x, a.y, a.z), p.on_head(b.x, b.y, b.z), thick_a, thick_b, soft)
	var cut := func(a: Vector3, b: Vector3, thick_a: float, thick_b: float, soft: float) -> void:
		p.hollow(p.on_head(a.x, a.y, a.z), p.on_head(b.x, b.y, b.z), thick_a, thick_b, soft)
	# Broad forehead, brow, cheek bone, round cheek, jaw, straight bridge of the nose.
	add.call(Vector3(1.6, 6.0, -2.6), Vector3(3.2, 16.0, -2.4), 3.4, 3.4, 4.0)
	add.call(Vector3(7.0, 16.5, -4.4), Vector3(7.4, 20.5, -4.8), 2.2, 1.9, 3.0)
	add.call(Vector3(6.8, 23.0, -9.4), Vector3(5.0, 34.0, -8.2), 1.3, 1.0, 2.6)
	add.call(Vector3(4.4, 13.0, -16.5), Vector3(4.2, 19.0, -15.2), 6.4, 5.4, 4.0)
	add.call(Vector3(3.4, 28.0, -14.0), Vector3(2.4, 42.0, -11.6), 2.5, 1.9, 3.5)
	add.call(Vector3(1.4, 20.0, -1.9), Vector3(1.2, 46.0, -2.8), 1.9, 1.7, 3.0)
	# Soft muzzle, wide nostrils with a rim, lips and chin.
	add.call(Vector3(2.0, 50.0, -6.0), Vector3(2.8, 50.0, -7.6), 4.0, 3.5, 3.0)
	add.call(Vector3(3.2, 52.6, -4.4), Vector3(4.2, 49.0, -5.0), 1.7, 1.4, 1.6)
	cut.call(Vector3(3.7, 55.2, -5.2), Vector3(5.0, 52.2, -5.8), 1.15, 1.0, 0.7)
	cut.call(Vector3(5.0, 52.2, -5.8), Vector3(5.9, 49.2, -5.0), 0.8, 0.3, 0.7)
	add.call(Vector3(0.0, 52.6, -11.0), Vector3(2.0, 50.0, -11.4), 1.9, 1.7, 1.6)
	add.call(Vector3(0.0, 47.0, -12.4), Vector3(0.0, 50.0, -12.6), 1.9, 1.8, 2.4)
	cut.call(Vector3(0.0, 56.5, -10.0), Vector3(3.8, 53.0, -10.2), 0.38, 0.38, 0.8)
	cut.call(Vector3(3.8, 53.0, -10.2), Vector3(5.0, 45.0, -10.2), 0.38, 0.28, 0.8)
	p.jaw_from = 18.0
	p.mouth_up = -10.2
	p.eye_at = p.on_head(7.6, 19.6, -7.2)
	p.eye_size = 2.75
	p.eye_deep = 0.40
	p.eye_out = p.on_head(1.0, 0.28, 0.06) - p.on_head(0.0, 0.0, 0.0)
	p.iris = Color(0.052, 0.024, 0.012)
	p.pupil = 0.74
	p.slit = -0.45
	p.lid = Color(0.022, 0.016, 0.013)
	p.lash = 2.2
	p.ear_at = p.on_head(4.4, 2.6, -1.8)
	p.ear_way = Vector3(0.24, 1.0, -0.22)
	p.ear_front = Vector3(0.50, 0.0, -1.0)
	p.ear_long = 15.0
	p.ear_wide = 7.4
	p.ear_round = 0.30
	p.ear_inside = Color(0.16, 0.095, 0.062)
	p.nose_size = Vector3.ZERO


static func _legs(p: HoofPlan) -> void:
	p.front = [Vector3(11.0, 130.0, -36.0), Vector3(14.6, 85.0, -35.0), Vector3(13.2, 45.0, -41.5), Vector3(12.8, 15.0, -41.5)]
	p.hind = [Vector3(12.0, 118.0, 55.0), Vector3(16.2, 86.5, 35.0), Vector3(13.2, 57.5, 68.0), Vector3(12.8, 16.0, 63.5)]
	# Dry legs: broad flat knees and hocks, thin bones with the tendon behind, round fetlocks.
	p.front_shape = [
		[1.00, 0.5, 4.0, 3.4], [1.14, 0.4, 7.2, 5.2], [1.30, 0.5, 6.5, 4.9], [1.60, 0.3, 4.9, 4.0], [1.84, 0.0, 4.1, 3.8], [2.0, -0.2, 4.7, 4.4], [2.16, 0.4, 4.1, 3.7], [2.40, 0.6, 3.2, 2.5], [2.70, 0.5, 3.1, 2.4],
		[2.90, 0.5, 3.9, 3.1], [3.04, 0.5, 4.4, 3.6], [3.35, 0.0, 3.3, 3.2], [3.75, 0.0, 4.2, 4.4], [3.95, 0.1, 4.9, 5.2]]
	p.hind_shape = [
		[1.02, 2.5, 2.6, 2.6], [1.16, 2.2, 6.0, 4.6], [1.40, 1.4, 7.2, 4.8], [1.66, 1.5, 5.8, 3.8], [1.86, 2.2, 5.3, 3.4], [2.0, 1.5, 5.7, 4.1], [2.14, 0.6, 4.7, 3.8], [2.38, 0.6, 3.7, 2.8], [2.70, 0.4, 3.4, 2.6],
		[2.90, 0.5, 4.1, 3.2], [3.04, 0.4, 4.5, 3.7], [3.35, 0.0, 3.4, 3.3], [3.75, 0.0, 4.2, 4.4], [3.95, 0.1, 4.9, 5.2]]
	p.hoof_long = 13.5
	p.hoof_wide = 11.6
	p.hoof_high = 8.8
	p.hoof_turn = 0.05
	p.front_lying = [Vector2(-36.0, 65.0), Vector2(-30.0, 15.0), Vector2(-62.0, 8.0), Vector2(-34.0, 6.0)]
	p.hind_lying = [Vector2(52.0, 56.0), Vector2(20.0, 30.0), Vector2(53.0, 10.0), Vector2(18.0, 6.0)]
	p.tail_points = [[72.0, 134.5, 4.0], [80.0, 131.5, 4.0], [85.5, 123.0, 3.6], [87.0, 108.0, 2.6], [87.0, 94.0, 1.0]]


# --- Coat -----------------------------------------------------------------------------

static func _paint(p: HoofPlan, coat: Coat) -> void:
	p.tail_colors = [coat.body.lerp(coat.mane, 0.5), coat.mane, coat.mane]
	var spot: Callable = BirdPlan.spot
	p.coat = func(c: AnimalSketch.SkinPoint, at: Vector3, ring: float, _angle: float) -> void:
		Beasts._fur(c, coat.body, 0.62, 0.22)
		c.gloss = 0.14
		var head: float = smoothstep(14.4, 15.4, ring)
		var neck: float = smoothstep(9.6, 11.0, ring) * (1.0 - head)
		# Soft painted light on what is round, shade where parts meet.
		var light: float = 0.75 * spot.call(at, Vector3(17.0, 128.0, 52.0), Vector3(15.0, 13.0, 20.0), 1.0) + 0.60 * spot.call(at, Vector3(20.0, 112.0, -50.0), Vector3(12.0, 19.0, 12.0), 1.0) \
				+ 0.50 * spot.call(at, Vector3(25.0, 108.0, 2.0), Vector3(12.0, 17.0, 26.0), 1.0) + 0.45 * spot.call(at, Vector3(8.0, 146.0, -72.0), Vector3(8.0, 18.0, 14.0), 1.0) \
				+ 0.55 * spot.call(at, Vector3(18.0, 102.0, 50.0), Vector3(12.0, 13.0, 16.0), 1.0)
		var shade: float = 0.60 * spot.call(at, Vector3(23.0, 108.0, -20.0), Vector3(9.0, 26.0, 6.0), 1.0) + 0.55 * spot.call(at, Vector3(23.0, 104.0, 27.0), Vector3(9.0, 19.0, 7.0), 1.0) \
				+ 0.45 * spot.call(at, Vector3(12.0, 124.0, -70.0), Vector3(8.0, 17.0, 7.0), 1.0) + 0.85 * smoothstep(9.0, 3.0, at.x) * smoothstep(104.0, 88.0, at.y) * smoothstep(-40.0, -30.0, at.z)
		c.blend(coat.deep, 0.55 * smoothstep(128.0, 143.0, at.y) * (1.0 - neck) * (1.0 - head))
		c.blend(coat.warm, light)
		c.blend(coat.warm, 0.55 * smoothstep(96.0, 78.0, at.y))
		c.blend(coat.deep, shade)
		if head > 0.0:
			_paint_face(p, c, coat, at, head)
	p.leg_coat = func(c: AnimalSketch.SkinPoint, front: bool, share: float, at: Vector3) -> void:
		p.coat.call(c, at, 5.0, 1.5)
		c.blend(coat.points, coat.stockings * smoothstep(1.35 if front else 1.55, 2.0, share))
		# One white sock behind.
		if not front:
			c.blend(coat.white, coat.sock * smoothstep(2.62, 2.74, share + 0.05 * sin(at.x * 1.3 + at.z)))


static func _paint_face(p: HoofPlan, c: AnimalSketch.SkinPoint, coat: Coat, at: Vector3, head: float) -> void:
	var on: Vector3 = p.from_head(at * p.grown) / p.grown
	var spot: Callable = BirdPlan.spot
	c.blend(coat.warm, 0.5 * head * spot.call(on, Vector3(8.0, 16.0, -15.0), Vector3(6.0, 9.0, 7.0), 1.0))
	c.blend(coat.deep, 0.55 * head * spot.call(on, Vector3(6.0, 31.0, -5.5), Vector3(5.0, 9.0, 2.6), 1.0))
	c.blend(coat.deep, 0.6 * head * spot.call(on, Vector3(7.6, 19.6, -7.4), Vector3(5.0, 6.0, 4.6), 1.0))
	# Star and blaze, narrow and uneven.
	var wide: float = 1.5 + 1.6 * smoothstep(20.0, 14.0, on.y) + 0.5 * sin(on.y * 0.31 + 1.0)
	c.blend(coat.white, coat.blaze * head * smoothstep(wide + 0.8, wide - 0.4, on.x) * smoothstep(8.5, 11.5, on.y) * smoothstep(48.0, 44.0, on.y) * smoothstep(-9.0, -6.0, on.z))
	# Velvet muzzle, dark inside of nostril and mouth.
	c.blend(coat.points * 1.7, 0.92 * smoothstep(41.0, 48.5, on.y - 0.25 * on.z))
	c.blend(Color(0.012, 0.008, 0.007), 0.95 * spot.call(on, Vector3(4.6, 53.4, -5.5), Vector3(1.7, 2.6, 1.3), 0.6))
	c.blend(Color(0.014, 0.010, 0.009), 0.85 * smoothstep(0.75, 0.25, absf(on.z + 10.2)) * smoothstep(44.0, 46.0, on.y))
	if on.y > 44.0:
		c.amount *= 0.3
