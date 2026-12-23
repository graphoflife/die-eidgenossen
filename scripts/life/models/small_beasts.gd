class_name SmallBeasts
extends RefCounted
## Frog, lizard, fish, snail, bat, and the burrow of the marmots.


static func _simple(draw: Callable, rig: Dictionary) -> AnimalModel:
	var model := AnimalModel.new()
	model.near = draw.call(false)
	model.far = draw.call(true)
	model.rig = rig
	return model


# --- Frog and lizard: the same plan as the big animals -------------------------------

## Common frog, 7.5 cm, sitting. In a jump its legs stretch backwards.
static func frog() -> BeastPlan:
	var p := BeastPlan.new()
	p.rings = [[3.6, 1.15, 0.45, 0.6, 0.0], [2.8, 1.5, 0.95, 1.35, 0.0], [1.4, 2.1, 1.35, 1.75, 0.0], [0.0, 2.75, 1.50, 1.85, 0.0], [-1.4, 3.25, 1.35, 1.75, 0.1],
		[-2.5, 3.55, 1.10, 1.62, 0.6], [-3.5, 3.60, 0.80, 1.25, 1.2], [-4.2, 3.50, 0.45, 0.70, 1.8]]
	p.neck_ring = 4.4
	p.skull_ring = 5.6
	p.front = [Vector3(1.45, 2.6, -1.5), Vector3(2.25, 1.7, -0.9), Vector3(1.9, 0.75, -1.9), Vector3(1.9, 0.22, -1.9)]
	p.hind = [Vector3(1.05, 1.6, 2.5), Vector3(2.6, 1.55, -0.3), Vector3(2.0, 0.60, 3.0), Vector3(2.5, 0.20, 1.0)]
	p.front_thick = [0.55, 0.48, 0.40, 0.36, 0.30, 0.26, 0.26]
	p.hind_thick = [0.95, 1.0, 0.78, 0.58, 0.38, 0.30, 0.28]
	p.leg_flat = Vector2(0.9, 0.9)
	p.paw = 0.42
	p.paw_long = 3.2
	p.eye_ring = 5.2
	p.eye_angle = 0.78
	p.eye_size = 0.50
	p.eye_out = Vector3(1.0, 0.42, -0.35)
	p.iris = Color(0.56, 0.36, 0.06)
	p.pupil = 0.55
	p.slit = -0.7
	p.lid = Color(0.20, 0.12, 0.05)
	p.ear_long = 0.0
	p.nose_size = Vector3.ZERO
	var back := Color(0.255, 0.165, 0.065)
	var belly := Color(0.60, 0.52, 0.30)
	var dark := Color(0.050, 0.030, 0.016)
	p.bulge = func(at: Vector3, _ring: float) -> float:
		# Bulging eyes, and the ridges along the back.
		return 0.42 * BirdPlan.spot(at, Vector3(1.05, 4.45, -2.6), Vector3(0.75, 0.6, 0.8), 0.8) + 0.10 * BirdPlan.spot(at, Vector3(1.15, 4.0, 0.0), Vector3(0.25, 1.2, 3.2), 0.6)
	p.coat = func(c: AnimalSketch.SkinPoint, at: Vector3, ring: float, angle: float) -> void:
		BirdPlan.paint(c, back.lerp(belly, smoothstep(1.7, 2.3, angle)), dark, 0.75 * smoothstep(2.4, 1.6, angle), AnimalSketch.WET_SKIN, 0.62)
		# The dark mask behind the eye.
		c.blend(dark, 0.95 * BirdPlan.spot(at, Vector3(1.7, 3.55, -1.9), Vector3(0.7, 0.42, 1.0), 0.4))
		c.blend(belly, 0.7 * smoothstep(5.0, 5.6, ring) * smoothstep(1.6, 1.8, angle))
	p.leg_coat = func(c: AnimalSketch.SkinPoint, front: bool, share: float, _at: Vector3) -> void:
		var bar: float = 0.0 if front else smoothstep(0.25, 0.75, sin(share * 9.0))
		BirdPlan.paint(c, back.lerp(dark, bar * 0.75), dark, 0.4, AnimalSketch.WET_SKIN, 0.55)
	p.look = {&"air_hind": Vector2(-0.012, 0.098), &"air_front": Vector2(-0.018, 0.012), &"air_toes": 1.5, &"breath": 0.10, &"breaths": 1.5, &"stance_walk": 0.6, &"shadow_slimmer": 0.001}
	p.stride = 5.0
	return p


## Wall lizard, 17 cm with its tail.
static func lizard() -> BeastPlan:
	var p := BeastPlan.new()
	p.rings = [[4.3, 0.84, 0.30, 0.34, 0.0], [2.9, 0.98, 0.50, 0.60, 0.0], [0.8, 1.05, 0.62, 0.85, 0.0], [-1.0, 1.10, 0.60, 0.78, 0.0], [-2.3, 1.20, 0.50, 0.56, 0.1], [-3.0, 1.32, 0.46, 0.55, 0.7],
		[-3.8, 1.42, 0.46, 0.58, 1.3], [-4.6, 1.38, 0.36, 0.44, 2.0], [-5.3, 1.30, 0.20, 0.22, 2.0]]
	p.neck_ring = 4.4
	p.skull_ring = 5.4
	p.front = [Vector3(0.55, 1.05, -2.0), Vector3(1.5, 1.25, -1.7), Vector3(1.75, 0.45, -2.3), Vector3(1.85, 0.13, -2.4)]
	p.hind = [Vector3(0.55, 1.0, 2.6), Vector3(1.65, 1.2, 2.0), Vector3(1.75, 0.45, 3.1), Vector3(1.95, 0.13, 2.8)]
	p.front_thick = [0.22, 0.21, 0.17, 0.14, 0.12, 0.10, 0.09]
	p.hind_thick = [0.32, 0.30, 0.23, 0.18, 0.13, 0.11, 0.10]
	p.leg_flat = Vector2(0.9, 0.9)
	p.paw = 0.24
	p.paw_long = 2.6
	p.eye_ring = 6.4
	p.eye_angle = 1.1
	p.eye_size = 0.17
	p.iris = Color(0.50, 0.26, 0.06)
	p.ear_long = 0.0
	p.nose_size = Vector3.ZERO
	p.tail_kind = AnimalSketch.WET_SKIN
	p.tail_points = [[3.0, 0.95, 0.40], [5.5, 0.66, 0.31], [8.0, 0.36, 0.22], [10.5, 0.20, 0.13], [12.6, 0.12, 0.04]]
	var brown := Color(0.225, 0.165, 0.085)
	var dark := Color(0.042, 0.030, 0.018)
	var pale := Color(0.52, 0.44, 0.27)
	p.tail_colors = [brown, brown * 0.9, brown * 0.9, brown * 0.8]
	p.coat = func(c: AnimalSketch.SkinPoint, _at: Vector3, _ring: float, angle: float) -> void:
		BirdPlan.paint(c, brown.lerp(pale, smoothstep(1.75, 2.2, angle)), dark, 0.75, AnimalSketch.WET_SKIN, 0.35)
		# Dark flanks between two pale lines.
		c.blend(dark, smoothstep(0.85, 1.0, angle) * smoothstep(1.62, 1.45, angle) * 0.85)
		c.blend(pale, smoothstep(0.62, 0.72, angle) * smoothstep(0.92, 0.82, angle) * 0.7)
	p.leg_coat = func(c: AnimalSketch.SkinPoint, _front: bool, _share: float, _at: Vector3) -> void: BirdPlan.paint(c, brown, dark, 0.6, AnimalSketch.WET_SKIN, 0.3)
	p.look = {&"tail_sway": 0.25, &"tail_speed": 0.15, &"breath": 0.05, &"breaths": 1.2, &"stance_run": 0.5, &"shadow_slimmer": 0.001, &"order_run": Vector4(0.0, 0.5, 0.5, 0.0)}
	p.stride = 5.0
	p.stride_run = 9.0
	return p


# --- Fish -----------------------------------------------------------------------------

static func fish(length: float, trout: bool) -> AnimalModel:
	var draw := func(simple: bool) -> ArrayMesh:
		var sketch := AnimalSketch.new()
		var l: float = length * 100.0
		var skin := BodySkin.new()
		var high: float = 0.108 if trout else 0.095
		skin.rings = []
		for ring: Array in [[0.40, 0.0, 0.34, 0.12], [0.33, 0.0, 0.40, 0.20], [0.20, 0.0, 0.66, 0.38], [0.05, -0.004, 0.94, 0.55], [-0.12, -0.006, 1.0, 0.60], [-0.26, -0.004, 0.88, 0.58], [-0.36, 0.0, 0.70, 0.48], [-0.44, 0.0, 0.44, 0.32], [-0.49, -0.002, 0.16, 0.14]]:
			skin.rings.append([ring[0] * l, ring[1] * l + l * 0.11, ring[2] * high * l, ring[3] * high * l, 0.0])
		var back: Color = Color(0.050, 0.046, 0.022) if trout else Color(0.085, 0.082, 0.045)
		var side_color: Color = Color(0.27, 0.185, 0.062) if trout else Color(0.42, 0.40, 0.30)
		var belly: Color = Color(0.58, 0.46, 0.24) if trout else Color(0.78, 0.76, 0.68)
		var paint := func(c: AnimalSketch.SkinPoint, _at: Vector3, _ring: float, angle: float) -> void:
			BirdPlan.paint(c, back.lerp(side_color, smoothstep(0.35, 1.35, angle)).lerp(belly, smoothstep(1.7, 2.6, angle)), Color(0.40, 0.055, 0.025) if trout and angle > 1.35 else Color(0.030, 0.024, 0.018),
					(0.95 if trout else 0.35) * smoothstep(2.1, 1.7, angle), AnimalSketch.FISH_SKIN, 0.75)
			if not trout:
				c.blend(Color(0.035, 0.033, 0.026), smoothstep(1.35, 1.45, angle) * smoothstep(1.75, 1.6, angle) * 0.8)
		skin.draw(sketch, 1 if simple else 3, 8 if simple else 20, paint)
		for side: float in [-1.0, 1.0]:
			sketch.eye(skin.point(6.75, side * 1.15) - Vector3(side, 0.1, 0) * length * 0.006, length * 0.016, Vector3(side, 0.15, -0.2), 0.0, Color(0.55, 0.45, 0.20), 0.62, 0.0, 4 if simple else 7, 6 if simple else 10)
		var fin := side_color * 0.75
		var y: float = length * 0.11
		var blade := func(root: Vector3, along: Vector3, out: Vector3, sweep: Vector3, notch: float, face: Vector3) -> void:
			sketch.sheet(4, 6, false, func(c: AnimalSketch.SkinPoint, row: int, column: int) -> void:
				var t: float = row / 3.0
				var s: float = column / 5.0
				# Rounded corners; the tail is forked.
				var edge: float = (1.0 - notch * (1.0 - absf(s * 2.0 - 1.0))) * (1.0 - 0.45 * pow(absf(s * 2.0 - 1.0), 4.0) * float(notch <= 0.0) - 0.22 * pow(absf(s * 2.0 - 1.0), 6.0))
				c.at = root + along * s + (out * edge + sweep) * t
				c.uv = Vector2(s, t) * length * 0.1
				c.part = AnimalSketch.SPINE
				c.share = 0.0
				c.thin = 0.8
				c.sheen = 0.0
				c.size = 0.003
				BirdPlan.paint(c, fin * (0.7 + 0.5 * absf(sin(s * 16.0))), fin, 0.2, AnimalSketch.PLAIN, 0.4), face)
		# Tail, back fin, small fat fin, anal fin, pairs below.
		blade.call(Vector3(0, y - length * 0.035, length * 0.39), Vector3(0, length * 0.07, 0), Vector3(0, 0, length * 0.13), Vector3.ZERO, 0.32 if trout else 0.5, Vector3.RIGHT)
		blade.call(Vector3(0, y + length * 0.095, -length * 0.06), Vector3(0, -length * 0.018, length * 0.12), Vector3(0, length * 0.075, 0), Vector3(0, 0, length * 0.045), 0.0, Vector3.RIGHT)
		if trout:
			blade.call(Vector3(0, y + length * 0.058, length * 0.22), Vector3(0, -length * 0.006, length * 0.025), Vector3(0, length * 0.03, 0), Vector3(0, 0, length * 0.02), 0.0, Vector3.RIGHT)
		blade.call(Vector3(0, y - length * 0.066, length * 0.17), Vector3(0, length * 0.02, length * 0.07), Vector3(0, -length * 0.055, 0), Vector3(0, 0, length * 0.03), 0.0, Vector3.RIGHT)
		for side: float in [-1.0, 1.0]:
			blade.call(Vector3(side * length * 0.045, y - length * 0.06, -length * 0.25), Vector3(0, -length * 0.006, length * 0.03), Vector3(side * length * 0.06, -length * 0.05, 0), Vector3(0, 0, length * 0.05), 0.0, Vector3.UP)
			blade.call(Vector3(side * length * 0.03, y - length * 0.092, length * 0.03), Vector3(0, 0, length * 0.03), Vector3(side * length * 0.045, -length * 0.035, 0), Vector3(0, 0, length * 0.035), 0.0, Vector3.UP)
		return sketch.commit()
	return _simple(draw, {&"winged": false, &"swims": length * 0.10, &"swim_length": length, &"tail_speed": 1.7 if trout else 3.2, &"pattern_size": length * 0.052, &"breath": 0.0, &"shadow_slimmer": 0.0})


# --- Roman snail -----------------------------------------------------------------------

static func snail() -> AnimalModel:
	var draw := func(simple: bool) -> ArrayMesh:
		var sketch := AnimalSketch.new()
		var flesh := Color(0.42, 0.34, 0.225)
		var skin := BodySkin.new()
		skin.rings = [[4.4, 0.12, 0.10, 0.20, 0.0], [3.0, 0.35, 0.35, 0.65, 0.0], [1.0, 0.55, 0.55, 0.95, 0.0], [-1.2, 0.60, 0.60, 1.0, 0.0], [-2.8, 0.80, 0.70, 0.85, 0.5], [-3.9, 1.10, 0.62, 0.66, 1.0], [-4.5, 1.15, 0.36, 0.40, 1.5]]
		skin.draw(sketch, 1 if simple else 3, 7 if simple else 16, func(c: AnimalSketch.SkinPoint, _at: Vector3, _ring: float, angle: float) -> void:
			BirdPlan.paint(c, flesh.lerp(flesh * 1.35, smoothstep(1.4, 2.0, angle)), flesh * 0.55, 0.6, AnimalSketch.WET_SKIN, 0.65))
		# The shell: a tube that winds outwards to one side.
		var steps: int = 26 if simple else 74
		var sides: int = 6 if simple else 14
		sketch.sheet(steps, sides, true, func(c: AnimalSketch.SkinPoint, row: int, column: int) -> void:
			var t: float = float(row) / (steps - 1)
			var turn: float = t * TAU * 3.6 - 2.2 + PI
			var grow: float = pow(1.32, t * 7.2) / pow(1.32, 7.2)
			var way := Vector3(0, sin(turn), -cos(turn))
			var middle: Vector3 = Vector3(0.75 * (1.0 - grow), 2.35, 0.35) + way * 1.12 * grow
			var a: float = TAU * column / sides
			var r: float = 0.96 * grow
			c.at = (middle + way * cos(a) * r + Vector3.RIGHT * sin(a) * r * 1.05) * 0.01
			c.uv = Vector2(a * r, t * 24.0) * 0.01
			c.part = AnimalSketch.SPINE
			c.share = 0.0
			c.size = 0.0016
			c.sheen = 0.0
			c.thin = 0.1
			var band: float = smoothstep(0.55, 0.8, sin(a * 3.0 + 0.6))
			BirdPlan.paint(c, Color(0.56, 0.42, 0.25).lerp(Color(0.27, 0.145, 0.065), band * 0.75), Color(0.50, 0.36, 0.20), 0.22, AnimalSketch.HORN, 0.45))
		for side: float in [-1.0, 1.0]:
			for long: float in ([1.0] if simple else [1.0, 0.35]):
				var root := Vector3(side * 0.25, 1.35 if long == 1.0 else 0.95, -4.2)
				var tip: Vector3 = root + Vector3(side * 0.65, 1.55, -0.9) * long if long == 1.0 else root + Vector3(side * 0.22, -0.1, -0.55)
				sketch.tube(PackedVector3Array([root * 0.01, root.lerp(tip, 0.5) * 0.01, tip * 0.01]), PackedFloat32Array([0.0013, 0.0009, 0.0010]), AnimalSketch.SPINE, PackedFloat32Array([1.4, 1.7, 2.0]),
						func(c: AnimalSketch.SkinPoint, along: float, _angle: float) -> void:
							BirdPlan.paint(c, flesh.lerp(Color(0.03, 0.025, 0.02), smoothstep(0.85, 1.0, along)), flesh, 0.0, AnimalSketch.WET_SKIN, 0.6), 4 if simple else 7, 2)
		return sketch.commit()
	return _simple(draw, {&"winged": false, &"neck_joint": Vector2(0.007, -0.02), &"skull_joint": Vector2(0.011, -0.036), &"breath": 0.0, &"shadow_slimmer": 0.001})


# --- Bat ------------------------------------------------------------------------------

static func bat() -> AnimalModel:
	var draw := func(simple: bool) -> ArrayMesh:
		var sketch := AnimalSketch.new()
		var brown := Color(0.105, 0.060, 0.030)
		var black := Color(0.026, 0.019, 0.016)
		var skin := BodySkin.new()
		skin.rings = [[3.2, 1.5, 0.3, 0.35, 0.0], [2.2, 1.6, 1.0, 1.1, 0.0], [0.4, 1.8, 1.35, 1.5, 0.0], [-1.4, 2.0, 1.25, 1.4, 0.0], [-2.6, 2.2, 1.0, 1.1, 0.8], [-3.6, 2.35, 0.95, 1.0, 1.5], [-4.6, 2.2, 0.5, 0.6, 2.0]]
		skin.draw(sketch, 1 if simple else 3, 7 if simple else 14, func(c: AnimalSketch.SkinPoint, _at: Vector3, ring: float, _angle: float) -> void:
			BirdPlan.paint(c, brown.lerp(black, smoothstep(5.2, 5.9, ring)), brown * 0.5, 0.5, AnimalSketch.FUR, 0.1))
		for side: float in [-1.0, 1.0]:
			var root: Vector3 = skin.point(4.9, side * 0.7)
			sketch.sheet(3, 3, false, func(c: AnimalSketch.SkinPoint, row: int, column: int) -> void:
				c.at = root + Vector3(side * (column - 1.0) * 0.004 * (1.0 - row * 0.42), row * 0.0055, -row * 0.001)
				c.part = AnimalSketch.SPINE
				c.share = 2.0
				c.thin = 0.4
				BirdPlan.paint(c, black, black, 0.0, AnimalSketch.PLAIN, 0.2), Vector3(0, 0, -1))
			# Skin between long fingers, scalloped behind.
			var columns: int = 13 if simple else 25
			sketch.sheet(4, columns, false, func(c: AnimalSketch.SkinPoint, row: int, column: int) -> void:
				var out: float = float(column) / (columns - 1)
				var back: float = row / 3.0
				var front: float = -0.012 - 0.026 * sin(clampf(out / 0.42, 0.0, 1.0) * PI * 0.5) + 0.050 * pow(maxf(out - 0.42, 0.0) / 0.58, 1.6)
				var fingers: float = absf(sin(clampf((out - 0.12) / 0.88, 0.0, 1.0) * PI * 4.0))
				var chord: float = lerpf(0.066, 0.0, pow(out, 2.6)) * (1.0 - 0.20 * fingers)
				c.at = Vector3(side * (0.010 + 0.155 * out), 0.021 - 0.006 * sin(back * PI), front + chord * back)
				c.uv = Vector2(out, back)
				c.part = AnimalSketch.WING
				c.share = out
				c.thin = 0.55
				c.sheen = 0.0
				BirdPlan.paint(c, black * 1.3, brown, 0.35 * smoothstep(0.75, 1.0, 1.0 - fingers), AnimalSketch.PLAIN, 0.3), Vector3.UP)
		return sketch.commit()
	return _simple(draw, {&"winged": false, &"shoulder": Vector3(0.010, 0.021, -0.012), &"wing_length": 0.165, &"beats": 8.1, &"wing_rise": 0.1, &"neck_joint": Vector2(0.021, -0.02), &"skull_joint": Vector2(0.023, -0.03), &"shadow_slimmer": 0.0})


# --- Burrow ---------------------------------------------------------------------------

## Heap of trampled earth with a dark hole, the door of a marmot family.
static func burrow() -> AnimalModel:
	var draw := func(_simple: bool) -> ArrayMesh:
		var sketch := AnimalSketch.new()
		var earth := Color(0.185, 0.120, 0.066)
		# Radius and height from the depth of the hole over its rim to the foot of the heap.
		var profile: Array = [[0.0, -0.13], [0.09, -0.12], [0.135, -0.03], [0.165, 0.055], [0.21, 0.085], [0.30, 0.070], [0.42, 0.030], [0.56, -0.03], [0.72, -0.13]]
		sketch.sheet(profile.size(), 26, true, func(c: AnimalSketch.SkinPoint, row: int, column: int) -> void:
			var a: float = TAU * column / 26.0
			var bump: float = 1.0 + (0.14 * sin(a * 3.0 + 1.0) + 0.08 * sin(a * 5.0)) * smoothstep(1.0, 5.0, row)
			var ring: Array = profile[row]
			# The roof of the hole overhangs, the earth lies in front of it.
			var back: float = maxf(cos(a), 0.0)
			c.at = Vector3(sin(a) * ring[0] * bump, ring[1] + 0.05 * back * smoothstep(1.0, 4.0, row) * smoothstep(8.0, 5.0, row), cos(a) * ring[0] * bump * 0.95 - (0.14 * smoothstep(3.0, 7.0, row)))
			c.uv = Vector2(a * ring[0], row * 0.08) * 0.25
			c.part = AnimalSketch.SPINE
			c.share = 0.0
			c.size = 0.02
			BirdPlan.paint(c, earth * lerpf(0.05, 1.15, smoothstep(1.0, 4.0, row)), earth * 0.45, 0.7, AnimalSketch.PLAIN, 0.0), Vector3.UP)
		return sketch.commit()
	return _simple(draw, {&"winged": false, &"breath": 0.0, &"shadow_slimmer": 0.0})
