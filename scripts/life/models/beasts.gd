class_name Beasts
extends RefCounted
## Four-legged animals of house, meadow, forest and mountain.


## Paints fur: main colour, darker strands.
static func _fur(c: AnimalSketch.SkinPoint, color: Color, dark: float = 0.5, amount: float = 0.45, kind: int = AnimalSketch.FUR) -> void:
	c.base = color
	c.second = color * dark
	c.amount = amount
	c.kind = kind
	c.gloss = 0.12
	c.sheen = 0.0
	c.thin = 0.0


# --- Cat ---------------------------------------------------------------------------

static func cat(look: int) -> BeastPlan:
	var p := BeastPlan.new()
	p.rings = [
		[19.0, 22.8, 1.8, 2.2, 0.0], [17.0, 22.2, 5.2, 4.6, 0.0], [12.5, 21.6, 6.7, 5.7, 0.0], [6.0, 21.0, 6.8, 6.0, 0.0], [-1.0, 20.9, 6.6, 5.8, 0.0], [-8.0, 21.6, 6.6, 5.4, 0.0],
		[-12.6, 23.1, 6.0, 4.8, 0.08], [-15.8, 25.4, 4.7, 4.1, 0.45], [-17.8, 27.6, 4.1, 3.9, 0.95], [-19.6, 29.2, 4.25, 4.35, 1.5], [-22.0, 29.9, 4.15, 4.55, 2.0], [-24.2, 29.4, 3.45, 3.85, 2.0],
		[-25.8, 28.3, 2.45, 2.75, 2.0], [-27.0, 27.6, 1.75, 1.90, 2.0], [-27.7, 27.4, 1.10, 1.15, 2.0]]
	p.neck_ring = 7.0
	p.skull_ring = 8.6
	p.neck_bends = 0.6
	p.front = [Vector3(3.6, 21.5, -11.5), Vector3(3.9, 14.6, -8.6), Vector3(3.3, 5.8, -11.4), Vector3(3.2, 1.5, -11.0)]
	p.hind = [Vector3(3.4, 21.5, 14.0), Vector3(4.6, 13.6, 9.8), Vector3(3.7, 6.8, 16.8), Vector3(3.6, 1.5, 14.8)]
	p.front_thick = [4.0, 3.5, 2.5, 1.90, 1.55, 1.35, 1.35]
	p.hind_thick = [5.6, 5.4, 4.0, 2.5, 1.55, 1.25, 1.30]
	p.leg_flat = Vector2(0.50, 0.95)
	p.paw = 1.75
	p.paw_long = 1.15
	p.stride = 36.0
	p.stride_run = 85.0
	p.eye_ring = 11.35
	p.eye_angle = 0.86
	p.eye_size = 0.98
	p.eye_out = Vector3(0.50, 0.10, -1.0)
	p.iris = [Color(0.40, 0.46, 0.06), Color(0.62, 0.36, 0.03), Color(0.52, 0.50, 0.05)][look]
	p.pupil = 0.55
	p.slit = 0.9
	p.ear_ring = 9.9
	p.ear_angle = 0.66
	p.ear_way = Vector3(0.36, 1.0, 0.02)
	p.ear_long = 5.4
	p.ear_wide = 4.4
	p.ear_inside = Color(0.52, 0.31, 0.25)
	p.nose_color = Color(0.46, 0.17, 0.14) if look > 0 else Color(0.34, 0.12, 0.09)
	p.nose_size = Vector3(0.52, 0.38, 0.32)
	p.fur_long = 1.5
	p.tail_points = [[17.6, 23.0, 1.7], [23.0, 21.4, 1.55], [29.0, 20.6, 1.45], [35.0, 22.6, 1.35], [39.5, 26.6, 1.2], [42.0, 30.4, 0.7]]
	var light: Color = [Color(0.235, 0.180, 0.120), Color(0.56, 0.255, 0.075), Color(0.022, 0.019, 0.018)][look]
	var dark: Color = [Color(0.030, 0.024, 0.019), Color(0.34, 0.110, 0.022), Color(0.012, 0.011, 0.011)][look]
	var white := Color(0.76, 0.72, 0.65)
	var pale: Color = [Color(0.42, 0.35, 0.26), Color(0.72, 0.52, 0.32), white][look]
	p.lid = Color(0.018, 0.014, 0.012)
	p.tail_colors = [light, dark, light, dark, light, dark, dark]
	p.look = {&"pattern_size": 0.024, &"tail_sway": 0.55, &"tail_speed": 0.16, &"tail_raised": 0.9, &"tail_curl": 0.22, &"hind_crouch": 2.1, &"lying_feet": Vector2(0.075, 0.035), &"stance_walk": 0.68,
		&"paw_up": Vector2(0.262, -0.268), &"front_bend": 0.75, &"hind_bend": 0.5, &"step_high": 0.17, &"breath": 0.02, &"breaths": 0.42}
	p.bulge = func(at: Vector3, ring: float) -> float:
		# Whisker pads, cheeks, and a chin.
		var pads: float = 0.50 * BirdPlan.spot(at, Vector3(1.25, 27.2, -26.8), Vector3(1.1, 0.95, 1.2), 0.6)
		var cheeks: float = 0.35 * BirdPlan.spot(at, Vector3(3.6, 28.2, -22.0), Vector3(2.0, 1.8, 2.2), 0.6)
		var stop: float = -0.25 * BirdPlan.spot(at, Vector3(0.0, 31.6, -25.2), Vector3(1.6, 1.0, 1.4), 0.6)
		return pads + cheeks + stop + 0.35 * smoothstep(3.0, 1.0, absf(ring - 5.5)) * smoothstep(22.0, 25.0, at.y)
	p.coat = func(c: AnimalSketch.SkinPoint, at: Vector3, ring: float, angle: float) -> void:
		var low: float = smoothstep(2.0, 2.7, angle)
		_fur(c, light.lerp(pale, low), 1.0, 0.9 * (1.0 - low), AnimalSketch.STRIPED_FUR)
		c.second = dark
		if look == 2:
			c.kind = AnimalSketch.FUR
			c.amount = 0.4
		# A dark line along the back.
		c.blend(dark, smoothstep(0.24, 0.08, angle) * smoothstep(8.0, 6.0, ring))
		if ring > 8.4:
			c.amount *= 0.40
			# Stripes over the brow, dark corner of the eye, pale muzzle.
			c.blend(dark, 0.8 * smoothstep(0.25, 0.7, sin(angle * 11.0 + 1.0)) * smoothstep(0.95, 0.75, angle) * smoothstep(9.2, 10.2, ring) * smoothstep(12.2, 11.4, ring))
			c.blend(dark, 0.75 * BirdPlan.spot(at, Vector3(3.6, 29.3, -23.2), Vector3(1.1, 0.24, 1.9), 0.5))
			c.blend(dark, 0.65 * BirdPlan.spot(at, Vector3(3.8, 28.1, -22.6), Vector3(1.1, 0.22, 2.2), 0.5))
			var muzzle: float = maxf(BirdPlan.spot(at, Vector3(0.9, 26.9, -26.8), Vector3(1.9, 1.3, 2.0), 0.4), smoothstep(2.25, 2.6, angle))
			c.blend(white, muzzle)
			c.blend(pale, 0.8 * BirdPlan.spot(at, Vector3(1.7, 30.9, -25.0), Vector3(1.3, 0.55, 1.2), 0.5))
			# The line of the mouth.
			c.blend(dark * 0.6, 0.9 * BirdPlan.spot(at, Vector3(0.0, 26.55, -27.6), Vector3(1.5, 0.16, 1.5), 0.5))
			c.amount *= 1.0 - muzzle
		if look > 0 and ring > 4.6:
			c.blend(white, smoothstep(1.9, 2.4, angle) * smoothstep(4.6, 5.6, ring))
	p.leg_coat = func(c: AnimalSketch.SkinPoint, front: bool, share: float, _at: Vector3) -> void:
		_fur(c, light, 1.0, 0.75 * smoothstep(3.0, 1.6, share), AnimalSketch.STRIPED_FUR)
		c.second = dark
		if look == 2:
			c.kind = AnimalSketch.FUR
			c.amount = 0.4
		if look > 0:
			c.blend(white, smoothstep(2.4, 2.8, share + (0.0 if front else -0.15)))
	p.extras = _whiskers.bind(Vector3(1.55, 27.3, -27.0), 6.0, 5)
	return p


static func _whiskers(sketch: AnimalSketch, _skin: BodySkin, simple: bool, at: Vector3, long: float, many: int) -> void:
	if simple:
		return
	for side: float in [-1.0, 1.0]:
		for i: int in many:
			var root: Vector3 = (at + Vector3(0.0, 0.22 * (i % 3) - 0.2, 0.32 * (i / 3))) * Vector3(side, 1, 1) * 0.01
			var way := Vector3(side * 1.0, 0.28 - 0.16 * i, 0.10 + 0.10 * (i % 2)).normalized() * long * 0.01
			sketch.tube(PackedVector3Array([root, root + way * 0.55, root + way + Vector3(0, -0.10 * long * 0.01, 0.12 * long * 0.01)]), PackedFloat32Array([0.00022, 0.00018, 0.00006]), AnimalSketch.SPINE,
					PackedFloat32Array([2.0, 2.0, 2.0]), func(c: AnimalSketch.SkinPoint, _along: float, _angle: float) -> void:
						BirdPlan.paint(c, Color(0.85, 0.83, 0.78), Color.WHITE, 0.0, AnimalSketch.PLAIN, 0.3), 3, 2)


# --- Dog and fox ---------------------------------------------------------------------

## Farm dog of middle size, 50 cm: drooping ears, dark coat with tan and white.
static func dog() -> BeastPlan:
	var p := BeastPlan.new()
	p.rings = [
		[33.0, 45.0, 2.6, 3.2, 0.0], [30.0, 44.0, 7.0, 7.0, 0.0], [23.0, 42.5, 9.6, 8.8, 0.0], [11.0, 41.5, 10.2, 9.2, 0.0], [-3.0, 40.0, 12.6, 10.6, 0.0], [-15.0, 40.5, 13.4, 10.6, 0.0],
		[-23.0, 43.5, 11.2, 8.8, 0.08], [-28.5, 48.5, 8.2, 7.0, 0.45], [-32.5, 54.0, 6.8, 6.4, 0.95], [-36.0, 57.6, 6.8, 6.8, 1.5], [-40.0, 58.6, 6.2, 6.5, 2.0], [-43.8, 57.2, 4.9, 4.9, 2.0],
		[-47.8, 54.9, 3.7, 3.4, 2.0], [-52.2, 53.6, 3.1, 2.8, 2.0], [-55.2, 53.2, 2.3, 2.1, 2.0], [-56.4, 53.2, 1.4, 1.4, 2.0]]
	p.neck_ring = 7.0
	p.skull_ring = 8.8
	p.front = [Vector3(6.4, 41.0, -20.0), Vector3(6.8, 28.0, -13.5), Vector3(5.8, 12.0, -17.5), Vector3(5.6, 3.0, -17.5)]
	p.hind = [Vector3(6.0, 42.0, 25.0), Vector3(7.4, 28.0, 18.5), Vector3(6.2, 14.0, 31.5), Vector3(6.0, 3.0, 29.0)]
	p.front_thick = [7.6, 6.4, 4.3, 3.1, 2.7, 2.2, 2.3]
	p.hind_thick = [9.4, 8.6, 6.0, 3.8, 2.6, 2.1, 2.2]
	p.paw = 2.9
	p.paw_long = 1.05
	p.claws = 1.0
	p.stride = 76.0
	p.stride_run = 190.0
	p.eye_ring = 11.3
	p.eye_angle = 0.92
	p.eye_size = 1.05
	p.eye_out = Vector3(0.62, 0.14, -1.0)
	p.iris = Color(0.20, 0.085, 0.020)
	p.pupil = 0.62
	p.ear_ring = 9.9
	p.ear_angle = 0.85
	p.ear_way = Vector3(0.62, -0.72, -0.32)
	p.ear_front = Vector3(-0.8, -0.5, 0.0)
	p.ear_long = 9.6
	p.ear_wide = 7.6
	p.ear_round = 0.75
	p.nose_size = Vector3(1.35, 1.05, 0.95)
	p.fur_long = 2.6
	p.tail_points = [[31.0, 45.6, 3.0], [39.0, 47.0, 3.4], [48.0, 51.0, 3.9], [55.5, 58.0, 3.6], [58.5, 65.0, 2.2], [58.6, 69.0, 0.7]]
	var black := Color(0.030, 0.025, 0.022)
	var tan := Color(0.38, 0.170, 0.055)
	var white := Color(0.74, 0.70, 0.62)
	p.tail_colors = [black, black, black, black, white, white]
	p.look = {&"tail_sway": 0.9, &"tail_speed": 0.9, &"tail_raised": 0.35, &"hind_crouch": 1.9, &"lying_feet": Vector2(0.16, 0.07), &"stance_walk": 0.63, &"front_bend": 0.9, &"hind_bend": 0.6,
		&"step_high": 0.20, &"breath": 0.02, &"breaths": 0.45}
	p.bulge = func(at: Vector3, _ring: float) -> float:
		return 0.55 * BirdPlan.spot(at, Vector3(2.0, 52.0, -53.0), Vector3(1.6, 1.8, 3.4), 0.6) + 0.5 * BirdPlan.spot(at, Vector3(2.8, 60.8, -43.0), Vector3(1.8, 1.0, 1.6), 0.6)
	p.coat = func(c: AnimalSketch.SkinPoint, at: Vector3, ring: float, angle: float) -> void:
		_fur(c, black, 2.2, 0.35)
		c.blend(tan, smoothstep(2.0, 2.5, angle) * smoothstep(5.4, 4.6, ring) * 0.5)
		# White breast, blaze and muzzle, tan spots over the eyes and on the cheeks.
		c.blend(white, smoothstep(2.05, 2.45, angle) * smoothstep(4.6, 5.6, ring))
		if ring > 9.0:
			c.blend(tan, BirdPlan.spot(at, Vector3(4.4, 54.6, -44.5), Vector3(2.6, 2.6, 6.0), 0.4))
			c.blend(tan, BirdPlan.spot(at, Vector3(2.7, 61.6, -43.6), Vector3(1.1, 0.8, 1.2), 0.4))
			c.blend(white, smoothstep(0.42, 0.22, angle - 0.25 * smoothstep(11.5, 13.0, ring)) * smoothstep(9.6, 10.4, ring))
			c.blend(white, smoothstep(12.2, 13.0, ring) * smoothstep(0.2, 1.6, angle))
			c.blend(black * 0.5, 0.9 * BirdPlan.spot(at, Vector3(1.6, 52.3, -53.0), Vector3(2.6, 0.26, 4.0), 0.5))
	p.leg_coat = func(c: AnimalSketch.SkinPoint, _front: bool, share: float, _at: Vector3) -> void:
		_fur(c, black.lerp(tan, smoothstep(1.0, 1.8, share)).lerp(white, smoothstep(2.4, 2.9, share)), 0.5, 0.35)
	return p


static func fox() -> BeastPlan:
	var p: BeastPlan = dog()
	for ring: Array in p.rings:
		# Slimmer, with a pointed muzzle.
		var head: float = clampf(ring[4] - 1.0, 0.0, 1.0)
		ring[2] *= lerpf(0.92, 0.88, head)
		ring[3] *= lerpf(0.86, 0.98, head)
	for i: int in range(12, 16):
		p.rings[i][2] *= 0.78
		p.rings[i][3] *= 0.72
	for legs: Array in [p.front_thick, p.hind_thick]:
		for i: int in legs.size():
			legs[i] *= 0.80
	p.paw = 2.2
	p.ear_way = Vector3(0.32, 1.0, -0.02)
	p.ear_front = Vector3(0.45, 0.0, -1.0)
	p.ear_angle = 0.62
	p.ear_long = 10.0
	p.ear_wide = 6.8
	p.ear_round = 0.0
	p.ear_color = Color(0.030, 0.022, 0.020)
	p.ear_inside = Color(0.62, 0.52, 0.42)
	p.iris = Color(0.62, 0.36, 0.06)
	p.slit = 0.6
	p.pupil = 0.5
	p.nose_size = Vector3(0.95, 0.75, 0.7)
	p.tail_points = [[31.0, 45.4, 2.6], [40.0, 42.0, 5.0], [51.0, 36.0, 6.8], [62.0, 30.5, 6.8], [71.0, 28.0, 4.6], [77.0, 27.6, 0.8]]
	var red := Color(0.46, 0.165, 0.040)
	var white := Color(0.74, 0.68, 0.58)
	var black := Color(0.026, 0.020, 0.018)
	p.tail_colors = [red, red * 0.8, red * 0.7, red * 0.7, white, white]
	p.look[&"tail_sway"] = 0.25
	p.look[&"tail_speed"] = 0.2
	p.look[&"tail_raised"] = 0.1
	p.bulge = Callable()
	p.coat = func(c: AnimalSketch.SkinPoint, at: Vector3, ring: float, angle: float) -> void:
		_fur(c, red.lerp(Color(0.36, 0.20, 0.10), 0.5 * smoothstep(2.4, 1.0, ring)), 0.45, 0.5)
		c.blend(white, smoothstep(1.95, 2.4, angle) * smoothstep(3.6, 5.2, ring))
		if ring > 9.4:
			c.blend(white, smoothstep(1.35, 1.7, angle))
			c.blend(black, 0.7 * BirdPlan.spot(at, Vector3(2.8, 55.6, -48.5), Vector3(1.4, 0.7, 4.0), 0.5))
	p.leg_coat = func(c: AnimalSketch.SkinPoint, _front: bool, share: float, _at: Vector3) -> void:
		_fur(c, red.lerp(black, smoothstep(1.5, 2.2, share)), 0.5, 0.4)
	p.extras = _whiskers.bind(Vector3(1.6, 53.0, -54.0), 7.0, 4)
	p.scale_by(0.76)
	p.look[&"lying_feet"] = Vector2(0.12, 0.05)
	return p


# --- Horns ------------------------------------------------------------------------------
## Cattle, goats and deer: cattle.gd, climbers.gd.

static func _horn(sketch: AnimalSketch, points: Array, thick: Array, color: Color, tip: Color, simple: bool, rings: float) -> void:
	var at := PackedVector3Array()
	var wide := PackedFloat32Array()
	var shares := PackedFloat32Array()
	for i: int in points.size():
		at.append(points[i] * 0.01)
		wide.append(thick[i] * 0.01)
		shares.append(2.0)
	sketch.tube(at, wide, AnimalSketch.SPINE, shares, func(c: AnimalSketch.SkinPoint, along: float, _angle: float) -> void:
		BirdPlan.paint(c, color.lerp(tip, smoothstep(0.50, 0.95, along)), color * 0.45, rings * (1.0 - along), AnimalSketch.HORN, 0.4)
		c.size = 0.011, 5 if simple else 11, 1 if simple else 4)


# --- Small game ------------------------------------------------------------------------

static func hare() -> BeastPlan:
	var p := BeastPlan.new()
	p.rings = [
		[23.0, 17.5, 1.8, 2.2, 0.0], [21.0, 17.6, 6.6, 5.6, 0.0], [14.5, 18.4, 9.2, 7.4, 0.0], [5.0, 18.6, 8.8, 7.0, 0.0], [-5.5, 18.0, 7.4, 6.0, 0.0], [-13.0, 19.4, 6.0, 4.9, 0.1],
		[-17.5, 22.6, 4.6, 3.9, 0.5], [-20.2, 26.0, 3.9, 3.6, 1.0], [-22.8, 28.4, 3.9, 3.6, 1.6], [-26.0, 28.5, 3.6, 3.2, 2.0], [-29.0, 27.2, 2.9, 2.6, 2.0], [-31.2, 26.2, 2.15, 2.05, 2.0], [-32.4, 25.9, 1.2, 1.3, 2.0]]
	for ring: Array in p.rings:
		# The head sits close to the body.
		var head: float = clampf(ring[4], 0.0, 1.0)
		ring[0] += 3.4 * head
		ring[1] -= 1.6 * head
	p.neck_ring = 6.0
	p.skull_ring = 7.8
	p.front = [Vector3(3.3, 18.0, -12.0), Vector3(3.8, 12.8, -8.8), Vector3(2.9, 5.6, -11.8), Vector3(2.8, 1.2, -11.6)]
	p.hind = [Vector3(4.0, 18.0, 13.0), Vector3(6.0, 12.6, 4.6), Vector3(5.0, 5.2, 17.6), Vector3(4.8, 1.2, 10.4)]
	p.front_thick = [3.7, 2.9, 1.8, 1.35, 1.15, 1.0, 1.15]
	p.hind_thick = [7.0, 7.2, 5.0, 2.7, 1.6, 1.25, 1.35]
	p.paw = 1.35
	p.paw_long = 2.4
	p.stride = 42.0
	p.stride_run = 150.0
	p.eye_ring = 9.35
	p.eye_angle = 1.02
	p.eye_size = 0.92
	p.eye_out = Vector3(1.0, 0.12, -0.26)
	p.iris = Color(0.46, 0.255, 0.050)
	p.pupil = 0.55
	p.lid = Color(0.030, 0.020, 0.014)
	p.ear_ring = 8.0
	p.ear_angle = 0.40
	p.ear_way = Vector3(0.20, 1.0, 0.22)
	p.ear_front = Vector3(0.8, 0.0, -0.8)
	p.ear_long = 11.5
	p.ear_wide = 3.6
	p.ear_round = 0.55
	p.ear_tip = Color(0.020, 0.016, 0.014, 1.0)
	p.ear_inside = Color(0.46, 0.33, 0.24)
	p.nose_color = Color(0.16, 0.085, 0.065)
	p.nose_size = Vector3(0.5, 0.36, 0.3)
	p.fur_long = 2.0
	p.tail_points = [[21.5, 19.0, 1.6], [24.5, 20.6, 2.3], [27.0, 23.2, 1.6], [28.0, 25.0, 0.4]]
	var brown := Color(0.36, 0.215, 0.098)
	var dark := Color(0.075, 0.048, 0.028)
	var white := Color(0.74, 0.70, 0.62)
	p.tail_colors = [dark, white, white, white]
	p.look = {&"hind_crouch": 2.3, &"lying_feet": Vector2(0.03, 0.03), &"stance_run": 0.20, &"front_lifts": true, &"step_high": 0.3, &"front_bend": 0.8, &"breath": 0.022, &"breaths": 0.9}
	p.coat = func(c: AnimalSketch.SkinPoint, at: Vector3, ring: float, angle: float) -> void:
		_fur(c, brown, 1.0, 0.6, AnimalSketch.TICKED_FUR)
		c.second = dark
		var low: float = smoothstep(2.05, 2.5, angle)
		c.blend(white, low)
		c.amount *= 1.0 - low
		c.blend(Color(0.46, 0.27, 0.13), 0.8 * smoothstep(4.6, 6.4, ring) * smoothstep(1.0, 1.7, angle) * (1.0 - low))
		if ring > 8.0:
			c.blend(Color(0.62, 0.50, 0.35), 0.8 * (BirdPlan.spot(at, Vector3(2.8, 29.0, -23.8), Vector3(1.4, 0.6, 1.6), 0.5) + BirdPlan.spot(at, Vector3(2.4, 24.4, -26.1), Vector3(1.4, 1.0, 2.4), 0.5)))
	p.leg_coat = func(c: AnimalSketch.SkinPoint, _front: bool, share: float, _at: Vector3) -> void:
		_fur(c, brown.lerp(Color(0.50, 0.32, 0.17), smoothstep(1.0, 2.4, share)), 1.0, 0.5 * smoothstep(2.6, 1.0, share), AnimalSketch.TICKED_FUR)
		c.second = dark
	p.extras = _whiskers.bind(Vector3(1.5, 24.0, -27.6), 6.0, 5)
	return p


static func marmot() -> BeastPlan:
	var p := BeastPlan.new()
	p.rings = [
		[23.0, 13.0, 2.4, 3.0, 0.0], [20.5, 12.8, 7.6, 8.2, 0.0, -0.2], [13.0, 13.6, 10.0, 11.0, 0.0, -0.2], [3.0, 13.8, 10.2, 11.2, 0.0, -0.2], [-7.0, 13.8, 9.0, 9.4, 0.0], [-14.0, 15.2, 7.6, 7.6, 0.12],
		[-18.5, 17.0, 6.2, 6.2, 0.6], [-22.0, 18.2, 5.4, 5.5, 1.2], [-25.5, 18.4, 5.0, 5.2, 1.9], [-29.0, 17.4, 4.0, 4.1, 2.0], [-31.8, 16.4, 3.0, 3.0, 2.0], [-33.6, 16.0, 1.7, 1.8, 2.0]]
	p.neck_ring = 5.6
	p.skull_ring = 7.0
	p.front = [Vector3(5.4, 13.0, -11.0), Vector3(6.6, 8.6, -8.0), Vector3(5.6, 3.6, -11.0), Vector3(5.4, 1.1, -10.8)]
	p.hind = [Vector3(5.8, 13.0, 14.0), Vector3(8.6, 9.0, 8.0), Vector3(7.0, 3.6, 16.0), Vector3(6.6, 1.1, 11.6)]
	p.front_thick = [4.6, 3.8, 2.7, 2.1, 1.8, 1.5, 1.6]
	p.hind_thick = [6.8, 6.6, 4.6, 2.8, 1.9, 1.6, 1.7]
	p.leg_flat = Vector2(0.7, 0.95)
	p.paw = 1.7
	p.paw_long = 1.6
	p.claws = 1.0
	p.stride = 24.0
	p.stride_run = 60.0
	p.eye_ring = 8.5
	p.eye_angle = 0.95
	p.eye_size = 0.75
	p.eye_out = Vector3(1.0, 0.2, -0.4)
	p.ear_ring = 7.3
	p.ear_angle = 1.0
	p.ear_way = Vector3(0.7, 0.8, 0.2)
	p.ear_long = 2.3
	p.ear_wide = 2.8
	p.ear_round = 1.0
	p.nose_size = Vector3(0.95, 0.65, 0.5)
	p.fur_long = 2.8
	p.tail_points = [[21.5, 13.0, 3.0], [27.0, 11.0, 3.4], [33.0, 8.6, 3.2], [38.0, 7.4, 2.2], [41.0, 7.2, 0.5]]
	var brown := Color(0.31, 0.190, 0.090)
	var rust := Color(0.44, 0.235, 0.085)
	var dark := Color(0.055, 0.040, 0.032)
	p.tail_colors = [brown, brown, dark, dark]
	p.look = {&"hind_crouch": 2.0, &"front_lifts": true, &"stance_run": 0.34, &"step_high": 0.35, &"breath": 0.025, &"breaths": 0.6, &"tail_bob": 0.12, &"tail_speed": 0.5}
	p.coat = func(c: AnimalSketch.SkinPoint, at: Vector3, ring: float, angle: float) -> void:
		_fur(c, brown.lerp(rust, smoothstep(1.4, 2.3, angle)), 1.0, 0.7, AnimalSketch.TICKED_FUR)
		c.second = dark
		if ring > 5.6:
			c.blend(dark, 0.85 * smoothstep(6.4, 7.6, ring) * smoothstep(1.05, 0.6, angle))
			c.blend(Color(0.50, 0.42, 0.32), smoothstep(8.8, 9.8, ring) * smoothstep(0.2, 0.9, angle))
			c.blend(Color(0.66, 0.42, 0.16), 0.6 * BirdPlan.spot(at, Vector3(0.6, 12.8, -32.4), Vector3(0.8, 0.5, 1.0)))
			c.amount *= 0.6
	p.leg_coat = func(c: AnimalSketch.SkinPoint, _front: bool, share: float, _at: Vector3) -> void:
		_fur(c, brown.lerp(rust, 0.4).lerp(dark, smoothstep(2.4, 3.2, share)), 0.5, 0.45)
	p.extras = _whiskers.bind(Vector3(1.9, 15.6, -31.6), 5.0, 4)
	return p


## Red squirrel: tail as long as the body, tufted ears.
static func squirrel() -> BeastPlan:
	var p: BeastPlan = marmot()
	for ring: Array in p.rings:
		var head: float = clampf(ring[4], 0.0, 1.0)
		ring[2] *= lerpf(0.70, 1.0, head)
		ring[3] *= lerpf(0.60, 0.86, head)
		ring[1] += 2.0
	for legs: Array in [p.front_thick, p.hind_thick]:
		for i: int in legs.size():
			legs[i] *= 0.72
	for i: int in 2:
		p.front[i].y += 2.0
		p.hind[i].y += 2.0
		p.front[i].x *= 0.7
		p.hind[i].x *= 0.8
	p.paw = 1.5
	p.paw_long = 2.2
	p.eye_size = 1.20
	p.eye_ring = 8.3
	p.ear_way = Vector3(0.35, 1.0, 0.0)
	p.ear_angle = 0.62
	p.ear_long = 6.4
	p.ear_wide = 3.4
	p.ear_round = 0.0
	p.fur_long = 2.6
	p.tail_points = [[21.5, 15.0, 2.0], [28.0, 15.0, 4.6], [35.0, 21.0, 6.8], [37.0, 32.0, 7.4], [35.0, 43.0, 7.0], [37.0, 51.0, 5.0], [42.0, 55.0, 1.0]]
	var red := Color(0.215, 0.080, 0.032)
	var white := Color(0.78, 0.74, 0.66)
	p.tail_colors = [red, red * 0.8, red * 0.75, red, red]
	p.look = {&"hind_crouch": 2.0, &"front_lifts": true, &"stance_run": 0.24, &"tail_sway": 0.3, &"tail_speed": 0.8, &"tail_curl": 0.12, &"breath": 0.03, &"breaths": 1.6, &"stride_walk": 0.12}
	p.coat = func(c: AnimalSketch.SkinPoint, _at: Vector3, ring: float, angle: float) -> void:
		_fur(c, red, 0.45, 0.45)
		c.blend(white, smoothstep(1.95, 2.35, angle) * smoothstep(1.4, 2.4, ring))
	p.leg_coat = func(c: AnimalSketch.SkinPoint, _front: bool, share: float, _at: Vector3) -> void:
		_fur(c, red.lerp(red * 0.7, smoothstep(2.0, 3.0, share)), 0.5, 0.4)
	p.extras = Callable()
	p.scale_by(0.46)
	return p


static func hedgehog() -> BeastPlan:
	var p := BeastPlan.new()
	p.rings = [
		[11.5, 5.4, 1.2, 1.6, 0.0], [10.0, 6.0, 4.0, 4.6, 0.0], [6.0, 6.9, 5.6, 6.6, 0.0], [0.0, 7.2, 6.1, 7.2, 0.0], [-5.5, 6.7, 5.2, 6.0, 0.05], [-8.6, 5.8, 3.9, 4.4, 0.6],
		[-10.6, 5.0, 2.7, 3.0, 1.2], [-12.6, 4.4, 1.7, 1.8, 2.0], [-14.4, 4.2, 1.0, 1.0, 2.0], [-15.6, 4.3, 0.6, 0.6, 2.0]]
	p.neck_ring = 4.4
	p.skull_ring = 5.6
	p.front = [Vector3(3.4, 4.6, -6.0), Vector3(3.8, 3.2, -4.8), Vector3(3.4, 1.5, -6.2), Vector3(3.3, 0.6, -6.2)]
	p.hind = [Vector3(3.6, 4.6, 6.6), Vector3(4.4, 3.2, 4.6), Vector3(3.8, 1.6, 7.2), Vector3(3.6, 0.6, 5.8)]
	p.front_thick = [1.3, 1.1, 0.9, 0.75, 0.65, 0.6, 0.6]
	p.hind_thick = [1.6, 1.4, 1.1, 0.85, 0.7, 0.6, 0.6]
	p.paw = 0.75
	p.paw_long = 1.6
	p.stride = 9.0
	p.stride_run = 14.0
	p.eye_ring = 6.4
	p.eye_angle = 0.95
	p.eye_size = 0.36
	p.ear_ring = 5.4
	p.ear_angle = 1.05
	p.ear_way = Vector3(0.8, 0.7, 0.0)
	p.ear_long = 1.7
	p.ear_wide = 1.9
	p.ear_round = 1.0
	p.nose_size = Vector3(0.42, 0.36, 0.34)
	p.fur_long = 0.9
	var brown := Color(0.20, 0.135, 0.080)
	var pale := Color(0.52, 0.42, 0.29)
	p.look = {&"breath": 0.03, &"breaths": 0.8, &"stance_run": 0.5}
	p.coat = func(c: AnimalSketch.SkinPoint, _at: Vector3, ring: float, angle: float) -> void:
		var spines: float = smoothstep(2.0, 1.7, angle) * smoothstep(5.7, 5.2, ring)
		_fur(c, pale.lerp(brown * 0.5, spines), 0.5, 0.6)
	p.leg_coat = func(c: AnimalSketch.SkinPoint, _front: bool, _share: float, _at: Vector3) -> void: _fur(c, brown, 0.5, 0.4)
	p.extras = func(sketch: AnimalSketch, skin: BodySkin, simple: bool) -> void:
		# Spines, dark with a pale tip, all combed backwards.
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		for i: int in (110 if simple else 520):
			var at: float = rng.randf_range(0.35, 5.3)
			var angle: float = rng.randf_range(-1.85, 1.85)
			var root: Vector3 = skin.point(at, angle)
			var out: Vector3 = (root - skin.middle(at)).normalized()
			var way: Vector3 = (out * 0.75 + Vector3(rng.randf_range(-0.35, 0.35), rng.randf_range(-0.1, 0.3), rng.randf_range(0.35, 1.0))).normalized()
			var across: Vector3 = way.cross(out).normalized() * (0.0011 if simple else 0.00055)
			var long: float = rng.randf_range(0.016, 0.022)
			sketch.sheet(3, 2, false, func(c: AnimalSketch.SkinPoint, row: int, column: int) -> void:
				c.at = root - out * 0.001 + way * long * row * 0.5 + across * (column * 2.0 - 1.0) * (1.0 - row * 0.42)
				c.part = AnimalSketch.SPINE
				c.share = clampf(skin._value(at, 4), 0.0, 1.0)
				c.uv = Vector2(column, row) * 0.002
				c.thin = 0.3
				c.sheen = 0.0
				c.size = 0.002
				BirdPlan.paint(c, [Color(0.30, 0.22, 0.14), Color(0.050, 0.035, 0.025), Color(0.62, 0.52, 0.37)][row], brown, 0.0, AnimalSketch.PLAIN, 0.3), out)
	return p
