class_name LakeBirds
extends RefCounted
## Birds of lakes and brooks: gull, grebe, dipper, grey wagtail.


## Black-headed gull: 38 cm, one metre across, pearl grey back, red bill and
## legs. White head with a dark ear spot in winter, chocolate mask in summer.
static func gull(summer: bool) -> BirdPlan:
	var p: BirdPlan = BigBirds._water_bird()
	p.fill_out(0.84, 0.92)
	p.bill_above = [[-0.8, 0.30, 0.80, 0.85], [0.8, 0.22, 0.44, 0.52], [2.6, 0.06, 0.25, 0.34], [3.9, -0.28, 0.13, 0.17], [4.5, -0.62, 0.04, 0.05]]
	p.bill_below = [[-0.8, -0.55, 0.70, 0.42], [1.6, -0.48, 0.34, 0.28], [3.2, -0.50, 0.18, 0.16], [4.0, -0.55, 0.04, 0.04]]
	# The neck is short and the head carried low.
	for ring: Array in p.rings:
		var up: float = clampf((ring[4] - 0.1) / 1.0, 0.0, 1.0)
		ring[1] -= 5.2 * up
		ring[0] -= 1.2 * up
		ring[0] *= 0.90
	p.breast_out(1.12, 0.9, 0.8)
	p.raise(2.4)
	p.shank = 0.36
	p.thigh = 1.5
	p.toe = 4.0
	p.shoulder = Vector3(4.6, 17.0, -7.0)
	p.arm = 21.0
	p.hand = 33.0
	p.chord = 12.6
	p.wrist_forward = 5.0
	p.tip_angle = 0.42
	p.tip_round = 0.0
	p.tail_length = 11.5
	p.tail_wide = 3.4
	p.tail_fork = 0.0
	p.tail_closed = 0.02
	p.tail_lift = 0.0
	p.tip_at = Vector2(25.0, 14.6)
	p.wrist_at = Vector2(-9.0, 13.6)
	p.wing_high = 5.4
	p.tail_at.x *= 0.90
	p.tip_over(0.17)
	p.tail_lift = 0.10
	p.scale_by(0.84)
	p.eye_size = 0.40
	var white := Color(0.86, 0.86, 0.84)
	var pearl := Color(0.50, 0.535, 0.575)
	var black := Color(0.016, 0.016, 0.018)
	var mask := Color(0.070, 0.036, 0.024)
	p.iris = Color(0.045, 0.022, 0.013)
	p.bill_color = Color(0.36, 0.030, 0.022) if summer else Color(0.62, 0.075, 0.035)
	p.bill_tip = p.bill_color * (0.8 if summer else 0.2)
	p.leg_color = Color(0.48, 0.040, 0.026) if summer else Color(0.62, 0.090, 0.040)
	p.trousers = white
	p.coat = func(c: AnimalSketch.SkinPoint, _at: Vector3, ring: float, angle: float) -> void:
		BirdPlan.paint(c, white, white * 0.92, 0.25, AnimalSketch.EDGED, 0.16)
		c.blend(pearl, smoothstep(1.15, 0.9, angle) * smoothstep(1.2, 2.0, ring) * smoothstep(6.6, 5.9, ring))
		if summer:
			c.blend(mask, smoothstep(8.5, 8.85, ring + 0.25 * smoothstep(1.4, 2.4, angle)))
			c.blend(white, smoothstep(9.75, 9.85, ring) * smoothstep(10.3, 10.15, ring) * (BirdPlan.spot(Vector3(angle, 0, 0), Vector3(p.eye_angle - 0.30, 0, 0), Vector3(0.09, 1, 1), 0.3) + BirdPlan.spot(Vector3(angle, 0, 0), Vector3(p.eye_angle + 0.30, 0, 0), Vector3(0.09, 1, 1), 0.3)))
		else:
			c.blend(Color(0.12, 0.10, 0.10), 0.9 * smoothstep(8.85, 9.1, ring) * smoothstep(9.55, 9.3, ring) * BirdPlan.spot(Vector3(angle, 0, 0), Vector3(1.38, 0, 0), Vector3(0.20, 1, 1), 0.45))
			c.blend(Color(0.35, 0.33, 0.33), 0.35 * smoothstep(9.7, 9.9, ring) * smoothstep(10.4, 10.2, ring) * smoothstep(1.3, 0.8, angle))
	p.coverts = func(c: AnimalSketch.SkinPoint, out: float, _back: float) -> void:
		BirdPlan.paint(c, pearl.lerp(white, smoothstep(0.72, 0.92, out)), pearl * 1.25, 0.25, AnimalSketch.EDGED, 0.2)
	p.quills = func(c: AnimalSketch.SkinPoint, primary: bool, u: float, t: float, _s: float) -> void:
		# White front edge of the hand, black tips.
		BirdPlan.paint(c, pearl.lerp(white, smoothstep(0.35, 0.7, u)) if primary else pearl, white, 0.35, AnimalSketch.QUILL, 0.22)
		if primary:
			c.blend(black, smoothstep(0.80, 0.86, t))
	p.tail = func(c: AnimalSketch.SkinPoint, _u: float, _t: float, _s: float) -> void:
		BirdPlan.paint(c, white, white * 0.9, 0.3, AnimalSketch.QUILL, 0.16)
	p.look = {&"below": Color(0.80, 0.82, 0.86, 0.9)}
	return p


## Great crested grebe: 48 cm, long white neck; in summer a black crest and a
## chestnut collar.
static func grebe(summer: bool) -> BirdPlan:
	var p: BirdPlan = BigBirds._water_bird()
	for ring: Array in p.rings:
		ring[1] += 6.5 * clampf((ring[4] - 0.2) / 0.8, 0.0, 1.0)
	p.fill_out(0.92, 0.82)
	p.bill_above = [[-0.8, 0.30, 0.75, 0.80], [1.0, 0.16, 0.48, 0.55], [3.4, -0.10, 0.27, 0.32], [5.6, -0.40, 0.04, 0.05]]
	p.bill_below = [[-0.8, -0.45, 0.65, 0.40], [1.6, -0.42, 0.34, 0.28], [4.0, -0.46, 0.16, 0.14], [5.4, -0.45, 0.03, 0.03]]
	p.webbed = false
	p.tail_length = 2.5
	p.tip_at = Vector2(14.0, 14.0)
	p.scale_by(0.95)
	var white := Color(0.82, 0.81, 0.78)
	var brown := Color(0.090, 0.066, 0.052)
	var rust := Color(0.34, 0.120, 0.040)
	var black := Color(0.020, 0.018, 0.019)
	p.iris = Color(0.52, 0.030, 0.018)
	p.pupil = 0.4
	p.bill_color = Color(0.55, 0.27, 0.24)
	p.bill_tip = Color(0.60, 0.46, 0.40)
	p.leg_color = Color(0.16, 0.17, 0.10)
	p.trousers = brown * 1.6
	p.coat = func(c: AnimalSketch.SkinPoint, _at: Vector3, ring: float, angle: float) -> void:
		BirdPlan.paint(c, brown.lerp(rust.lerp(white, 0.4), smoothstep(1.5, 2.0, angle)), brown * 2.2, 0.5, AnimalSketch.EDGED, 0.25)
		var neck: float = smoothstep(5.6, 6.6, ring)
		c.blend(white, neck * smoothstep(0.5, 0.8, angle))
		c.amount *= 1.0 - neck
		c.blend(black, smoothstep(8.4, 9.0, ring) * smoothstep(0.80, 0.62, angle))
		if summer:
			var ruff: float = smoothstep(7.7, 8.1, ring) * smoothstep(9.3, 8.9, ring) * smoothstep(0.7, 1.0, angle)
			c.blend(rust, ruff)
			c.blend(black, ruff * smoothstep(8.2, 7.9, ring))
	SongBirds.plain_wing(p, brown, brown * 0.9, brown * 2.0, 0.45, 0.22)
	if summer:
		p.extras = func(sketch: AnimalSketch, skin: BodySkin, simple: bool) -> void:
			for side: float in [-1.0, 1.0]:
				# Crest above, ruff at the cheek: small tufts of soft feathers.
				for i: int in (3 if simple else 9):
					var u: float = float(i) / (2 if simple else 8)
					var root: Vector3 = skin.point(9.0 + 0.5 * u, side * 0.35)
					var tip: Vector3 = root + Vector3(side * 0.010, 0.020 + 0.008 * u, 0.024 - 0.012 * u)
					_tuft(sketch, root, tip, 0.0042, black)
				for i: int in (3 if simple else 11):
					var u: float = float(i) / (2 if simple else 10)
					var root: Vector3 = skin.point(8.8, side * lerpf(0.9, 2.5, u))
					var middle: Vector3 = skin.middle(8.8)
					var tip: Vector3 = root + (root - middle).normalized() * 0.013 + Vector3(0, -0.002, 0.017)
					_tuft(sketch, root, tip, 0.0060, rust.lerp(black, 0.25 + 0.3 * sin(i * 2.0)))
	return p


static func _tuft(sketch: AnimalSketch, root: Vector3, tip: Vector3, wide: float, color: Color) -> void:
	sketch.tube(PackedVector3Array([root, root.lerp(tip, 0.55), tip]), PackedFloat32Array([wide * 0.8, wide, wide * 0.12]), AnimalSketch.SPINE, PackedFloat32Array([2, 2, 2]),
			func(c: AnimalSketch.SkinPoint, _along: float, _angle: float) -> void:
				c.folded = c.at
				BirdPlan.paint(c, color, color * 1.8, 0.4, AnimalSketch.PLAIN, 0.15), 5, 2)


## Dipper: 18 cm, round, dark, with a snow-white bib.
static func dipper() -> BirdPlan:
	var p: BirdPlan = SongBirds._small_bird()
	p.fill_out(1.16, 0.98)
	p.bill(1.25, 0.62)
	p.tail_length = 3.6
	p.tail_lift = 0.30
	p.raise(0.3)
	p.tip_at = Vector2(3.9, 4.4)
	p.scale_by(1.22)
	var brown := Color(0.052, 0.034, 0.027)
	var white := Color(0.83, 0.82, 0.79)
	var rust := Color(0.130, 0.048, 0.024)
	p.bill_color = Color(0.022, 0.020, 0.021)
	p.leg_color = Color(0.095, 0.070, 0.060)
	p.trousers = brown
	p.coat = func(c: AnimalSketch.SkinPoint, _at: Vector3, ring: float, angle: float) -> void:
		BirdPlan.paint(c, brown.lerp(brown * 1.8, smoothstep(5.6, 7.0, ring)), brown * 2.4, 0.35, AnimalSketch.EDGED, 0.2)
		c.blend(rust, smoothstep(1.6, 2.0, angle) * smoothstep(4.6, 3.6, ring))
		c.blend(white, smoothstep(4.3, 4.7, ring) * smoothstep(1.35, 1.55, angle - 0.35 * smoothstep(7.8, 9.0, ring)))
	SongBirds.plain_wing(p, brown, brown * 0.85, brown * 2.2, 0.4, 0.22)
	return p


## Grey wagtail: grey back, yellow below, the longest tail of all.
static func grey_wagtail(summer: bool) -> BirdPlan:
	var p: BirdPlan = SongBirds.wagtail()
	p.tail_length *= 1.10
	var grey := Color(0.215, 0.235, 0.250)
	var yellow := Color(0.76, 0.60, 0.045)
	var white := Color(0.80, 0.79, 0.74)
	var black := Color(0.018, 0.018, 0.020)
	p.leg_color = Color(0.32, 0.20, 0.14)
	p.trousers = yellow
	p.coat = func(c: AnimalSketch.SkinPoint, _at: Vector3, ring: float, angle: float) -> void:
		var low: float = smoothstep(1.35, 1.65, angle)
		BirdPlan.paint(c, grey.lerp(yellow, low), white, 0.15, AnimalSketch.EDGED, 0.12)
		c.blend(yellow, smoothstep(1.0, 0.4, ring))
		c.blend(white, smoothstep(8.4, 8.8, ring) * BirdPlan.spot(Vector3(angle, 0, 0), Vector3(0.88, 0, 0), Vector3(0.14, 1, 1), 0.4))
		var throat: float = smoothstep(6.8, 7.4, ring) * smoothstep(1.85, 2.05, angle)
		c.blend(black if summer else white, throat)
		c.blend(white, smoothstep(6.6, 7.2, ring) * BirdPlan.spot(Vector3(angle, 0, 0), Vector3(1.74, 0, 0), Vector3(0.14, 1, 1), 0.4))
	p.coverts = func(c: AnimalSketch.SkinPoint, _out: float, back: float) -> void:
		BirdPlan.paint(c, grey if back < 0.35 else Color(0.040, 0.038, 0.040), white, 0.35, AnimalSketch.EDGED, 0.2)
	p.tail = func(c: AnimalSketch.SkinPoint, u: float, _t: float, _s: float) -> void:
		BirdPlan.paint(c, white if u > 0.7 else black, white, 0.15, AnimalSketch.QUILL, 0.25)
	return p
