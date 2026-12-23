class_name BigBirds
extends RefCounted
## Pigeon, crows, poultry, water birds, herons and the red kite.


static func pigeon(chequered: bool) -> BirdPlan:
	var p := BirdPlan.new()
	p.rings = [
		[10.5, 11.2, 0.6, 1.0, 0.0], [8.0, 11.7, 2.2, 2.6, 0.0], [5.0, 12.5, 3.9, 4.2, 0.0], [1.5, 13.6, 5.1, 5.1, 0.0], [-2.2, 15.2, 5.5, 5.3, 0.0], [-5.2, 17.4, 4.9, 4.7, 0.1],
		[-6.9, 20.0, 3.5, 3.4, 0.45], [-7.4, 22.5, 2.5, 2.45, 0.8], [-7.9, 24.5, 2.05, 1.95, 1.1], [-8.9, 25.9, 1.80, 1.70, 1.7], [-10.2, 26.2, 1.50, 1.38, 2.0], [-11.2, 26.0, 1.05, 0.92, 2.0], [-11.8, 25.85, 0.62, 0.52, 2.0]]
	p.feathers = 34.0
	p.feather_body = 1.0
	p.feather_head = 0.42
	p.posture = 0.42
	p.neck_ring = 5.0
	p.skull_ring = 8.6
	p.eye_ring = 10.1
	p.eye_angle = 1.3
	p.eye_size = 0.40
	p.iris = Color(0.72, 0.20, 0.03)
	p.pupil = 0.42
	p.bill_above = [[-0.5, 0.15, 0.42, 0.40], [0.15, 0.24, 0.40, 0.42], [0.75, 0.08, 0.24, 0.24], [1.5, -0.05, 0.20, 0.21], [2.0, -0.34, 0.05, 0.06]]
	p.bill_below = [[-0.4, -0.22, 0.34, 0.20], [0.8, -0.20, 0.20, 0.13], [1.8, -0.30, 0.05, 0.05]]
	p.bill_color = Color(0.24, 0.215, 0.215)
	p.bill_tip = Color(0.075, 0.07, 0.075)
	p.hip = Vector3(1.8, 11.4, 1.0)
	p.knee = Vector3(2.5, 8.8, -2.2)
	p.heel = Vector3(2.1, 4.5, 1.9)
	p.foot = Vector3(2.0, 0.36, 0.0)
	p.thigh = 1.7
	p.shank = 0.36
	p.toe = 2.9
	p.leg_color = Color(0.46, 0.085, 0.060)
	p.air_foot = Vector2(-2.2, 4.0)
	p.stride = 17.0
	p.tail_at = Vector2(9.6, 11.3)
	p.tail_length = 11.8
	p.tail_wide = 2.4
	p.tail_closed = 0.03
	p.tail_fork = -0.04
	p.shoulder = Vector3(3.6, 17.2, -3.6)
	p.arm = 11.5
	p.hand = 20.5
	p.chord = 12.5
	p.wrist_forward = 2.6
	p.tip_angle = 0.42
	p.primaries = 10
	p.secondaries = 11
	p.wrist_at = Vector2(-6.2, 15.0)
	p.tip_at = Vector2(15.5, 10.6)
	p.wing_high = 7.4
	p.tips_apart = 1.4
	p.rise = 0.16
	var grey := Color(0.165, 0.190, 0.235)
	var pale := Color(0.275, 0.300, 0.335)
	var dark := Color(0.075, 0.088, 0.115)
	var black := Color(0.022, 0.024, 0.032)
	p.trousers = grey
	p.look = {&"sheen_a": Color(0.025, 0.165, 0.090).linear_to_srgb(), &"sheen_b": Color(0.17, 0.040, 0.165).linear_to_srgb(), &"below": Color(0.62, 0.63, 0.64, 0.7)}
	p.coat = func(c: AnimalSketch.SkinPoint, _at: Vector3, ring: float, angle: float) -> void:
		BirdPlan.paint(c, grey.lerp(pale, 0.3 * smoothstep(1.4, 2.4, angle)), pale, 0.22, AnimalSketch.EDGED, 0.18)
		c.blend(Color(0.68, 0.69, 0.70), smoothstep(3.0, 2.2, ring) * smoothstep(1.1, 0.4, angle) * smoothstep(0.8, 1.4, ring))
		c.blend(dark * 1.3, smoothstep(5.0, 6.2, ring))
		c.sheen = 0.62 * smoothstep(4.6, 5.6, ring) * smoothstep(9.0, 8.0, ring)
	p.coverts = func(c: AnimalSketch.SkinPoint, _out: float, back: float) -> void:
		BirdPlan.paint(c, pale, pale * 1.2, 0.3, AnimalSketch.EDGED, 0.18)
		if chequered:
			BirdPlan.paint(c, black * 1.4, pale, 0.8, AnimalSketch.DOTTED, 0.2)
		c.blend(black, smoothstep(0.80, 0.86, back))
	p.quills = func(c: AnimalSketch.SkinPoint, primary: bool, u: float, t: float, _s: float) -> void:
		BirdPlan.paint(c, dark * 0.9 if primary else pale, pale if primary else pale * 1.1, 0.3, AnimalSketch.QUILL, 0.2)
		if not primary:
			c.blend(black, smoothstep(0.56, 0.62, t) * smoothstep(0.86, 0.80, t) * smoothstep(0.0, 0.2, u))
	p.tail = func(c: AnimalSketch.SkinPoint, u: float, t: float, s: float) -> void:
		BirdPlan.paint(c, grey, pale, 0.25, AnimalSketch.QUILL, 0.2)
		c.blend(black, smoothstep(0.74, 0.80, t))
		if u > 0.95 and s > 0.0:
			c.blend(Color(0.6, 0.6, 0.6), 0.7)
	p.extras = func(sketch: AnimalSketch, skin: BodySkin, simple: bool) -> void:
		# White cere over the bill.
		if not simple:
			var root: Vector3 = skin.middle(p.rings.size() - 1.0)
			for side: float in [-1.0, 1.0]:
				_lump(sketch, root + Vector3(side * 0.0018, 0.0052, -0.0042), Vector3(0.0022, 0.0021, 0.0045), Color(0.74, 0.70, 0.67))
	return p


static func _lump(sketch: AnimalSketch, middle: Vector3, radius: Vector3, color: Color, share: float = 2.0, gloss: float = 0.25) -> void:
	sketch.sheet(7, 9, true, func(c: AnimalSketch.SkinPoint, row: int, column: int) -> void:
		var a: float = PI * row / 6.0
		var b: float = TAU * column / 9.0
		c.at = middle + Vector3(sin(a) * sin(b), sin(a) * cos(b), cos(a)) * radius
		c.uv = Vector2(b, a) * 0.004
		c.part = AnimalSketch.SPINE
		c.share = share
		c.thin = 0.0
		c.sheen = 0.0
		c.size = 0.002
		BirdPlan.paint(c, color, color * 0.7, 0.5, AnimalSketch.PLAIN, gloss))


# --- Crows -----------------------------------------------------------------------

static func crow() -> BirdPlan:
	var p := BirdPlan.new()
	p.rings = [
		[16.0, 17.6, 1.0, 1.7, 0.0], [12.0, 18.1, 3.3, 3.7, 0.0], [7.5, 19.0, 5.4, 5.7, 0.0], [2.0, 20.4, 6.9, 6.8, 0.0], [-3.5, 22.5, 7.2, 6.9, 0.0], [-7.8, 25.2, 6.1, 5.8, 0.1],
		[-10.2, 28.0, 4.9, 4.7, 0.5], [-11.8, 30.4, 4.1, 3.9, 1.0], [-13.6, 31.9, 3.6, 3.35, 1.6], [-15.8, 32.2, 3.05, 2.75, 2.0], [-17.6, 31.7, 2.3, 1.95, 2.0], [-18.7, 31.35, 1.65, 1.35, 2.0]]
	p.feathers = 34.0
	p.feather_body = 1.7
	p.feather_head = 0.7
	p.posture = 0.36
	p.neck_ring = 5.4
	p.skull_ring = 7.4
	p.eye_ring = 9.6
	p.eye_angle = 1.25
	p.eye_size = 0.52
	p.iris = Color(0.045, 0.025, 0.016)
	p.bill_above = [[-1.5, 0.5, 1.35, 1.25], [0.8, 0.45, 1.05, 1.15], [3.2, 0.15, 0.62, 0.80], [4.8, -0.45, 0.30, 0.38], [5.6, -1.05, 0.06, 0.08]]
	p.bill_below = [[-1.2, -0.75, 1.1, 0.7], [1.0, -0.72, 0.85, 0.55], [3.5, -0.72, 0.42, 0.32], [5.2, -0.95, 0.06, 0.06]]
	var black := Color(0.0135, 0.0140, 0.0180)
	p.bill_color = Color(0.022, 0.022, 0.025)
	p.bill_tip = Color(0.030, 0.030, 0.032)
	p.hip = Vector3(2.8, 17.4, 1.5)
	p.knee = Vector3(3.7, 13.6, -3.0)
	p.heel = Vector3(3.2, 7.2, 2.9)
	p.foot = Vector3(3.1, 0.6, 0.0)
	p.thigh = 2.4
	p.shank = 0.52
	p.toe = 4.4
	p.leg_color = Color(0.022, 0.021, 0.022)
	p.claw_color = Color(0.03, 0.03, 0.03)
	p.trousers = black
	p.air_foot = Vector2(-4.0, 6.0)
	p.stride = 30.0
	p.tail_at = Vector2(14.8, 17.8)
	p.tail_length = 17.0
	p.tail_wide = 4.0
	p.tail_fork = -0.14
	p.shoulder = Vector3(5.0, 25.0, -5.4)
	p.arm = 19.0
	p.hand = 28.5
	p.chord = 19.5
	p.wrist_forward = 3.6
	p.tip_angle = 0.24
	p.tip_round = 0.20
	p.primaries = 10
	p.secondaries = 11
	p.fingers = 0.8
	p.wrist_at = Vector2(-9.0, 21.6)
	p.tip_at = Vector2(24.5, 14.2)
	p.wing_high = 10.0
	p.tips_apart = 2.0
	p.rise = 0.1
	p.look = {&"sheen_a": Color(0.022, 0.030, 0.075).linear_to_srgb(), &"sheen_b": Color(0.050, 0.022, 0.070).linear_to_srgb()}
	p.coat = func(c: AnimalSketch.SkinPoint, _at: Vector3, ring: float, _angle: float) -> void:
		BirdPlan.paint(c, black, black * 2.4, 0.35, AnimalSketch.EDGED, 0.44)
		c.sheen = 0.30 * smoothstep(9.5, 5.0, ring)
	SongBirds.plain_wing(p, black, black * 1.05, black * 2.6, 0.45, 0.48)
	return p


## Half as big again as a crow, with a heavy bill, shaggy throat and a wedge tail.
static func raven() -> BirdPlan:
	var p: BirdPlan = crow()
	p.bill(1.18, 1.22)
	p.tail_fork = -0.32
	p.fill_out(1.0, 1.10)
	p.scale_by(1.36)
	return p


## Alpine chough: small yellow bill, red legs.
static func chough() -> BirdPlan:
	var p: BirdPlan = crow()
	p.bill(0.62, 0.60)
	p.fill_out(0.98, 0.84)
	p.tail_length = 19.0
	p.scale_by(0.80)
	p.bill_color = Color(0.78, 0.50, 0.045)
	p.bill_tip = Color(0.74, 0.52, 0.09)
	p.leg_color = Color(0.58, 0.085, 0.030)
	return p


# --- Poultry ---------------------------------------------------------------------

static func hen(look: int) -> BirdPlan:
	var cock: bool = look == 2
	var p := BirdPlan.new()
	p.rings = [
		[13.0, 26.6, 2.2, 2.2, 0.0], [10.5, 25.0, 5.4, 4.9, 0.0], [6.0, 22.8, 8.3, 7.3, 0.0], [0.0, 21.6, 9.3, 8.5, 0.0], [-5.5, 22.6, 8.8, 8.2, 0.0], [-9.4, 25.6, 6.9, 6.4, 0.1],
		[-11.4, 29.6, 5.0, 4.6, 0.45], [-12.3, 33.2, 3.7, 3.4, 0.8], [-12.9, 36.2, 2.8, 2.55, 1.15], [-13.9, 38.0, 2.35, 2.10, 1.7], [-15.4, 38.3, 1.90, 1.65, 2.0], [-16.5, 38.0, 1.30, 1.12, 2.0], [-17.1, 37.8, 0.90, 0.75, 2.0]]
	p.feathers = 32.0
	p.feather_body = 2.0
	p.feather_head = 0.9
	p.posture = 0.0
	p.neck_ring = 5.3
	p.skull_ring = 8.7
	p.neck_bends = 0.75
	p.eye_ring = 10.2
	p.eye_angle = 1.25
	p.eye_size = 0.46
	p.iris = Color(0.62, 0.24, 0.03)
	p.pupil = 0.40
	p.bill_above = [[-0.5, 0.25, 0.75, 0.62], [0.6, 0.25, 0.60, 0.58], [1.6, -0.05, 0.34, 0.36], [2.3, -0.60, 0.06, 0.07]]
	p.bill_below = [[-0.5, -0.45, 0.66, 0.35], [0.8, -0.42, 0.45, 0.26], [1.8, -0.52, 0.06, 0.06]]
	p.bill_color = Color(0.52, 0.34, 0.12)
	p.bill_tip = Color(0.60, 0.45, 0.22)
	p.hip = Vector3(3.2, 18.5, 1.0)
	p.knee = Vector3(4.6, 14.0, -3.6)
	p.heel = Vector3(3.8, 8.0, 2.6)
	p.foot = Vector3(3.6, 0.72, 0.0)
	p.thigh = 3.6
	p.shank = 0.66
	p.toe = 5.2
	p.leg_color = Color(0.50, 0.33, 0.10)
	p.claw_color = Color(0.30, 0.22, 0.14)
	p.stride = 34.0
	p.tail_at = Vector2(10.5, 26.5)
	p.tail_length = 14.0
	p.tail_wide = 4.6
	p.wing_top = 0.75
	p.tail_upright = true
	p.tail_lift = 0.85
	p.shoulder = Vector3(6.8, 25.0, -5.5)
	p.arm = 12.0
	p.hand = 15.0
	p.chord = 14.0
	p.tip_round = 0.25
	p.wrist_at = Vector2(-7.0, 20.4)
	p.tip_at = Vector2(12.0, 22.4)
	p.wing_high = 8.4
	p.tips_apart = 4.0
	var main: Color = [Color(0.36, 0.145, 0.040), Color(0.70, 0.64, 0.53), Color(0.40, 0.075, 0.018)][look]
	var neck: Color = [Color(0.50, 0.25, 0.060), Color(0.74, 0.69, 0.58), Color(0.68, 0.33, 0.045)][look]
	var rim: Color = [Color(0.10, 0.042, 0.018), Color(0.50, 0.43, 0.32), Color(0.13, 0.03, 0.012)][look]
	var tail: Color = [Color(0.050, 0.028, 0.018), Color(0.62, 0.56, 0.45), Color(0.012, 0.022, 0.018)][look]
	var red := Color(0.52, 0.028, 0.022)
	p.trousers = main * 1.1
	p.look = {&"sheen_a": Color(0.012, 0.11, 0.065).linear_to_srgb(), &"sheen_b": Color(0.03, 0.03, 0.10).linear_to_srgb()}
	p.coat = func(c: AnimalSketch.SkinPoint, _at: Vector3, ring: float, angle: float) -> void:
		var low: float = smoothstep(1.5, 2.3, angle)
		if cock:
			var saddle: float = smoothstep(2.6, 1.8, ring) * smoothstep(1.9, 1.2, angle)
			BirdPlan.paint(c, main.lerp(tail, low).lerp(neck, saddle), rim if low < 0.5 else tail * 2.0, 0.5, AnimalSketch.STREAKED if saddle > 0.4 else AnimalSketch.EDGED, 0.35)
			c.sheen = 0.5 * low
		else:
			BirdPlan.paint(c, main.lerp(main * 1.35, low), rim, 0.75, AnimalSketch.EDGED, 0.22)
		if ring > 4.6:
			# Long pointed hackles down the neck.
			var hackle: float = smoothstep(4.6, 5.6, ring)
			c.blend(neck, hackle)
			c.kind = AnimalSketch.STREAKED
			c.amount = 0.65
			c.sheen *= 1.0 - hackle
		# Bare red face.
		if ring > 9.0:
			c.blend(red, smoothstep(9.0, 9.7, ring) * smoothstep(0.65, 0.95, angle))
	p.coverts = func(c: AnimalSketch.SkinPoint, _out: float, back: float) -> void:
		BirdPlan.paint(c, main * 0.95, rim, 0.75, AnimalSketch.EDGED, 0.28)
		if cock:
			# The dark green bar across the wing.
			var bar: float = smoothstep(0.62, 0.72, back)
			c.blend(tail, bar)
			c.sheen = 0.6 * bar
	p.quills = func(c: AnimalSketch.SkinPoint, primary: bool, _u: float, _t: float, _s: float) -> void:
		BirdPlan.paint(c, main.lerp(tail, 0.6 if primary else 0.10), rim, 0.45, AnimalSketch.QUILL, 0.2)
	p.tail = func(c: AnimalSketch.SkinPoint, _u: float, _t: float, _s: float) -> void:
		BirdPlan.paint(c, tail, tail * 2.2, 0.35, AnimalSketch.QUILL, 0.45)
		c.sheen = 0.7 if cock else 0.0
	p.extras = func(sketch: AnimalSketch, skin: BodySkin, simple: bool) -> void:
		_comb(sketch, skin, red, 1.75 if cock else 1.0, simple)
	if cock:
		p.sickles = 1.75
		p.tail_length = 15.0
		p.scale_by(1.15)
	return p


## Single comb with points, and two wattles.
static func _comb(sketch: AnimalSketch, skin: BodySkin, red: Color, size: float, simple: bool) -> void:
	var columns: int = 7 if simple else 21
	for side: float in [-1.0, 1.0]:
		sketch.sheet(2 if simple else 5, columns, false, func(c: AnimalSketch.SkinPoint, row: int, column: int) -> void:
			var along: float = float(column) / (columns - 1)
			var up: float = row / (1.0 if simple else 4.0)
			var foot: Vector3 = skin.point(lerpf(11.7, 8.7, along), 0.0)
			var tooth: float = 0.55 + 0.45 * absf(sin(along * PI * 5.0))
			var high: float = 0.021 * size * (sin(PI * clampf(along * 0.86 + 0.10, 0.0, 1.0)) * tooth + 0.05)
			c.at = foot + Vector3(side * 0.0022 * size * (1.0 - up * 0.8), -0.002 + high * up, high * up * (along - 0.25) * 0.5)
			c.uv = Vector2(along, up) * 0.03
			c.part = AnimalSketch.SPINE
			c.share = 2.0
			c.size = 0.002
			c.thin = 0.45 * up
			c.sheen = 0.0
			BirdPlan.paint(c, red, red * 0.55, 0.5, AnimalSketch.PLAIN, 0.3), Vector3(side, 0.05, 0))
		var hang: Vector3 = skin.point(11.0, side * 2.65)
		_lump(sketch, hang + Vector3(side * 0.001, -0.0095 * size, -0.001), Vector3(0.0024, 0.0115, 0.0062) * size, red, 2.0, 0.3)


# --- Water birds -------------------------------------------------------------------

static func _water_bird() -> BirdPlan:
	var p := BirdPlan.new()
	p.rings = [
		[17.0, 13.0, 1.4, 2.4, 0.0], [13.5, 12.7, 3.6, 4.7, 0.0], [8.0, 12.2, 5.6, 7.1, 0.0], [1.0, 12.1, 6.7, 8.3, 0.0], [-6.0, 12.7, 6.7, 8.1, 0.0], [-11.4, 14.6, 5.6, 6.4, 0.1],
		[-14.2, 17.8, 3.9, 4.0, 0.45], [-15.0, 21.0, 2.85, 2.75, 0.8], [-15.6, 23.8, 2.65, 2.40, 1.1], [-17.0, 25.7, 2.70, 2.30, 1.7], [-19.0, 26.1, 2.45, 2.05, 2.0], [-20.8, 25.5, 1.75, 1.55, 2.0], [-21.7, 25.1, 1.25, 1.25, 2.0]]
	p.feathers = 38.0
	p.feather_body = 1.5
	p.feather_head = 0.45
	p.posture = 0.10
	p.neck_ring = 5.4
	p.skull_ring = 8.8
	p.neck_bends = 0.7
	p.eye_ring = 10.1
	p.eye_angle = 1.12
	p.eye_size = 0.46
	p.iris = Color(0.07, 0.035, 0.018)
	p.bill_above = [[-0.8, 0.30, 1.15, 1.20], [0.8, 0.12, 1.12, 1.02], [2.6, -0.40, 1.12, 0.62], [4.4, -0.62, 1.25, 0.40], [5.6, -0.72, 0.85, 0.22]]
	p.bill_below = [[-0.8, -0.80, 0.98, 0.50], [2.0, -0.98, 0.98, 0.30], [4.4, -0.84, 1.02, 0.16], [5.1, -0.82, 0.6, 0.10]]
	p.hip = Vector3(3.6, 10.0, 3.6)
	p.knee = Vector3(4.8, 7.4, -0.6)
	p.heel = Vector3(4.0, 4.1, 3.6)
	p.foot = Vector3(3.9, 0.5, 0.6)
	p.thigh = 2.2
	p.shank = 0.50
	p.toe = 5.0
	p.webbed = true
	p.leg_color = Color(0.70, 0.22, 0.03)
	p.stride = 24.0
	p.air_foot = Vector2(-1.5, 6.5)
	p.tail_at = Vector2(15.8, 13.2)
	p.tail_length = 9.0
	p.tail_wide = 2.6
	p.tail_fork = -0.25
	p.tail_closed = 0.075
	p.tail_lift = 0.16
	p.shoulder = Vector3(5.6, 15.6, -7.0)
	p.arm = 17.0
	p.hand = 25.5
	p.chord = 13.5
	p.wrist_forward = 3.2
	p.tip_angle = 0.40
	p.primaries = 10
	p.secondaries = 12
	p.wing_top = 0.55
	p.wrist_at = Vector2(-9.0, 11.8)
	p.tip_at = Vector2(18.0, 14.4)
	p.wing_high = 5.2
	p.tips_apart = 1.6
	p.rise = 0.06
	return p


static func duck(drake: bool) -> BirdPlan:
	var p: BirdPlan = _water_bird()
	var buff := Color(0.40, 0.265, 0.145)
	var brown := Color(0.075, 0.046, 0.026)
	var white := Color(0.76, 0.75, 0.71)
	var chest := Color(0.115, 0.040, 0.024)
	var black := Color(0.013, 0.014, 0.017)
	var silver := Color(0.50, 0.49, 0.465)
	p.bill_color = Color(0.56, 0.50, 0.085) if drake else Color(0.46, 0.20, 0.045)
	p.bill_tip = Color(0.50, 0.46, 0.10) if drake else Color(0.30, 0.15, 0.05)
	p.trousers = silver if drake else buff
	p.look = {&"sheen_a": Color(0.010, 0.235, 0.075).linear_to_srgb(), &"sheen_b": Color(0.030, 0.045, 0.20).linear_to_srgb(), &"below": Color(0.72, 0.71, 0.68, 0.75)}
	if drake:
		p.coat = func(c: AnimalSketch.SkinPoint, _at: Vector3, ring: float, angle: float) -> void:
			BirdPlan.paint(c, silver, silver * 0.42, 0.55, AnimalSketch.WAVED, 0.2)
			c.blend(Color(0.21, 0.175, 0.145), smoothstep(1.25, 0.7, angle))
			var rear: float = smoothstep(1.55, 1.2, ring)
			c.blend(black, rear)
			c.amount *= 1.0 - rear
			var front: float = smoothstep(4.2, 4.9, ring + 0.35 * smoothstep(1.2, 2.4, angle))
			c.blend(chest, front)
			if front > 0.5:
				c.kind = AnimalSketch.EDGED
				c.second = chest * 1.9
				c.amount = 0.4
			c.blend(white, smoothstep(6.95, 7.10, ring) * smoothstep(7.55, 7.40, ring) * smoothstep(0.25, 0.5, angle))
			var head: float = smoothstep(7.50, 7.62, ring)
			c.blend(Color(0.010, 0.060, 0.030), head)
			c.amount *= 1.0 - head
			c.sheen = 0.95 * head
			c.gloss = lerpf(c.gloss, 0.5, head)
	else:
		p.coat = func(c: AnimalSketch.SkinPoint, at: Vector3, ring: float, angle: float) -> void:
			BirdPlan.paint(c, brown.lerp(buff * 1.05, smoothstep(1.3, 2.6, angle)), buff * 1.25 if angle < 2.0 else brown * 1.6, 0.95, AnimalSketch.EDGED if angle < 2.0 else AnimalSketch.STREAKED, 0.2)
			if ring > 6.0:
				BirdPlan.paint(c, buff * 1.1, brown, 0.55, AnimalSketch.STREAKED, 0.15)
				c.blend(brown, smoothstep(8.2, 8.8, ring) * smoothstep(0.75, 0.45, angle))
				c.blend(brown, BirdPlan.spot(at, Vector3(2.0, 26.3, -18.6), Vector3(1.2, 0.30, 2.6), 0.3))
	var speculum := Color(0.030, 0.055, 0.36)
	p.coverts = func(c: AnimalSketch.SkinPoint, _out: float, back: float) -> void:
		if drake:
			BirdPlan.paint(c, Color(0.235, 0.215, 0.195), Color(0.33, 0.31, 0.29), 0.4, AnimalSketch.EDGED, 0.2)
		else:
			BirdPlan.paint(c, brown * 1.3, buff * 1.1, 0.95, AnimalSketch.EDGED, 0.2)
		c.blend(white, smoothstep(0.90, 0.95, back))
	p.quills = func(c: AnimalSketch.SkinPoint, primary: bool, u: float, t: float, _s: float) -> void:
		BirdPlan.paint(c, Color(0.155, 0.130, 0.110) if drake or primary else brown * 1.5, buff if not drake else Color(0.30, 0.27, 0.24), 0.5, AnimalSketch.QUILL, 0.25)
		if not primary and u > 0.5:
			var patch: float = smoothstep(0.56, 0.62, t) * smoothstep(0.88, 0.82, t)
			c.blend(speculum, patch)
			c.gloss = lerpf(c.gloss, 0.35, patch)
			c.blend(white, smoothstep(0.92, 0.96, t))
	p.tail = func(c: AnimalSketch.SkinPoint, u: float, _t: float, _s: float) -> void:
		if drake:
			BirdPlan.paint(c, Color(0.52, 0.50, 0.46) if u > 0.2 else Color(0.18, 0.16, 0.14), white, 0.7, AnimalSketch.QUILL, 0.2)
		else:
			BirdPlan.paint(c, brown * 1.4, buff * 1.3, 0.9, AnimalSketch.BARRED_QUILL, 0.2)
	if drake:
		p.extras = func(sketch: AnimalSketch, _skin: BodySkin, simple: bool) -> void:
			# Two black curls over the tail.
			for side: float in ([] if simple else [-1.0, 1.0]):
				sketch.tube(PackedVector3Array([Vector3(side * 0.006, 0.145, 0.160), Vector3(side * 0.007, 0.158, 0.190), Vector3(side * 0.007, 0.182, 0.202), Vector3(side * 0.007, 0.190, 0.184), Vector3(side * 0.007, 0.176, 0.178)]),
						PackedFloat32Array([0.006, 0.0065, 0.006, 0.0045, 0.001]), AnimalSketch.SPINE, PackedFloat32Array([0, 0, 0, 0, 0]),
						func(c: AnimalSketch.SkinPoint, _along: float, _angle: float) -> void:
							BirdPlan.paint(c, black, black, 0.0, AnimalSketch.PLAIN, 0.4)
							c.sheen = 0.3, 7, 3, PackedFloat32Array([0.002, 0.002, 0.002, 0.002, 0.001]))
	return p


## A few days old: down instead of feathers, stubs of wings.
static func duckling() -> BirdPlan:
	var p: BirdPlan = _water_bird()
	for ring: Array in p.rings:
		# Short round body, big head on a short neck.
		ring[0] *= 0.80
		if ring[4] > 0.4:
			ring[1] -= 4.5 * minf(ring[4], 1.0)
			ring[0] += 1.0
	p.fill_out(1.02, 1.42)
	p.raise(-1.2)
	p.bill(0.72, 1.10)
	p.eye_size = 0.80
	p.tail_length = 3.0
	p.arm = 4.0
	p.hand = 3.5
	p.chord = 3.2
	p.wrist_at = Vector2(-6.0, 12.5)
	p.tip_at = Vector2(1.5, 11.5)
	p.wing_high = 3.0
	p.primaries = 3
	p.secondaries = 3
	p.scale_by(0.36)
	p.feather_body = 0.5
	p.feather_head = 0.4
	var yellow := Color(0.72, 0.50, 0.080)
	var brown := Color(0.105, 0.070, 0.024)
	p.bill_color = Color(0.13, 0.10, 0.08)
	p.bill_tip = Color(0.30, 0.18, 0.11)
	p.leg_color = Color(0.16, 0.12, 0.055)
	p.trousers = yellow
	p.look = {&"fur_long": 0.006}
	p.coat = func(c: AnimalSketch.SkinPoint, at: Vector3, ring: float, angle: float) -> void:
		BirdPlan.paint(c, brown.lerp(yellow, smoothstep(1.0, 1.75, angle)), yellow * 1.2, 0.3, AnimalSketch.FUR, 0.05)
		c.uv *= p.feather_head * 0.01
		c.blend(yellow, 0.8 * BirdPlan.spot(at, Vector3(2.0, 5.2, 1.6), Vector3(0.9, 0.6, 0.7)))
		if ring > 7.4:
			c.blend(yellow, smoothstep(7.4, 8.0, ring) * smoothstep(0.62, 0.9, angle))
			c.blend(brown, BirdPlan.spot(at, Vector3(1.0, 7.35, -5.0), Vector3(0.7, 0.13, 1.5), 0.3))
	SongBirds.plain_wing(p, brown * 1.3, brown * 1.3, yellow, 0.4, 0.05)
	return p


## Black, round-backed, with the white shield on its forehead.
static func coot() -> BirdPlan:
	var p: BirdPlan = _water_bird()
	p.bill_above = [[-0.8, 0.55, 0.95, 1.05], [0.8, 0.40, 0.82, 0.90], [2.6, -0.10, 0.52, 0.50], [4.2, -0.60, 0.08, 0.10]]
	p.bill_below = [[-0.8, -0.60, 0.80, 0.50], [1.6, -0.62, 0.55, 0.34], [3.8, -0.70, 0.08, 0.08]]
	p.fill_out(1.08, 0.98)
	p.tail_length = 5.0
	p.webbed = false
	p.scale_by(0.70)
	var black := Color(0.020, 0.022, 0.027)
	var white := Color(0.86, 0.83, 0.77)
	p.iris = Color(0.45, 0.03, 0.02)
	p.pupil = 0.45
	p.bill_color = white
	p.bill_tip = white * 0.95
	p.leg_color = Color(0.22, 0.25, 0.13)
	p.trousers = black
	p.coat = func(c: AnimalSketch.SkinPoint, _at: Vector3, ring: float, angle: float) -> void:
		BirdPlan.paint(c, black.lerp(black * 0.55, smoothstep(6.0, 7.5, ring)), black * 2.2, 0.35, AnimalSketch.EDGED, 0.25)
		c.blend(white, smoothstep(10.3, 10.7, ring) * smoothstep(0.80, 0.62, angle))
	SongBirds.plain_wing(p, black * 1.2, black * 1.2, black * 2.4, 0.4, 0.25)
	return p


## Farm goose, mostly white with a grey saddle.
static func goose(pied: bool) -> BirdPlan:
	var p: BirdPlan = _water_bird()
	for ring: Array in p.rings:
		if ring[4] > 0.3:
			ring[1] += 9.0 * clampf((ring[4] - 0.3) / 0.8, 0.0, 1.0)
	p.bill_above = [[-0.8, 0.45, 1.05, 1.20], [0.8, 0.30, 1.0, 1.02], [2.6, -0.25, 0.82, 0.62], [4.0, -0.72, 0.62, 0.35], [4.6, -1.0, 0.25, 0.14]]
	p.bill_below = [[-0.8, -0.80, 0.90, 0.50], [2.2, -0.90, 0.68, 0.32], [4.2, -1.05, 0.25, 0.12]]
	p.fill_out(1.06, 0.98)
	p.raise(3.0)
	p.stride = 26.0
	p.scale_by(1.62)
	p.feathers = 30.0
	p.feather_body = 2.2
	p.iris = Color(0.10, 0.16, 0.26)
	var white := Color(0.76, 0.745, 0.69)
	var grey := Color(0.175, 0.155, 0.135)
	p.bill_color = Color(0.74, 0.27, 0.045)
	p.bill_tip = Color(0.76, 0.50, 0.33)
	p.trousers = white
	p.coat = func(c: AnimalSketch.SkinPoint, _at: Vector3, ring: float, angle: float) -> void:
		BirdPlan.paint(c, white, Color(0.60, 0.56, 0.48), 0.5, AnimalSketch.EDGED, 0.15)
		if pied:
			var saddle: float = maxf(smoothstep(1.9, 1.4, angle) * smoothstep(1.6, 2.2, ring) * smoothstep(5.2, 4.6, ring), smoothstep(7.6, 8.4, ring))
			c.blend(grey, saddle)
			c.second = c.second.lerp(grey * 2.2, saddle)
	var wing: Color = grey if pied else white
	SongBirds.plain_wing(p, wing, wing * 0.9, Color(0.60, 0.56, 0.48), 0.8, 0.18)
	return p


# --- Long legs ---------------------------------------------------------------------

static func heron() -> BirdPlan:
	var p := BirdPlan.new()
	p.rings = [
		[16.0, 47.6, 1.0, 1.7, 0.0], [11.0, 49.0, 3.6, 3.9, 0.0], [4.0, 52.0, 6.3, 6.1, 0.0], [-3.0, 56.0, 7.2, 6.5, 0.0], [-8.8, 60.4, 6.1, 5.3, 0.05], [-12.6, 64.8, 4.2, 3.7, 0.25],
		[-14.0, 69.2, 2.9, 2.5, 0.42], [-12.4, 73.4, 2.2, 2.0, 0.56], [-10.4, 77.6, 1.95, 1.8, 0.70], [-10.6, 82.2, 1.85, 1.75, 0.88], [-12.8, 86.0, 1.90, 1.75, 1.1], [-16.2, 87.6, 2.10, 1.75, 1.7],
		[-19.8, 87.4, 1.90, 1.50, 2.0], [-22.8, 86.9, 1.25, 1.05, 2.0]]
	p.feathers = 38.0
	p.feather_body = 2.2
	p.feather_head = 1.1
	p.posture = 0.52
	p.neck_ring = 4.6
	p.skull_ring = 10.6
	p.neck_bends = 0.8
	p.eye_ring = 12.0
	p.eye_angle = 1.3
	p.eye_size = 0.62
	p.iris = Color(0.80, 0.62, 0.06)
	p.pupil = 0.34
	p.bill_above = [[-1.0, 0.25, 1.0, 0.75], [2.0, 0.20, 0.72, 0.60], [7.0, -0.05, 0.42, 0.38], [12.4, -0.42, 0.05, 0.06]]
	p.bill_below = [[-1.0, -0.55, 0.90, 0.50], [2.0, -0.52, 0.62, 0.42], [7.0, -0.48, 0.34, 0.26], [12.0, -0.50, 0.05, 0.05]]
	p.bill_color = Color(0.66, 0.42, 0.09)
	p.bill_tip = Color(0.46, 0.32, 0.10)
	p.hip = Vector3(3.0, 49.0, 2.6)
	p.knee = Vector3(3.8, 41.0, -4.6)
	p.heel = Vector3(3.2, 23.0, 2.6)
	p.foot = Vector3(3.1, 0.7, 0.0)
	p.thigh = 2.5
	p.shank = 0.62
	p.toe = 8.0
	p.leg_color = Color(0.21, 0.175, 0.105)
	p.air_foot = Vector2(-9.0, 44.0)
	p.air_toes = 1.5
	p.stride = 62.0
	p.tail_at = Vector2(14.5, 48.2)
	p.tail_length = 15.0
	p.tail_wide = 4.4
	p.shoulder = Vector3(4.8, 60.2, -6.6)
	p.arm = 40.0
	p.hand = 47.0
	p.chord = 34.0
	p.wrist_forward = 7.0
	p.tip_angle = 0.26
	p.tip_round = 0.18
	p.primaries = 10
	p.secondaries = 15
	p.fingers = 0.7
	p.wrist_at = Vector2(-10.6, 55.4)
	p.tip_at = Vector2(23.0, 40.4)
	p.wing_high = 12.5
	p.tips_apart = 1.6
	p.rise = 0.12
	var grey := Color(0.255, 0.285, 0.325)
	var white := Color(0.72, 0.72, 0.69)
	var black := Color(0.020, 0.024, 0.036)
	p.trousers = white * 0.85
	p.look = {&"below": Color(0.30, 0.33, 0.37, 0.6)}
	p.coat = func(c: AnimalSketch.SkinPoint, _at: Vector3, ring: float, angle: float) -> void:
		BirdPlan.paint(c, grey.lerp(white, smoothstep(1.8, 2.3, angle)), grey * 1.5, 0.3, AnimalSketch.EDGED, 0.14)
		var neck: float = smoothstep(4.4, 5.6, ring)
		c.blend(white.lerp(Color(0.44, 0.43, 0.42), smoothstep(1.2, 0.4, angle) * smoothstep(11.0, 9.5, ring)), neck)
		if neck > 0.5 and angle > 2.72 and ring < 10.4:
			BirdPlan.paint(c, white, black, 0.95, AnimalSketch.STREAKED)
		c.blend(black, smoothstep(10.9, 11.4, ring) * smoothstep(0.55, 0.72, angle) * smoothstep(1.20, 1.05, angle))
	p.coverts = func(c: AnimalSketch.SkinPoint, out: float, _back: float) -> void:
		BirdPlan.paint(c, grey, grey * 1.5, 0.45, AnimalSketch.EDGED, 0.16)
		c.blend(black, smoothstep(0.80, 0.90, out))
	p.quills = func(c: AnimalSketch.SkinPoint, primary: bool, _u: float, _t: float, _s: float) -> void:
		BirdPlan.paint(c, black * 1.4 if primary else Color(0.105, 0.120, 0.145), grey, 0.3, AnimalSketch.QUILL, 0.25)
	p.tail = func(c: AnimalSketch.SkinPoint, _u: float, _t: float, _s: float) -> void:
		BirdPlan.paint(c, grey, grey * 1.4, 0.3, AnimalSketch.QUILL, 0.2)
	p.extras = func(sketch: AnimalSketch, skin: BodySkin, simple: bool) -> void:
		# Two long black plumes from the nape.
		for side: float in ([] if simple else [-1.0, 1.0]):
			var root: Vector3 = skin.point(10.9, side * 0.5)
			sketch.tube(PackedVector3Array([root, root + Vector3(side * 0.002, -0.022, 0.050), root + Vector3(side * 0.004, -0.065, 0.105)]), PackedFloat32Array([0.0042, 0.0032, 0.0005]),
					AnimalSketch.SPINE, PackedFloat32Array([1.4, 1.4, 1.4]), func(c: AnimalSketch.SkinPoint, _along: float, _angle: float) -> void:
						BirdPlan.paint(c, black, black, 0.0, AnimalSketch.PLAIN, 0.3), 6, 4, PackedFloat32Array([0.0018, 0.0014, 0.0004]))
	return p


static func stork() -> BirdPlan:
	var p: BirdPlan = heron()
	for ring: Array in p.rings:
		# A straighter, thicker neck.
		if ring[4] > 0.3 and ring[4] < 1.0:
			ring[0] = lerpf(ring[0], -13.0, 0.7)
	p.fill_out(1.12, 1.25)
	p.bill(1.30, 1.25)
	p.scale_by(1.06)
	var white := Color(0.80, 0.78, 0.73)
	var black := Color(0.018, 0.018, 0.022)
	var red := Color(0.64, 0.075, 0.030)
	p.bill_color = red
	p.bill_tip = red * 0.9
	p.leg_color = red * 0.95
	p.iris = Color(0.04, 0.025, 0.02)
	p.trousers = white
	p.look = {&"below": Color(1, 1, 1, 0)}
	p.extras = Callable()
	p.coat = func(c: AnimalSketch.SkinPoint, at: Vector3, _ring: float, _angle: float) -> void:
		BirdPlan.paint(c, white, white * 0.72, 0.45, AnimalSketch.EDGED, 0.14)
		c.blend(black, BirdPlan.spot(at, Vector3(1.6, 92.8, -21.0), Vector3(1.1, 0.8, 1.7), 0.3))
	p.coverts = func(c: AnimalSketch.SkinPoint, _out: float, back: float) -> void:
		BirdPlan.paint(c, white, white * 0.72, 0.4, AnimalSketch.EDGED, 0.15)
		c.blend(black, smoothstep(0.80, 0.86, back))
	p.quills = func(c: AnimalSketch.SkinPoint, _primary: bool, _u: float, _t: float, _s: float) -> void:
		BirdPlan.paint(c, black, black * 3.0, 0.4, AnimalSketch.QUILL, 0.35)
	p.tail = func(c: AnimalSketch.SkinPoint, _u: float, _t: float, _s: float) -> void:
		BirdPlan.paint(c, white, white * 0.8, 0.3, AnimalSketch.QUILL, 0.15)
	return p


# --- Red kite ------------------------------------------------------------------------

## 62 cm long, 1.7 m across: rust red, deeply forked tail, pale windows below.
static func kite() -> BirdPlan:
	var p := BirdPlan.new()
	p.rings = [
		[14.0, 10.4, 1.2, 2.1, 0.0], [9.0, 11.2, 3.5, 4.0, 0.0], [3.0, 12.7, 5.4, 5.6, 0.0], [-3.0, 14.8, 6.0, 5.9, 0.0], [-8.0, 17.2, 5.1, 5.0, 0.15], [-11.0, 19.2, 4.1, 3.9, 0.7],
		[-13.0, 20.5, 3.4, 3.2, 1.2], [-15.0, 21.1, 2.9, 2.6, 2.0], [-16.8, 20.8, 2.1, 1.8, 2.0], [-17.8, 20.5, 1.45, 1.15, 2.0]]
	p.feathers = 32.0
	p.feather_body = 2.0
	p.feather_head = 1.4
	p.posture = 0.36
	p.neck_ring = 4.2
	p.skull_ring = 6.0
	p.eye_ring = 7.5
	p.eye_angle = 1.2
	p.eye_size = 0.62
	p.iris = Color(0.72, 0.58, 0.22)
	p.pupil = 0.40
	p.bill_above = [[-0.8, 0.45, 1.05, 0.95], [0.8, 0.45, 0.78, 0.85], [2.0, -0.05, 0.45, 0.55], [2.7, -1.0, 0.22, 0.26], [2.75, -1.6, 0.04, 0.05]]
	p.bill_below = [[-0.8, -0.60, 0.90, 0.45], [1.0, -0.62, 0.55, 0.32], [2.0, -0.75, 0.08, 0.08]]
	p.bill_color = Color(0.66, 0.44, 0.07)
	p.bill_tip = Color(0.03, 0.03, 0.03)
	p.hip = Vector3(2.4, 11.0, 1.5)
	p.knee = Vector3(3.2, 8.6, -2.0)
	p.heel = Vector3(2.8, 5.0, 1.6)
	p.foot = Vector3(2.8, 0.7, 0.0)
	p.thigh = 2.2
	p.shank = 0.6
	p.toe = 3.6
	p.leg_color = Color(0.68, 0.48, 0.09)
	p.air_foot = Vector2(-3.2, 8.0)
	p.tail_at = Vector2(13.0, 10.8)
	p.tail_length = 25.0
	p.tail_wide = 5.6
	p.tail_fork = 0.42
	p.tail_open = 0.105
	p.tail_closed = 0.045
	p.tail_fan = 0.75
	p.shoulder = Vector3(4.2, 18.0, -5.4)
	p.arm = 34.0
	p.hand = 50.0
	p.chord = 24.0
	p.wrist_forward = 6.5
	p.tip_angle = 0.30
	p.tip_round = 0.16
	p.primaries = 10
	p.secondaries = 14
	p.fingers = 1.0
	p.wrist_at = Vector2(-8.5, 14.4)
	p.tip_at = Vector2(32.0, 5.4)
	p.wing_high = 8.6
	p.tips_apart = 1.6
	p.rise = 0.10
	var rust := Color(0.325, 0.098, 0.026)
	var dark := Color(0.055, 0.032, 0.022)
	var pale := Color(0.52, 0.49, 0.44)
	p.trousers = rust * 1.15
	p.coat = func(c: AnimalSketch.SkinPoint, _at: Vector3, ring: float, angle: float) -> void:
		BirdPlan.paint(c, rust.lerp(rust * 1.35, smoothstep(1.4, 2.4, angle)), dark, 0.85, AnimalSketch.STREAKED, 0.12)
		c.blend(pale, smoothstep(4.6, 5.8, ring))
	p.coverts = func(c: AnimalSketch.SkinPoint, out: float, back: float) -> void:
		BirdPlan.paint(c, dark.lerp(rust, 0.85 - 0.5 * back), Color(0.46, 0.24, 0.10), 0.7, AnimalSketch.EDGED, 0.15)
		c.blend(dark, smoothstep(0.75, 0.95, out) * 0.7)
	p.quills = func(c: AnimalSketch.SkinPoint, primary: bool, u: float, t: float, _s: float) -> void:
		BirdPlan.paint(c, dark, dark * 2.2, 0.35, AnimalSketch.BARRED_QUILL, 0.2)
		if primary:
			# The window at the root of the hand.
			c.blend(Color(0.70, 0.66, 0.60), smoothstep(0.70, 0.56, t + 0.10 * u))
			c.thin = 0.9
	p.tail = func(c: AnimalSketch.SkinPoint, u: float, t: float, _s: float) -> void:
		BirdPlan.paint(c, Color(0.45, 0.145, 0.035), Color(0.30, 0.09, 0.025), 0.3, AnimalSketch.BARRED_QUILL, 0.15)
		c.blend(dark, smoothstep(0.90, 0.99, t) * u)
		c.thin = 0.9
	return p
