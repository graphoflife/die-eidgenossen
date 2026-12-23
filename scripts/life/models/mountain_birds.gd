class_name MountainBirds
extends RefCounted
## Birds of prey, grouse and small birds of the high country, and the owl.

const DARK := Color(0.050, 0.030, 0.020)


## The kite's body without its colours and its forked tail.
static func _raptor() -> BirdPlan:
	var p: BirdPlan = BigBirds.kite()
	p.tail_fork = -0.06
	p.tail_fan = 0.45
	p.tail_length = 18.0
	p.tail_wide = 5.8
	p.extras = Callable()
	p.look = {}
	return p


## A big raptor at rest: upright, on strong legs, the head between the shoulders.
static func _sits_tall(p: BirdPlan, more: float, high: float, tail_up: float) -> void:
	p.breast_out(1.22, 1.6, 0.8)
	p.raise(high)
	p.tip_over(more)
	p.tail_lift = tail_up
	p.thigh = 3.2
	p.shank = 0.85
	p.toe = 4.6
	# The folded wing ends on the root of the tail's outer half.
	var way: float = p.posture - tail_up
	p.tip_at = p.tail_at + Vector2(cos(way), -sin(way)) * p.tail_length * 0.70


## The ridge over the eye gives them the stern look.
static func _brow(sketch: AnimalSketch, skin: BodySkin, p: BirdPlan, color: Color, simple: bool) -> void:
	for side: float in [-1.0, 1.0]:
		var line := PackedVector3Array()
		for at: Vector2 in [Vector2(-0.95, -0.30), Vector2(0.0, -0.36), Vector2(0.75, -0.20)]:
			line.append(skin.point(p.eye_ring + at.x, (p.eye_angle + at.y) * side))
		var thick: float = p.eye_size * 0.01
		sketch.tube(line, PackedFloat32Array([thick * 0.35, thick * 0.72, thick * 0.30]), AnimalSketch.SPINE, PackedFloat32Array([2, 2, 2]),
				func(c: AnimalSketch.SkinPoint, _along: float, _angle: float) -> void:
					c.folded = c.at
					BirdPlan.paint(c, color, color, 0.0, AnimalSketch.PLAIN, 0.15), 4 if simple else 7, 1 if simple else 3)


## Golden eagle: 2.1 m across, dark, golden neck, broad wings with open fingers.
## young: white in wing and root of the tail, as most of those that wander.
static func golden_eagle(young: bool) -> BirdPlan:
	var p: BirdPlan = _raptor()
	p.fill_out(1.12, 1.10)
	p.bill_above = [[-0.8, 0.45, 1.15, 1.15], [1.0, 0.50, 0.92, 1.12], [2.5, 0.05, 0.62, 0.85], [3.5, -0.95, 0.34, 0.50], [3.7, -2.1, 0.05, 0.08]]
	p.bill_below = [[-0.8, -0.75, 0.95, 0.50], [1.2, -0.85, 0.62, 0.38], [2.5, -1.0, 0.10, 0.10]]
	p.chord = 28.0
	p.arm = 35.0
	p.hand = 47.0
	p.tail_length = 22.0
	p.tail_wide = 6.6
	p.boots = true
	_sits_tall(p, 0.30, 5.0, 0.12)
	p.scale_by(1.30)
	p.feathers = 34.0
	var brown := Color(0.075, 0.042, 0.024)
	var gold := Color(0.42, 0.215, 0.065)
	var white := Color(0.68, 0.64, 0.56)
	p.iris = Color(0.42, 0.21, 0.05)
	p.bill_color = Color(0.70, 0.50, 0.09)
	p.bill_tip = Color(0.035, 0.035, 0.042)
	p.leg_color = Color(0.72, 0.51, 0.09)
	p.trousers = brown * 1.6
	p.coat = func(c: AnimalSketch.SkinPoint, _at: Vector3, ring: float, angle: float) -> void:
		BirdPlan.paint(c, brown.lerp(brown * 0.75, smoothstep(1.4, 2.4, angle)), brown * 2.4, 0.6, AnimalSketch.EDGED, 0.16)
		var nape: float = smoothstep(4.2, 5.6, ring) * smoothstep(2.3, 1.3, angle) * smoothstep(8.6, 7.4, ring)
		c.blend(gold, nape * 0.9)
		if nape > 0.4:
			c.kind = AnimalSketch.STREAKED
			c.second = brown
	p.coverts = func(c: AnimalSketch.SkinPoint, out: float, back: float) -> void:
		BirdPlan.paint(c, brown.lerp(Color(0.20, 0.120, 0.062), smoothstep(0.15, 0.55, back) * smoothstep(1.0, 0.5, out)), brown * 2.8, 0.65, AnimalSketch.EDGED, 0.18)
	p.quills = func(c: AnimalSketch.SkinPoint, primary: bool, u: float, t: float, _s: float) -> void:
		BirdPlan.paint(c, DARK * 0.9, DARK * 2.4, 0.4, AnimalSketch.BARRED_QUILL, 0.24)
		if young:
			c.blend(white, smoothstep(0.66, 0.50, t) * (smoothstep(0.75, 0.3, u) if primary else smoothstep(0.3, 0.8, u)))
	p.tail = func(c: AnimalSketch.SkinPoint, _u: float, t: float, _s: float) -> void:
		BirdPlan.paint(c, Color(0.085, 0.055, 0.036), DARK * 0.7, 0.5, AnimalSketch.BARRED_QUILL, 0.2)
		if young:
			c.blend(white, smoothstep(0.66, 0.58, t))
		c.blend(DARK * 0.7, smoothstep(0.70, 0.78, t))
	p.look = {&"below": Color(0.17, 0.115, 0.075, 0.25)}
	p.extras = func(sketch: AnimalSketch, skin: BodySkin, simple: bool) -> void:
		_brow(sketch, skin, p, brown * 1.3, simple)
	return p


## Bearded vulture: 2.7 m across, slim pointed wings, long wedge of a tail,
## rusty yellow below from the iron earth it bathes in, black mask and beard.
static func bearded_vulture() -> BirdPlan:
	var p: BirdPlan = _raptor()
	p.fill_out(1.05, 1.06)
	p.bill_above = [[-0.8, 0.45, 1.05, 1.05], [1.4, 0.45, 0.80, 0.95], [3.2, 0.15, 0.55, 0.80], [4.4, -0.85, 0.32, 0.50], [4.6, -2.0, 0.05, 0.08]]
	p.bill_below = [[-0.8, -0.70, 0.90, 0.45], [1.6, -0.75, 0.58, 0.34], [3.3, -0.90, 0.10, 0.10]]
	p.chord = 21.5
	p.arm = 35.0
	p.hand = 54.0
	p.tip_angle = 0.42
	p.tip_round = 0.06
	p.fingers = 0.6
	p.tail_length = 33.0
	p.tail_wide = 6.0
	p.tail_fork = -0.42
	p.tail_open = 0.085
	p.tail_fan = 0.35
	p.boots = true
	_sits_tall(p, 0.26, 5.5, 0.22)
	p.scale_by(1.55)
	p.feathers = 34.0
	var slate := Color(0.070, 0.066, 0.068)
	var rust := Color(0.62, 0.315, 0.105)
	var cream := Color(0.78, 0.66, 0.47)
	var black := Color(0.014, 0.013, 0.014)
	p.iris = Color(0.80, 0.66, 0.34)
	p.pupil = 0.34
	p.bill_color = Color(0.16, 0.15, 0.15)
	p.bill_tip = Color(0.10, 0.10, 0.11)
	p.leg_color = Color(0.33, 0.33, 0.35)
	p.trousers = rust
	p.coat = func(c: AnimalSketch.SkinPoint, _at: Vector3, ring: float, angle: float) -> void:
		BirdPlan.paint(c, slate, cream * 0.7, 0.45, AnimalSketch.STREAKED, 0.2)
		c.blend(rust.lerp(cream, 0.25), maxf(smoothstep(1.35, 1.75, angle), smoothstep(4.0, 5.0, ring)))
		c.blend(cream, smoothstep(5.6, 6.6, ring))
		c.blend(black, smoothstep(7.0, 7.5, ring) * BirdPlan.spot(Vector3(angle, 0, 0), Vector3(1.30, 0, 0), Vector3(0.42, 1, 1), 0.3))
		c.blend(black, smoothstep(8.3, 8.8, ring))
	SongBirds.plain_wing(p, slate, slate * 0.8, cream * 0.55, 0.45, 0.28)
	p.look = {&"below": Color(0.13, 0.125, 0.125, 0.3)}
	p.extras = func(sketch: AnimalSketch, skin: BodySkin, simple: bool) -> void:
		_brow(sketch, skin, p, black, simple)
		# The beard: stiff black bristles under the bill.
		var root: Vector3 = skin.middle(8.8)
		for i: int in (3 if simple else 14):
			var x: float = sin(i * 2.4) * 0.007
			var long: float = lerpf(0.040, 0.062, fposmod(i * 0.618, 1.0))
			sketch.tube(PackedVector3Array([root + Vector3(x, -0.012, -0.004), root + Vector3(x * 1.2, -0.012 - long * 0.5, -0.016), root + Vector3(x * 0.8, -0.012 - long, -0.018)]),
					PackedFloat32Array([0.0040, 0.0032, 0.0005]), AnimalSketch.SPINE, PackedFloat32Array([2, 2, 2]), func(c: AnimalSketch.SkinPoint, _along: float, _angle: float) -> void:
						c.folded = c.at
						BirdPlan.paint(c, black, black, 0.0, AnimalSketch.PLAIN, 0.2), 4, 2)
	return p


## Buzzard: 1.2 m, brown, pale band across the breast, short round tail.
static func buzzard() -> BirdPlan:
	var p: BirdPlan = _raptor()
	p.chord = 26.0
	p.arm = 33.0
	p.hand = 43.0
	p.tail_length = 18.0
	p.fill_out(1.06, 1.08)
	p.bill(0.85, 0.92)
	p.tip_at = Vector2(26.0, 6.8)
	p.scale_by(0.78)
	var brown := Color(0.125, 0.072, 0.040)
	var pale := Color(0.60, 0.50, 0.37)
	p.iris = Color(0.20, 0.10, 0.04)
	p.trousers = brown * 1.3
	p.coat = func(c: AnimalSketch.SkinPoint, _at: Vector3, ring: float, angle: float) -> void:
		BirdPlan.paint(c, brown, pale * 0.8, 0.5, AnimalSketch.EDGED, 0.14)
		var low: float = smoothstep(1.5, 1.9, angle)
		if low > 0.5 and ring < 4.0:
			BirdPlan.paint(c, brown * 1.5, pale, 0.9, AnimalSketch.BARRED, 0.12)
		c.blend(pale, low * smoothstep(3.3, 3.8, ring) * smoothstep(4.9, 4.4, ring) * 0.8)
	p.coverts = func(c: AnimalSketch.SkinPoint, _out: float, _back: float) -> void:
		BirdPlan.paint(c, brown, pale * 0.7, 0.6, AnimalSketch.EDGED, 0.16)
	p.quills = func(c: AnimalSketch.SkinPoint, _primary: bool, _u: float, t: float, _s: float) -> void:
		BirdPlan.paint(c, brown * 0.95, brown * 0.5, 0.8, AnimalSketch.BARRED_QUILL, 0.2)
		c.blend(DARK * 0.6, smoothstep(0.88, 0.94, t))
	p.tail = func(c: AnimalSketch.SkinPoint, _u: float, t: float, _s: float) -> void:
		BirdPlan.paint(c, Color(0.24, 0.165, 0.105), brown * 0.6, 0.95, AnimalSketch.BARRED_QUILL, 0.2)
		c.blend(DARK, smoothstep(0.86, 0.92, t))
	p.look = {&"below": Color(0.55, 0.49, 0.41, 0.6)}
	return p


## Kestrel cock: 75 cm, chestnut with dots, grey head and long grey tail with a black band.
static func kestrel() -> BirdPlan:
	var p: BirdPlan = _raptor()
	p.chord = 17.0
	p.arm = 26.0
	p.hand = 54.0
	p.tip_angle = 0.40
	p.tip_round = 0.03
	p.fingers = 0.15
	p.tail_length = 36.0
	p.tail_wide = 5.2
	p.fill_out(0.92, 1.12)
	p.bill(0.72, 0.85)
	p.eye_size = 0.92
	p.tip_at = Vector2(37.0, 4.0)
	p.scale_by(0.46)
	var chestnut := Color(0.40, 0.150, 0.055)
	var grey := Color(0.235, 0.260, 0.295)
	var buff := Color(0.68, 0.50, 0.31)
	var black := Color(0.018, 0.018, 0.020)
	p.iris = Color(0.030, 0.017, 0.010)
	p.trousers = buff
	p.coat = func(c: AnimalSketch.SkinPoint, _at: Vector3, ring: float, angle: float) -> void:
		BirdPlan.paint(c, chestnut.lerp(buff, smoothstep(1.4, 1.7, angle)), black, 0.75, AnimalSketch.DOTTED if angle < 1.5 else AnimalSketch.STREAKED, 0.15)
		c.blend(grey, smoothstep(0.7, 0.2, ring) * smoothstep(1.6, 1.3, angle))
		var head: float = smoothstep(5.0, 5.8, ring)
		c.blend(grey.lerp(buff * 1.1, smoothstep(1.6, 1.9, angle)), head)
		c.amount *= 1.0 - 0.7 * head
		c.blend(black, smoothstep(6.9, 7.3, ring) * smoothstep(8.4, 8.0, ring) * BirdPlan.spot(Vector3(angle, 0, 0), Vector3(1.68, 0, 0), Vector3(0.34, 1, 1), 0.3) * 0.85)
	p.coverts = func(c: AnimalSketch.SkinPoint, out: float, _back: float) -> void:
		BirdPlan.paint(c, chestnut.lerp(black * 2.0, smoothstep(0.70, 0.85, out)), black, 0.8, AnimalSketch.DOTTED, 0.18)
	p.quills = func(c: AnimalSketch.SkinPoint, primary: bool, _u: float, _t: float, _s: float) -> void:
		BirdPlan.paint(c, Color(0.045, 0.036, 0.032) if primary else chestnut, buff if primary else black, 0.4, AnimalSketch.BARRED_QUILL, 0.22)
	p.tail = func(c: AnimalSketch.SkinPoint, _u: float, t: float, _s: float) -> void:
		BirdPlan.paint(c, grey, grey, 0.0, AnimalSketch.QUILL, 0.22)
		c.blend(black, smoothstep(0.78, 0.82, t))
		c.blend(Color(0.75, 0.74, 0.70), smoothstep(0.95, 0.97, t))
	p.look = {&"below": Color(0.66, 0.58, 0.47, 0.7)}
	return p


## Tawny owl: 38 cm, round head with a face disc and black eyes.
static func tawny_owl() -> BirdPlan:
	var p: BirdPlan = _raptor()
	p.tip_over(0.62)
	p.fill_out(1.30, 1.0)
	for ring: Array in p.rings:
		var head: float = smoothstep(0.5, 1.2, ring[4])
		ring[2] *= lerpf(1.0, 1.95, head)
		ring[3] *= lerpf(1.0, 1.85, head)
		ring[0] -= 1.4 * head
	# The face ends flat.
	p.rings[-1][2] *= 0.75
	p.rings[-1][3] *= 0.75
	p.eye_size = 1.25
	p.eye_angle = 0.98
	p.eye_ring = 8.05
	p.iris = Color(0.014, 0.010, 0.010)
	p.bill(0.75, 0.72)
	p.chord = 25.0
	p.arm = 28.0
	p.hand = 37.0
	p.tip_round = 0.28
	p.tail_length = 16.0
	p.tip_at = Vector2(p.tip_at.x * 0.62, p.tip_at.y * 0.9)
	p.scale_by(0.74)
	p.feather_body = 1.5
	var brown := Color(0.215, 0.130, 0.072)
	var pale := Color(0.62, 0.52, 0.39)
	p.bill_color = Color(0.58, 0.52, 0.30)
	p.bill_tip = p.bill_color
	p.trousers = pale
	p.leg_color = pale * 0.8
	p.coat = func(c: AnimalSketch.SkinPoint, _at: Vector3, ring: float, angle: float) -> void:
		BirdPlan.paint(c, brown.lerp(pale, smoothstep(1.4, 1.9, angle) * 0.75), DARK * 1.1, 0.9, AnimalSketch.STREAKED, 0.08)
		var face: float = smoothstep(7.2, 7.7, ring)
		c.blend(pale * 0.95, face * 0.9)
		c.amount *= 1.0 - 0.8 * face
		c.blend(DARK, smoothstep(6.95, 7.2, ring) * smoothstep(7.6, 7.35, ring) * 0.7)
	p.coverts = func(c: AnimalSketch.SkinPoint, _out: float, back: float) -> void:
		BirdPlan.paint(c, brown, pale if back > 0.5 else DARK, 0.8, AnimalSketch.DOTTED if back > 0.5 else AnimalSketch.STREAKED, 0.1)
	p.quills = func(c: AnimalSketch.SkinPoint, _primary: bool, _u: float, _t: float, _s: float) -> void:
		BirdPlan.paint(c, brown * 0.75, pale * 0.75, 0.8, AnimalSketch.BARRED_QUILL, 0.12)
	p.tail = func(c: AnimalSketch.SkinPoint, _u: float, _t: float, _s: float) -> void:
		BirdPlan.paint(c, brown, DARK, 0.5, AnimalSketch.BARRED_QUILL, 0.12)
	return p


# --- Grouse ------------------------------------------------------------------------

static func _grouse() -> BirdPlan:
	var p: BirdPlan = BigBirds.hen(0)
	p.extras = Callable()
	p.tail_upright = false
	p.tail_lift = -0.12
	p.tail_length = 12.0
	p.tail_wide = 3.6
	p.wing_top = 0.45
	# Lower and longer than a hen, with a level back.
	p.rings[0] = [17.0, 22.6, 1.8, 2.8, 0.0]
	p.rings[1] = [13.0, 22.4, 4.4, 5.2, 0.0]
	p.rings[2] = [7.4, 21.8, 6.9, 7.2, 0.0]
	for i: int in range(3, 6):
		p.rings[i][2] *= 0.86
	p.tail_at = Vector2(14.5, 23.2)
	p.wrist_at = Vector2(-6.5, 20.6)
	p.tip_at = Vector2(16.0, 21.2)
	p.wing_high = 9.6
	p.raise(-4.6)
	# Shorter neck than a hen.
	for ring: Array in p.rings:
		ring[1] -= 5.0 * clampf(ring[4], 0.0, 1.0)
		ring[0] -= 0.8 * clampf(ring[4], 0.0, 1.0)
	p.arm = 13.0
	p.hand = 19.0
	p.chord = 14.0
	p.bill(0.75, 0.85)
	p.iris = Color(0.055, 0.030, 0.015)
	p.pupil = 0.6
	p.bill_color = Color(0.030, 0.028, 0.030)
	p.bill_tip = p.bill_color
	p.sickles = 0.0
	return p


## Red comb over the eye, both sides.
static func _brows(p: BirdPlan, high: float) -> void:
	p.extras = func(sketch: AnimalSketch, skin: BodySkin, _simple: bool) -> void:
		for side: float in [-1.0, 1.0]:
			var points := PackedVector3Array()
			for at: float in [-0.45, 0.0, 0.45]:
				var out: Vector3 = skin.point(p.eye_ring + at, side * (p.eye_angle - 0.42 - 0.1 * (0.45 - absf(at))))
				points.append(out)
			sketch.tube(points, PackedFloat32Array([0.0012 * high, 0.0030 * high, 0.0012 * high]), AnimalSketch.SPINE, PackedFloat32Array([2, 2, 2]),
					func(c: AnimalSketch.SkinPoint, _along: float, _angle: float) -> void:
						c.folded = c.at
						BirdPlan.paint(c, Color(0.62, 0.030, 0.018), Color(0.35, 0.02, 0.01), 0.4, AnimalSketch.PLAIN, 0.25), 6, 3)


## 36 cm. Grey-brown with white wings in summer, all white in winter but for the
## black tail; feathered feet.
static func ptarmigan(winter: bool) -> BirdPlan:
	var p: BirdPlan = _grouse()
	p.scale_by(0.72)
	p.fill_out(1.06, 1.05)
	p.shank *= 1.6
	var white := Color(0.80, 0.80, 0.78)
	var grey := Color(0.205, 0.165, 0.125)
	var black := Color(0.020, 0.019, 0.020)
	p.leg_color = white
	p.trousers = white
	p.coat = func(c: AnimalSketch.SkinPoint, _at: Vector3, ring: float, angle: float) -> void:
		if winter:
			BirdPlan.paint(c, white, white * 0.82, 0.35, AnimalSketch.EDGED, 0.12)
			c.blend(black, smoothstep(10.2, 10.7, ring) * BirdPlan.spot(Vector3(angle, 0, 0), Vector3(1.30, 0, 0), Vector3(0.32, 1, 1), 0.3))
		else:
			BirdPlan.paint(c, grey, black.lerp(Color(0.52, 0.44, 0.32), 0.35), 0.85, AnimalSketch.WAVED if ring < 6.0 else AnimalSketch.BARRED, 0.12)
			c.blend(white, smoothstep(2.05, 2.35, angle) * smoothstep(5.0, 3.6, ring))
	p.coverts = func(c: AnimalSketch.SkinPoint, out: float, back: float) -> void:
		BirdPlan.paint(c, white, white * 0.8, 0.4, AnimalSketch.EDGED, 0.12)
		if not winter:
			c.blend(grey, smoothstep(0.42, 0.25, out) * smoothstep(0.9, 0.6, back))
	p.quills = func(c: AnimalSketch.SkinPoint, _primary: bool, _u: float, _t: float, s: float) -> void:
		BirdPlan.paint(c, white, white * 0.8, 0.3, AnimalSketch.QUILL, 0.15)
		c.blend(black, 0.7 * smoothstep(0.2, 0.05, absf(s)))
	p.tail = func(c: AnimalSketch.SkinPoint, u: float, _t: float, _s: float) -> void:
		BirdPlan.paint(c, (white if winter else grey) if u < 0.15 else black, white, 0.2, AnimalSketch.QUILL, 0.2)
	_brows(p, 0.9)
	return p


## Black cock: 55 cm, blue-black, white wing bar, tail like a lyre with white
## below. The hen is barred brown.
static func black_grouse(cock: bool) -> BirdPlan:
	var p: BirdPlan = _grouse()
	p.scale_by(1.12 if cock else 0.90)
	var black := Color(0.014, 0.015, 0.021)
	var white := Color(0.80, 0.79, 0.76)
	var rust := Color(0.30, 0.165, 0.075)
	p.leg_color = Color(0.13, 0.105, 0.085)
	p.trousers = white * 0.7 if cock else rust * 1.2
	if cock:
		p.tail_length = 19.0
		p.tail_fork = 0.55
		p.tail_open = 0.17
		p.tail_closed = 0.11
		p.tail_lift = 0.22
		p.look = {&"sheen_a": Color(0.012, 0.024, 0.070).linear_to_srgb(), &"sheen_b": Color(0.012, 0.030, 0.045).linear_to_srgb()}
		p.coat = func(c: AnimalSketch.SkinPoint, _at: Vector3, ring: float, angle: float) -> void:
			BirdPlan.paint(c, black, black * 2.2, 0.4, AnimalSketch.EDGED, 0.40)
			c.sheen = 0.35
			c.blend(white, smoothstep(1.6, 0.9, ring) * smoothstep(1.8, 2.2, angle))
		p.coverts = func(c: AnimalSketch.SkinPoint, _out: float, back: float) -> void:
			BirdPlan.paint(c, Color(0.030, 0.026, 0.026), black * 2.5, 0.4, AnimalSketch.EDGED, 0.3)
			c.blend(white, smoothstep(0.88, 0.94, back))
		p.quills = func(c: AnimalSketch.SkinPoint, primary: bool, _u: float, t: float, _s: float) -> void:
			BirdPlan.paint(c, Color(0.040, 0.034, 0.032), black, 0.3, AnimalSketch.QUILL, 0.25)
			c.blend(white, 0.0 if primary else smoothstep(0.62, 0.5, t))
		p.tail = func(c: AnimalSketch.SkinPoint, _u: float, _t: float, _s: float) -> void:
			BirdPlan.paint(c, black, black * 2.0, 0.3, AnimalSketch.QUILL, 0.35)
		_brows(p, 1.6)
	else:
		_barred(p, rust)
	return p


## Capercaillie cock: 90 cm, slate with a green breast and brown wings; the hen
## 60 cm, barred with a rusty breast.
static func capercaillie(cock: bool) -> BirdPlan:
	var p: BirdPlan = _grouse()
	p.scale_by(1.75 if cock else 1.22)
	var slate := Color(0.055, 0.058, 0.066)
	var black := Color(0.018, 0.019, 0.022)
	var brown := Color(0.115, 0.062, 0.034)
	var white := Color(0.78, 0.77, 0.73)
	p.leg_color = Color(0.14, 0.11, 0.09)
	p.tail_length *= 1.35
	p.trousers = slate if cock else Color(0.40, 0.25, 0.13)
	if cock:
		p.bill(1.25, 1.35)
		p.bill_color = Color(0.66, 0.60, 0.44)
		p.bill_tip = p.bill_color * 0.9
		p.feather_body = 2.4
		p.look = {&"sheen_a": Color(0.010, 0.14, 0.09).linear_to_srgb(), &"sheen_b": Color(0.02, 0.08, 0.13).linear_to_srgb()}
		p.coat = func(c: AnimalSketch.SkinPoint, _at: Vector3, ring: float, angle: float) -> void:
			BirdPlan.paint(c, slate, slate * 2.0, 0.5, AnimalSketch.WAVED, 0.25)
			var breast: float = smoothstep(3.9, 4.6, ring) * smoothstep(6.6, 5.9, ring) * smoothstep(1.3, 1.8, angle)
			c.blend(Color(0.012, 0.050, 0.036), breast)
			c.sheen = breast * 0.8
			c.blend(white, smoothstep(2.3, 2.7, angle) * smoothstep(1.9, 1.2, ring) * 0.7)
			c.blend(black, smoothstep(8.4, 9.4, ring))
		SongBirds.plain_wing(p, brown, brown * 0.85, brown * 1.8, 0.5, 0.2)
		p.tail = func(c: AnimalSketch.SkinPoint, _u: float, t: float, _s: float) -> void:
			BirdPlan.paint(c, black, white, 0.0, AnimalSketch.QUILL, 0.22)
			c.blend(white, 0.35 * smoothstep(0.60, 0.64, t) * smoothstep(0.72, 0.68, t))
		_brows(p, 2.2)
	else:
		_barred(p, Color(0.33, 0.175, 0.075))
	return p


static func _barred(p: BirdPlan, rust: Color) -> void:
	var pale := Color(0.60, 0.48, 0.33)
	p.coat = func(c: AnimalSketch.SkinPoint, _at: Vector3, ring: float, angle: float) -> void:
		BirdPlan.paint(c, rust.lerp(pale, 0.45 * smoothstep(1.7, 2.4, angle) * smoothstep(5.0, 3.5, ring)), DARK * 0.9, 0.95, AnimalSketch.BARRED, 0.12)
	p.coverts = func(c: AnimalSketch.SkinPoint, _out: float, back: float) -> void:
		BirdPlan.paint(c, rust * 0.8, pale if back > 0.7 else DARK, 0.9, AnimalSketch.BARRED, 0.14)
	p.quills = func(c: AnimalSketch.SkinPoint, _primary: bool, _u: float, _t: float, _s: float) -> void:
		BirdPlan.paint(c, rust * 0.45, pale * 0.7, 0.6, AnimalSketch.BARRED_QUILL, 0.16)
	p.tail = func(c: AnimalSketch.SkinPoint, _u: float, _t: float, _s: float) -> void:
		BirdPlan.paint(c, rust, DARK, 0.95, AnimalSketch.BARRED_QUILL, 0.16)


# --- Small ones ---------------------------------------------------------------------

## Water pipit: 16 cm; pink breast and grey head in summer, streaked in winter.
static func water_pipit(summer: bool) -> BirdPlan:
	var p: BirdPlan = SongBirds._small_bird()
	p.fill_out(0.90, 0.90)
	p.bill(1.10, 0.52)
	p.tip_over(-0.15)
	p.raise(0.5)
	p.tail_length = 6.6
	p.scale_by(1.02)
	var brown := Color(0.200, 0.145, 0.098)
	var grey := Color(0.245, 0.240, 0.235)
	var pink := Color(0.66, 0.42, 0.31)
	var white := Color(0.70, 0.66, 0.57)
	p.leg_color = Color(0.035, 0.028, 0.026)
	p.bill_color = Color(0.04, 0.034, 0.030)
	p.trousers = white
	p.coat = func(c: AnimalSketch.SkinPoint, _at: Vector3, ring: float, angle: float) -> void:
		var low: float = smoothstep(1.35, 1.7, angle)
		BirdPlan.paint(c, brown.lerp(white, low), DARK * 1.5, 0.45 if summer and low > 0.5 and ring > 3.0 else 0.75, AnimalSketch.STREAKED, 0.12)
		if summer:
			c.blend(pink, low * smoothstep(2.6, 3.8, ring) * 0.9)
			c.blend(grey, smoothstep(6.2, 7.2, ring) * (1.0 - low))
		c.blend(white, smoothstep(8.4, 8.8, ring) * BirdPlan.spot(Vector3(angle, 0, 0), Vector3(0.86, 0, 0), Vector3(0.16, 1, 1), 0.4))
	SongBirds.plain_wing(p, brown, brown * 0.7, white, 0.65, 0.18)
	p.tail = func(c: AnimalSketch.SkinPoint, u: float, _t: float, _s: float) -> void:
		BirdPlan.paint(c, white if u > 0.85 else brown * 0.5, white, 0.3, AnimalSketch.QUILL, 0.2)
	return p


## Snow finch: 18 cm, grey head, brown back, much white in wing and tail.
static func snow_finch() -> BirdPlan:
	var p: BirdPlan = SongBirds._small_bird()
	p.fill_out(1.0, 0.94)
	p.bill(1.08, 0.88)
	p.tail_length = 6.4
	p.scale_by(1.18)
	var grey := Color(0.265, 0.270, 0.280)
	var brown := Color(0.190, 0.120, 0.075)
	var white := Color(0.80, 0.79, 0.76)
	var black := Color(0.020, 0.019, 0.020)
	p.bill_color = Color(0.05, 0.045, 0.045)
	p.leg_color = Color(0.03, 0.028, 0.028)
	p.trousers = white * 0.85
	p.coat = func(c: AnimalSketch.SkinPoint, _at: Vector3, ring: float, angle: float) -> void:
		BirdPlan.paint(c, brown.lerp(white * 0.92, smoothstep(1.3, 1.65, angle)), DARK, 0.45 * smoothstep(1.6, 1.3, angle), AnimalSketch.STREAKED, 0.12)
		c.blend(grey, smoothstep(5.4, 6.4, ring) * smoothstep(1.9, 1.5, angle))
		c.blend(black, smoothstep(8.8, 9.4, ring) * smoothstep(2.0, 2.3, angle))
	p.coverts = func(c: AnimalSketch.SkinPoint, out: float, back: float) -> void:
		BirdPlan.paint(c, white, white * 0.85, 0.3, AnimalSketch.EDGED, 0.15)
		c.blend(brown, smoothstep(0.30, 0.18, out) * smoothstep(0.75, 0.5, back))
	p.quills = func(c: AnimalSketch.SkinPoint, primary: bool, _u: float, _t: float, _s: float) -> void:
		BirdPlan.paint(c, black if primary else white, white, 0.3, AnimalSketch.QUILL, 0.2)
	p.tail = func(c: AnimalSketch.SkinPoint, u: float, t: float, _s: float) -> void:
		BirdPlan.paint(c, black if u < 0.2 else white, white, 0.2, AnimalSketch.QUILL, 0.2)
		c.blend(black, smoothstep(0.90, 0.94, t))
	return p
