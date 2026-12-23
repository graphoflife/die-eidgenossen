class_name SongBirds
extends RefCounted
## Small perching birds, all from one shape: sparrow, blackbird, tit, robin,
## wagtail, starling, swallow.

const LEAD := Color(0.10, 0.09, 0.09)


## A house sparrow without its colours: 15 cm from bill to tail.
static func _small_bird() -> BirdPlan:
	var p := BirdPlan.new()
	p.rings = [
		[4.5, 3.55, 0.30, 0.45, 0.0], [3.5, 3.85, 1.12, 1.20, 0.0], [2.1, 4.25, 1.84, 1.84, 0.0], [0.6, 4.75, 2.30, 2.20, 0.0], [-0.9, 5.45, 2.34, 2.22, 0.0],
		[-2.05, 6.35, 2.02, 1.94, 0.15], [-2.7, 7.20, 1.76, 1.70, 0.6], [-3.1, 7.90, 1.52, 1.48, 1.0], [-3.7, 8.45, 1.31, 1.30, 1.6], [-4.4, 8.62, 1.10, 1.08, 2.0],
		[-5.0, 8.52, 0.78, 0.74, 2.0], [-5.35, 8.44, 0.47, 0.44, 2.0]]
	p.neck_ring = 5.5
	p.skull_ring = 7.4
	p.eye_ring = 9.25
	p.eye_angle = 1.22
	p.wing_high = 2.85
	p.bill_above = [[-0.35, 0.10, 0.36, 0.34], [0.10, 0.12, 0.34, 0.33], [0.65, 0.03, 0.20, 0.20], [1.08, -0.13, 0.04, 0.05]]
	p.bill_below = [[-0.35, -0.16, 0.33, 0.24], [0.10, -0.15, 0.30, 0.23], [0.60, -0.17, 0.16, 0.13], [0.95, -0.17, 0.03, 0.03]]
	return p


static func sparrow(cock: bool) -> BirdPlan:
	var p: BirdPlan = _small_bird()
	var chestnut := Color(0.235, 0.082, 0.030)
	var crown: Color = Color(0.165, 0.155, 0.140) if cock else Color(0.205, 0.145, 0.085)
	var cheek: Color = Color(0.46, 0.44, 0.39) if cock else Color(0.33, 0.26, 0.175)
	var belly: Color = Color(0.43, 0.40, 0.345) if cock else Color(0.40, 0.335, 0.25)
	var back: Color = Color(0.27, 0.125, 0.050) if cock else Color(0.27, 0.185, 0.105)
	var black := Color(0.018, 0.014, 0.012)
	p.bill_color = Color(0.035, 0.032, 0.034) if cock else Color(0.30, 0.215, 0.13)
	p.bill_tip = Color(0.02, 0.02, 0.022) if cock else Color(0.14, 0.10, 0.07)
	p.leg_color = Color(0.36, 0.205, 0.135)
	p.trousers = belly * 0.8
	p.coat = func(c: AnimalSketch.SkinPoint, at: Vector3, ring: float, angle: float) -> void:
		var top: float = smoothstep(1.75, 1.05, angle)
		# Back: dark streaks on brown; rump grey; belly pale.
		if ring > 2.6 and ring < 6.2 and top > 0.35:
			BirdPlan.paint(c, belly.lerp(back, top), black * 1.6, 0.85 * smoothstep(0.35, 0.8, top), AnimalSketch.STREAKED)
		else:
			BirdPlan.paint(c, belly.lerp(Color(0.25, 0.20, 0.14) if ring < 4.0 else back, top), belly * 1.25, 0.35, AnimalSketch.EDGED)
		var nose := Vector3(0, 8.58, -5.1)
		if ring > 5.8:
			var high: float = smoothstep(1.35, 0.95, angle)
			c.blend(cheek, smoothstep(5.8, 6.8, ring) * (1.0 - high))
			c.blend(crown, high * smoothstep(6.4, 7.6, ring))
			if cock:
				# Chestnut from the eye round the nape, black mask and bib.
				c.blend(chestnut, smoothstep(0.75, 1.0, angle) * smoothstep(1.52, 1.25, angle) * smoothstep(9.0, 8.6, ring))
				c.blend(chestnut, smoothstep(6.0, 6.6, ring) * smoothstep(7.8, 7.0, ring) * smoothstep(1.3, 0.8, angle))
				c.blend(black, BirdPlan.spot(at, nose + Vector3(0, -0.05, 0.05), Vector3(0.95, 0.36, 0.75), 0.3))
			else:
				c.blend(Color(0.50, 0.40, 0.27), BirdPlan.spot(at, Vector3(1.0, 9.12, -3.8), Vector3(0.5, 0.20, 0.9), 0.4))
		if cock and angle > 1.5:
			var bib: float = smoothstep(1.95, 2.35, angle + 0.25 * smoothstep(7.5, 5.5, ring)) * smoothstep(4.9, 5.6, ring)
			c.blend(black, bib)
			c.second = c.second.lerp(cheek, bib)
			c.amount = lerpf(c.amount, 0.55 * smoothstep(7.0, 5.5, ring), bib)
	p.coverts = func(c: AnimalSketch.SkinPoint, _out: float, back_share: float) -> void:
		BirdPlan.paint(c, chestnut * 1.15 if cock else Color(0.20, 0.125, 0.065), Color(0.40, 0.27, 0.15), 0.4, AnimalSketch.EDGED)
		if back_share > 0.42:
			BirdPlan.paint(c, Color(0.050, 0.034, 0.024), Color(0.46, 0.27, 0.125), 0.95, AnimalSketch.EDGED)
		# The white bar on the shoulder.
		c.blend(Color(0.66, 0.61, 0.52), smoothstep(0.30, 0.38, back_share) * smoothstep(0.52, 0.44, back_share) * (1.0 if cock else 0.7))
	p.quills = func(c: AnimalSketch.SkinPoint, primary: bool, _u: float, _t: float, _s: float) -> void:
		BirdPlan.paint(c, Color(0.062, 0.043, 0.031), Color(0.36, 0.215, 0.105), 0.55 if primary else 0.95, AnimalSketch.QUILL)
	p.tail = func(c: AnimalSketch.SkinPoint, _u: float, _t: float, _s: float) -> void:
		BirdPlan.paint(c, Color(0.075, 0.055, 0.042), Color(0.25, 0.175, 0.105), 0.6, AnimalSketch.QUILL)
	return p


static func plain_wing(p: BirdPlan, small: Color, big: Color, rim: Color, rims: float, gloss: float = 0.25) -> void:
	p.coverts = func(c: AnimalSketch.SkinPoint, _out: float, back: float) -> void:
		BirdPlan.paint(c, small.lerp(big, smoothstep(0.35, 0.6, back)), rim, rims * 0.7, AnimalSketch.EDGED, gloss)
	p.quills = func(c: AnimalSketch.SkinPoint, _primary: bool, _u: float, _t: float, _s: float) -> void:
		BirdPlan.paint(c, big, rim, rims, AnimalSketch.QUILL, gloss)
	p.tail = func(c: AnimalSketch.SkinPoint, _u: float, _t: float, _s: float) -> void:
		BirdPlan.paint(c, big, rim, rims * 0.5, AnimalSketch.QUILL, gloss)


## 25 cm, long tail, orange bill and eye ring; the hen is dark brown.
static func blackbird(cock: bool) -> BirdPlan:
	var p: BirdPlan = _small_bird()
	p.fill_out(0.93, 0.90)
	p.bill(1.35, 0.72)
	p.tail_length = 7.2
	p.tail_wide = 1.05
	p.raise(0.5)
	p.scale_by(1.52)
	var black: Color = Color(0.013, 0.012, 0.013) if cock else Color(0.095, 0.062, 0.040)
	var breast: Color = black if cock else Color(0.155, 0.100, 0.060)
	p.bill_color = Color(0.80, 0.34, 0.025) if cock else Color(0.22, 0.14, 0.07)
	p.bill_tip = Color(0.84, 0.44, 0.05) if cock else Color(0.12, 0.08, 0.05)
	p.leg_color = Color(0.13, 0.085, 0.06)
	p.trousers = black
	p.coat = func(c: AnimalSketch.SkinPoint, _at: Vector3, ring: float, angle: float) -> void:
		var low: float = smoothstep(1.3, 2.0, angle)
		BirdPlan.paint(c, black.lerp(breast, low), Color(0.035, 0.034, 0.036) if cock else Color(0.055, 0.034, 0.022) if low > 0.4 else Color(0.14, 0.09, 0.055),
				0.5 if cock else 0.7, AnimalSketch.STREAKED if low > 0.5 and not cock else AnimalSketch.EDGED, 0.34 if cock else 0.16)
		if not cock and angle > 2.2 and ring > 6.0:
			c.blend(Color(0.27, 0.19, 0.12), 0.6)
	plain_wing(p, black, black * 1.15, Color(0.045, 0.043, 0.044) if cock else Color(0.17, 0.105, 0.06), 0.5, 0.36 if cock else 0.2)
	if cock:
		p.extras = func(sketch: AnimalSketch, skin: BodySkin, simple: bool) -> void:
			if not simple:
				_eye_ring(sketch, skin, p, Color(0.82, 0.38, 0.03))
	return p


## Bare coloured skin around the eye.
static func _eye_ring(sketch: AnimalSketch, skin: BodySkin, p: BirdPlan, color: Color, wide: float = 0.22) -> void:
	for side: float in [-1.0, 1.0]:
		var out := Vector3(side, 0.12, -0.34).normalized()
		var middle: Vector3 = skin.point(p.eye_ring, p.eye_angle * side) + out * p.eye_size * 0.0032
		var across: Vector3 = out.cross(Vector3.UP).normalized()
		var up: Vector3 = across.cross(out)
		sketch.sheet(3, 14, true, func(c: AnimalSketch.SkinPoint, row: int, column: int) -> void:
			var a: float = TAU * column / 14.0
			var r: float = p.eye_size * 0.01 * (0.80 + wide * row)
			c.at = middle + (across * sin(a) + up * cos(a)) * r + out * p.eye_size * 0.01 * [0.10, 0.16, -0.12][row]
			c.part = AnimalSketch.SPINE
			c.share = 2.0
			c.uv = Vector2(a, row) * 0.002
			BirdPlan.paint(c, color, color * 0.8, 0.3, AnimalSketch.PLAIN, 0.4), out)


## 14 cm, round, orange-red breast with a grey border. fluffy: in winter.
static func robin() -> BirdPlan:
	var p: BirdPlan = _small_bird()
	p.fill_out(1.08, 1.02)
	p.bill(1.0, 0.52)
	p.tip_over(0.12)
	p.eye_size = 0.33
	p.tail_length = 5.0
	p.tail_wide = 0.85
	p.raise(0.7)
	p.scale_by(0.9)
	var back := Color(0.165, 0.130, 0.075)
	var orange := Color(0.62, 0.175, 0.025)
	var grey := Color(0.27, 0.30, 0.32)
	var white := Color(0.60, 0.57, 0.50)
	p.leg_color = Color(0.17, 0.09, 0.06)
	p.trousers = Color(0.36, 0.30, 0.21)
	p.coat = func(c: AnimalSketch.SkinPoint, at: Vector3, ring: float, angle: float) -> void:
		var low: float = smoothstep(1.25, 1.75, angle)
		BirdPlan.paint(c, back.lerp(white.lerp(Color(0.36, 0.28, 0.18), smoothstep(2.4, 1.5, angle)), low), Color(0.10, 0.08, 0.05) if low < 0.5 else white, 0.25, AnimalSketch.EDGED, 0.1)
		var nose := Vector3(0, 8.6, -5.0) * 0.9 + Vector3(0, 0.63, 0)
		var red: float = smoothstep(4.0, 4.7, ring) * smoothstep(1.35, 1.65, angle + 0.25 * smoothstep(7.5, 9.0, ring) - 0.12 * smoothstep(5.5, 4.2, ring))
		red = maxf(red, BirdPlan.spot(at, nose, Vector3(1.0, 0.62, 1.05), 0.2))
		var rim: float = smoothstep(4.2, 5.0, ring) * smoothstep(1.02, 1.3, angle) * (1.0 - red)
		c.blend(grey, rim * 0.75)
		c.blend(orange, red)
		if red > 0.4:
			c.second = Color(0.74, 0.26, 0.05)
	plain_wing(p, back, Color(0.105, 0.078, 0.048), Color(0.22, 0.17, 0.09), 0.6)
	return p


## Great tit, 14 cm: black head with white cheeks, yellow breast with a black band.
static func great_tit() -> BirdPlan:
	var p: BirdPlan = _small_bird()
	p.fill_out(0.98, 1.0)
	p.bill(0.85, 0.7)
	p.tail_length = 5.9
	p.tail_wide = 0.9
	p.scale_by(0.93)
	var black := Color(0.012, 0.014, 0.022)
	var yellow := Color(0.66, 0.52, 0.045)
	var green := Color(0.19, 0.215, 0.065)
	var blue := Color(0.12, 0.17, 0.24)
	var white := Color(0.76, 0.76, 0.71)
	p.bill_color = Color(0.03, 0.03, 0.035)
	p.leg_color = Color(0.10, 0.115, 0.14)
	p.trousers = yellow * 0.8
	p.coat = func(c: AnimalSketch.SkinPoint, _at: Vector3, ring: float, angle: float) -> void:
		var low: float = smoothstep(1.2, 1.6, angle)
		BirdPlan.paint(c, (blue if ring < 3.0 else green).lerp(yellow, low), yellow * 1.2 if low > 0.5 else green * 0.7, 0.3, AnimalSketch.EDGED, 0.12)
		if ring < 1.6:
			c.blend(white, low)
		c.blend(Color(0.55, 0.56, 0.20), smoothstep(5.6, 6.2, ring) * smoothstep(7.0, 6.4, ring) * smoothstep(0.8, 0.2, angle))
		c.blend(black, smoothstep(6.4, 7.0, ring + 0.6 * smoothstep(1.0, 2.0, angle)))
		c.blend(white, smoothstep(6.6, 7.1, ring) * smoothstep(9.9, 9.3, ring) * smoothstep(1.22, 1.38, angle) * smoothstep(2.15, 1.98, angle))
		c.blend(black, smoothstep(2.85, 3.0, angle) * smoothstep(1.4, 2.2, ring))
	p.coverts = func(c: AnimalSketch.SkinPoint, _out: float, back: float) -> void:
		BirdPlan.paint(c, blue, Color(0.24, 0.31, 0.38), 0.5, AnimalSketch.EDGED, 0.2)
		c.blend(white, smoothstep(0.52, 0.6, back) * smoothstep(0.86, 0.76, back))
	p.quills = func(c: AnimalSketch.SkinPoint, _primary: bool, _u: float, _t: float, _s: float) -> void:
		BirdPlan.paint(c, Color(0.055, 0.065, 0.08), Color(0.30, 0.38, 0.45), 0.8, AnimalSketch.QUILL, 0.25)
	p.tail = func(c: AnimalSketch.SkinPoint, u: float, _t: float, _s: float) -> void:
		BirdPlan.paint(c, white if u > 0.9 else Color(0.07, 0.095, 0.13), Color(0.2, 0.27, 0.35), 0.5, AnimalSketch.QUILL, 0.25)
	return p


## White wagtail, 18 cm, half of it tail.
static func wagtail() -> BirdPlan:
	var p: BirdPlan = _small_bird()
	p.fill_out(0.82, 0.88)
	p.bill(1.05, 0.48)
	p.tip_over(-0.22)
	p.raise(0.8)
	p.tail_length = 9.2
	p.tail_wide = 0.85
	p.tail_lift = 0.10
	p.wing_high = 2.4
	p.scale_by(0.95)
	var black := Color(0.014, 0.014, 0.017)
	var white := Color(0.80, 0.80, 0.77)
	var grey := Color(0.255, 0.275, 0.295)
	p.leg_color = Color(0.02, 0.02, 0.022)
	p.bill_color = black
	p.trousers = white * 0.8
	p.coat = func(c: AnimalSketch.SkinPoint, _at: Vector3, ring: float, angle: float) -> void:
		BirdPlan.paint(c, grey.lerp(white, smoothstep(1.25, 1.6, angle)), white, 0.2, AnimalSketch.EDGED, 0.12)
		c.blend(black, smoothstep(6.3, 6.9, ring) * smoothstep(9.4, 8.8, ring) * smoothstep(0.98, 0.80, angle))
		c.blend(white, smoothstep(8.6, 9.2, ring) * smoothstep(2.2, 1.9, angle))
		c.blend(black, smoothstep(4.9, 5.5, ring) * smoothstep(1.75, 2.05, angle - 0.3 * smoothstep(7.6, 9.0, ring)))
	p.coverts = func(c: AnimalSketch.SkinPoint, _out: float, back: float) -> void:
		BirdPlan.paint(c, grey if back < 0.35 else Color(0.05, 0.05, 0.055), white, 0.9 if back > 0.35 else 0.15, AnimalSketch.EDGED, 0.2)
	p.quills = func(c: AnimalSketch.SkinPoint, primary: bool, _u: float, _t: float, _s: float) -> void:
		BirdPlan.paint(c, Color(0.045, 0.045, 0.05), white, 0.35 if primary else 0.85, AnimalSketch.QUILL, 0.25)
	p.tail = func(c: AnimalSketch.SkinPoint, u: float, _t: float, _s: float) -> void:
		BirdPlan.paint(c, white if u > 0.75 else black, white, 0.15, AnimalSketch.QUILL, 0.25)
	return p


## Starling, 21 cm, short tail, long bill. speckled: autumn dress.
static func starling(speckled: bool) -> BirdPlan:
	var p: BirdPlan = _small_bird()
	p.fill_out(0.95, 0.88)
	p.bill(1.75, 0.66)
	p.tail_length = 4.2
	p.tail_wide = 0.95
	p.tip_at = Vector2(5.4, 3.7)
	p.tip_angle = 0.35
	p.raise(0.3)
	p.scale_by(1.36)
	p.feathers = 28.0
	var black := Color(0.020, 0.018, 0.022)
	p.bill_color = Color(0.07, 0.06, 0.055) if speckled else Color(0.72, 0.50, 0.12)
	p.bill_tip = p.bill_color
	p.leg_color = Color(0.38, 0.17, 0.10)
	p.trousers = black
	p.look = {&"sheen_a": Color(0.02, 0.17, 0.10).linear_to_srgb(), &"sheen_b": Color(0.12, 0.03, 0.16).linear_to_srgb()}
	p.coat = func(c: AnimalSketch.SkinPoint, _at: Vector3, ring: float, angle: float) -> void:
		var tips: Color = Color(0.80, 0.77, 0.68) if angle > 1.4 or ring > 6.0 else Color(0.52, 0.36, 0.18)
		BirdPlan.paint(c, black, tips, 0.95 if speckled else 0.35 * smoothstep(5.0, 2.0, ring), AnimalSketch.DOTTED, 0.42)
		c.sheen = 0.42
	p.coverts = func(c: AnimalSketch.SkinPoint, _out: float, _back: float) -> void:
		BirdPlan.paint(c, Color(0.035, 0.03, 0.03), Color(0.40, 0.25, 0.12), 0.75 if speckled else 0.35, AnimalSketch.EDGED, 0.35)
		c.sheen = 0.25
	p.quills = func(c: AnimalSketch.SkinPoint, _primary: bool, _u: float, _t: float, _s: float) -> void:
		BirdPlan.paint(c, Color(0.045, 0.036, 0.032), Color(0.34, 0.21, 0.11), 0.8, AnimalSketch.QUILL, 0.3)
	p.tail = p.quills
	p.tail = func(c: AnimalSketch.SkinPoint, _u: float, _t: float, _s: float) -> void:
		BirdPlan.paint(c, Color(0.045, 0.036, 0.032), Color(0.34, 0.21, 0.11), 0.6, AnimalSketch.QUILL, 0.3)
	return p


## Barn swallow: 18 cm with the streamers, wings 33 cm across.
static func swallow() -> BirdPlan:
	var p: BirdPlan = _small_bird()
	p.fill_out(0.82, 0.84)
	p.bill(0.45, 0.62)
	p.tip_over(-0.2)
	p.raise(-1.3)
	p.arm = 4.2
	p.hand = 12.2
	p.chord = 5.0
	p.tip_angle = 0.62
	p.tip_round = 0.0
	p.wrist_forward = 1.3
	p.tip_at = Vector2(8.0, 2.3)
	p.wing_high = 2.3
	p.tail_length = 4.6
	p.tail_wide = 1.0
	p.tail_fork = 1.25
	p.tail_open = 0.13
	p.tail_closed = 0.05
	p.tail_fan = 0.75
	p.scale_by(0.98)
	var blue := Color(0.020, 0.034, 0.105)
	var cream := Color(0.70, 0.57, 0.42)
	var rust := Color(0.34, 0.065, 0.020)
	p.leg_color = Color(0.05, 0.04, 0.04)
	p.trousers = cream
	p.look = {&"below": Color(0.42, 0.37, 0.31, 0.55), &"sheen_a": Color(0.022, 0.055, 0.20).linear_to_srgb(), &"sheen_b": Color(0.03, 0.02, 0.11).linear_to_srgb()}
	p.coat = func(c: AnimalSketch.SkinPoint, _at: Vector3, ring: float, angle: float) -> void:
		var low: float = smoothstep(1.55, 1.8, angle)
		BirdPlan.paint(c, blue.lerp(cream, low), blue * 1.6 if low < 0.5 else cream * 1.15, 0.3, AnimalSketch.EDGED, 0.45 * (1.0 - low) + 0.08)
		c.sheen = 0.5 * (1.0 - low)
		var band: float = smoothstep(5.0, 5.5, ring) * smoothstep(6.9, 6.4, ring) * low
		c.blend(blue, band)
		var throat: float = maxf(smoothstep(6.7, 7.2, ring) * low, smoothstep(9.6, 10.2, ring) * smoothstep(1.9, 0.6, angle))
		c.blend(rust, throat)
		c.sheen *= 1.0 - throat
	p.coverts = func(c: AnimalSketch.SkinPoint, _out: float, _back: float) -> void:
		BirdPlan.paint(c, blue, blue * 1.8, 0.4, AnimalSketch.EDGED, 0.45)
		c.sheen = 0.5
	p.quills = func(c: AnimalSketch.SkinPoint, _primary: bool, _u: float, _t: float, _s: float) -> void:
		BirdPlan.paint(c, Color(0.022, 0.024, 0.040), Color(0.05, 0.055, 0.08), 0.4, AnimalSketch.QUILL, 0.35)
	p.tail = func(c: AnimalSketch.SkinPoint, u: float, t: float, s: float) -> void:
		BirdPlan.paint(c, Color(0.020, 0.024, 0.045), Color(0.05, 0.055, 0.08), 0.3, AnimalSketch.QUILL, 0.35)
		c.blend(Color(0.75, 0.74, 0.70), smoothstep(0.42, 0.5, t * (1.0 + u)) * smoothstep(0.78, 0.7, t * (1.0 + u)) * (1.0 if s > -0.5 else 0.0) * smoothstep(0.1, 0.3, u))
	return p


## Jay: 34 cm, pinkish brown, black moustache, blue barred patch in the wing.
static func jay() -> BirdPlan:
	var p: BirdPlan = _small_bird()
	p.fill_out(0.94, 0.98)
	p.bill(1.35, 1.0)
	p.tail_length = 7.0
	p.tail_wide = 1.25
	p.eye_size = 0.24
	p.iris = Color(0.42, 0.50, 0.58)
	p.pupil = 0.45
	p.chord = 6.0
	p.tip_round = 0.22
	p.tip_angle = 0.3
	p.scale_by(2.05)
	p.feathers = 28.0
	var pink := Color(0.40, 0.235, 0.165)
	var black := Color(0.014, 0.013, 0.015)
	var white := Color(0.80, 0.78, 0.74)
	p.bill_color = Color(0.035, 0.033, 0.035)
	p.leg_color = Color(0.36, 0.23, 0.17)
	p.trousers = pink
	p.coat = func(c: AnimalSketch.SkinPoint, _at: Vector3, ring: float, angle: float) -> void:
		BirdPlan.paint(c, pink.lerp(Color(0.52, 0.36, 0.27), smoothstep(1.4, 2.4, angle)), pink * 0.8, 0.2, AnimalSketch.EDGED, 0.1)
		c.blend(white, smoothstep(2.4, 1.6, ring))
		c.blend(white, smoothstep(7.2, 7.8, ring) * smoothstep(2.3, 2.7, angle) * 0.8)
		if ring > 7.6 and angle < 0.85:
			BirdPlan.paint(c, Color(0.52, 0.46, 0.40), black, 0.9, AnimalSketch.STREAKED)
		c.blend(black, smoothstep(8.2, 8.7, ring) * smoothstep(1.68, 1.80, angle) * smoothstep(2.35, 2.2, angle))
	p.coverts = func(c: AnimalSketch.SkinPoint, out: float, back: float) -> void:
		BirdPlan.paint(c, pink * 0.95, pink * 1.3, 0.3, AnimalSketch.EDGED, 0.12)
		if out > 0.58 and back > 0.30:
			BirdPlan.paint(c, Color(0.10, 0.27, 0.62), Color(0.012, 0.020, 0.06), 0.9, AnimalSketch.BARRED, 0.4)
	p.quills = func(c: AnimalSketch.SkinPoint, primary: bool, u: float, t: float, _s: float) -> void:
		BirdPlan.paint(c, black, Color(0.45, 0.44, 0.42) if primary else black * 2.0, 0.55, AnimalSketch.QUILL, 0.25)
		if not primary and u > 0.45:
			c.blend(white, smoothstep(0.35, 0.45, t) * smoothstep(0.80, 0.70, t))
	p.tail = func(c: AnimalSketch.SkinPoint, _u: float, _t: float, _s: float) -> void:
		BirdPlan.paint(c, black, black * 2.0, 0.3, AnimalSketch.QUILL, 0.3)
	return p
