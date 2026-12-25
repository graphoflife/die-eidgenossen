class_name Insects
extends RefCounted
## Butterflies with painted wings, bumblebee, dragonfly, grasshopper, ladybird.
## Everything in life size; LifeCast draws them somewhat larger.

const PICTURE: int = 224
const DARK := Color(0.030, 0.023, 0.018)


# --- Butterflies ------------------------------------------------------------------------

## span: length of one wing, metres. fore, hind: outline as [angle, radius] seen
## from the root of the wing, angle in degrees towards the front.
## paint: (hind, under, u = root to rim, w = back to front edge, place) -> Color
static func _butterfly(span: float, fore: Array, hind: Array, paint: Callable, fur: Color) -> AnimalModel:
	var model := AnimalModel.new()
	model.near = _butterfly_mesh(span, fur, false)
	model.far = _butterfly_mesh(span, fur, true)
	var image := Image.create_empty(PICTURE * 2, PICTURE, false, Image.FORMAT_RGBA8)
	for under: int in 2:
		for y: int in PICTURE:
			for x: int in PICTURE:
				var place := Vector2((x + 0.5) / PICTURE * 1.04, 0.80 - (y + 0.5) / PICTURE * 1.60)
				var color: Color = _wing_color(place, hind, true, under == 1, paint)
				var front: Color = _wing_color(place, fore, false, under == 1, paint)
				# Seen from below the hind wing lies in front.
				var top: Color = color if under == 1 and color.a > 0.5 else front
				var low: Color = front if under == 1 else color
				var result: Color = top if top.a > 0.5 else low
				result.a = maxf(front.a, color.a)
				var stored: Color = result.linear_to_srgb()
				stored.a = result.a
				image.set_pixel(x + under * PICTURE, y, stored)
	image.fix_alpha_edges()
	image.generate_mipmaps()
	model.rig = {&"winged": false, &"folds_up": true, &"shoulder": Vector3(0.0011, 0.0066, -0.0015), &"wing_length": span, &"beats": 11.0, &"wing_rise": 0.28, &"breath": 0.0,
		&"wing_picture": ImageTexture.create_from_image(image), &"shadow_slimmer": 0.0}
	return model


static func _wing_color(place: Vector2, outline: Array, hind: bool, under: bool, paint: Callable) -> Color:
	var angle: float = rad_to_deg(place.angle())
	var r: float = place.length()
	var last: int = outline.size() - 1
	# Front and back edge are slightly bowed.
	var bow: float = 5.0 * sin(clampf(r * 1.1, 0.0, 1.0) * PI) * (1.0 if angle > outline[last / 2][0] else -0.4)
	var a: float = angle - bow
	if a < outline[0][0] - 3.0 or a > outline[last][0] + 3.0:
		return Color(0, 0, 0, 0)
	var i: int = 0
	while i < last - 1 and a > outline[i + 1][0]:
		i += 1
	var t: float = clampf((a - outline[i][0]) / (outline[i + 1][0] - outline[i][0]), 0.0, 1.0)
	var radius: float = cubic_interpolate(outline[i][1], outline[i + 1][1], outline[maxi(i - 1, 0)][1], outline[mini(i + 2, last)][1], t)
	var w: float = clampf((a - outline[0][0]) / (outline[last][0] - outline[0][0]), 0.0, 1.0)
	var u: float = r / radius
	var inside: float = minf((radius - r) * PICTURE, minf(a - outline[0][0], outline[last][0] - a) * PI / 180.0 * r * PICTURE + 1.0)
	var color: Color = paint.call(hind, under, u, w, place)
	# Veins that run from the root to the rim.
	var vein: float = absf(sin(w * PI * 7.0 + 0.3)) * r * 14.0
	color = color.lerp(color * 0.55, smoothstep(0.55, 0.1, vein) * 0.45 * smoothstep(0.15, 0.4, u))
	color.a = clampf(inside * 0.5 + 0.5, 0.0, 1.0)
	return color


static func _butterfly_mesh(span: float, fur: Color, simple: bool) -> ArrayMesh:
	var sketch := AnimalSketch.new()
	var skin := BodySkin.new()
	skin.rings = [[1.35, 0.50, 0.03, 0.03, 0.0], [1.05, 0.52, 0.10, 0.09, 0.0], [0.45, 0.56, 0.14, 0.12, 0.0], [0.15, 0.60, 0.11, 0.10, 0.0], [-0.20, 0.64, 0.20, 0.17, 0.0], [-0.50, 0.64, 0.17, 0.15, 0.0], [-0.70, 0.62, 0.12, 0.13, 0.0], [-0.88, 0.60, 0.06, 0.06, 0.0]]
	skin.draw(sketch, 1 if simple else 2, 5 if simple else 9, func(c: AnimalSketch.SkinPoint, _at: Vector3, ring: float, _angle: float) -> void:
		BirdPlan.paint(c, DARK.lerp(fur, 0.8 * smoothstep(2.6, 3.4, ring) * smoothstep(6.0, 5.2, ring)), DARK, 0.4, AnimalSketch.PLAIN, 0.1))
	for side: float in [-1.0, 1.0]:
		var root := Vector3(side * 0.0011, 0.0066, -0.0015)
		sketch.sheet(2 if simple else 5, 2 if simple else 5, false, func(c: AnimalSketch.SkinPoint, row: int, column: int) -> void:
			var s := Vector2(column, row) / (1.0 if simple else 4.0)
			c.at = root + Vector3(side * s.x * span * 1.04, 0.0, (s.y - 0.5) * span * 1.60)
			c.uv = s
			c.part = AnimalSketch.WING
			c.share = s.x
			c.thin = 0.9
			c.gloss = 0.12
			c.sheen = 0.0
			c.kind = 51, Vector3.UP)
		if simple:
			continue
		sketch.tube(PackedVector3Array([Vector3(side * 0.0006, 0.0066, -0.0082), Vector3(side * 0.0030, 0.0105, -0.0140), Vector3(side * 0.0058, 0.0125, -0.0195), Vector3(side * 0.0064, 0.0127, -0.0207)]),
				PackedFloat32Array([0.00016, 0.00013, 0.00015, 0.00042]), AnimalSketch.SPINE, PackedFloat32Array([0, 0, 0, 0]), _dark, 4, 1)
		for k: int in 3:
			var z: float = -0.0045 + k * 0.0022
			sketch.tube(PackedVector3Array([Vector3(side * 0.0010, 0.0050, z), Vector3(side * 0.0038, 0.0034, z + (k - 1) * 0.002), Vector3(side * 0.0050, 0.0, z + (k - 1) * 0.0045)]), PackedFloat32Array([0.0002, 0.00016, 0.0001]),
					AnimalSketch.SPINE, PackedFloat32Array([0, 0, 0]), _dark, 3, 1)
	return sketch.commit()


static func _dark(c: AnimalSketch.SkinPoint, _along: float, _angle: float) -> void:
	BirdPlan.paint(c, DARK, DARK, 0.0, AnimalSketch.PLAIN, 0.2)


static func _dot(place: Vector2, middle: Vector2, radius: float, soft: float = 0.25) -> float:
	return smoothstep(radius * (1.0 + soft), radius * (1.0 - soft), place.distance_to(middle))


static var _noise: FastNoiseLite = _make_noise()


static func _make_noise() -> FastNoiseLite:
	var made := FastNoiseLite.new()
	made.seed = 1478
	made.frequency = 0.2
	made.fractal_octaves = 3
	return made


## Speckled, for undersides: 0-1.
static func _speck(place: Vector2, fine: float) -> float:
	return clampf(0.5 + 0.9 * _noise.get_noise_2dv(place * fine), 0.0, 1.0)


const FORE_ROUND: Array = [[-14.0, 0.60], [-4.0, 0.70], [10.0, 0.76], [24.0, 0.87], [34.0, 0.99], [41.0, 1.0]]
const HIND_ROUND: Array = [[-88.0, 0.56], [-70.0, 0.68], [-48.0, 0.73], [-26.0, 0.72], [-6.0, 0.66], [10.0, 0.56]]


static func brimstone() -> AnimalModel:
	return _butterfly(0.030, [[-14.0, 0.62], [-4.0, 0.72], [10.0, 0.74], [24.0, 0.82], [34.0, 0.98], [40.0, 1.04]], [[-88.0, 0.58], [-68.0, 0.72], [-52.0, 0.84], [-36.0, 0.74], [-10.0, 0.68], [10.0, 0.58]],
			func(hind: bool, under: bool, u: float, _w: float, place: Vector2) -> Color:
				var color: Color = Color(0.56, 0.60, 0.17) if under else Color(0.86, 0.76, 0.035).lerp(Color(0.80, 0.78, 0.13), u if hind else 0.3 * u)
				color = color.lerp(Color(0.80, 0.26, 0.02), 0.9 * _dot(place, Vector2(0.36, -0.30) if hind else Vector2(0.50, 0.26), 0.030))
				return color.lerp(Color(0.40, 0.22, 0.05), 0.5 * smoothstep(0.965, 0.99, u)), Color(0.62, 0.60, 0.42))


static func orange_tip() -> AnimalModel:
	return _butterfly(0.023, FORE_ROUND, HIND_ROUND, func(hind: bool, under: bool, u: float, w: float, place: Vector2) -> Color:
		var white := Color(0.84, 0.84, 0.79)
		if hind:
			if not under:
				return white.lerp(Color(0.42, 0.46, 0.38), 0.18 * smoothstep(0.5, 0.7, _speck(place, 26.0)))
			# Marbled in moss green.
			return white.lerp(Color(0.30, 0.36, 0.10), 0.92 * smoothstep(0.44, 0.56, _speck(place, 24.0)))
		var color: Color = white.lerp(Color(0.24, 0.24, 0.22), smoothstep(0.22, 0.05, u) * 0.7)
		var line: float = place.x * 0.86 + place.y * 0.5
		color = color.lerp(Color(0.88, 0.27, 0.012), smoothstep(0.51, 0.55, line))
		color = color.lerp(Color(0.10, 0.09, 0.075) if not under else Color(0.52, 0.50, 0.36), smoothstep(0.90, 0.94, u + 0.12 * (w - 0.8)) * smoothstep(0.35, 0.6, w))
		return color.lerp(DARK, 0.9 * _dot(place, Vector2(0.48, 0.27), 0.030)), Color(0.40, 0.38, 0.30))


## Bark brown below, as many of its family are.
static func _bark(place: Vector2, u: float) -> Color:
	return Color(0.070, 0.050, 0.034).lerp(Color(0.21, 0.15, 0.085), smoothstep(0.48, 0.60, u + 0.05 * sin(place.x * 40.0)) * 0.7).lerp(DARK, 0.75 * smoothstep(0.5, 0.72, _speck(place * Vector2(1.0, 2.6), 60.0)))


static func tortoiseshell() -> AnimalModel:
	return _butterfly(0.025, [[-14.0, 0.62], [-4.0, 0.72], [8.0, 0.72], [22.0, 0.84], [31.0, 1.0], [40.0, 0.98]], [[-88.0, 0.56], [-70.0, 0.68], [-54.0, 0.78], [-36.0, 0.71], [-6.0, 0.66], [10.0, 0.56]],
			func(hind: bool, under: bool, u: float, w: float, place: Vector2) -> Color:
				if under:
					return _bark(place, u)
				var orange := Color(0.80, 0.195, 0.014)
				var yellow := Color(0.84, 0.52, 0.09)
				var color: Color = orange
				if hind:
					color = color.lerp(DARK, smoothstep(0.56, 0.48, u))
				else:
					# Black and yellow blocks along the front edge.
					if w > 0.60:
						color = yellow
						for block: float in [0.30, 0.56, 0.80]:
							color = color.lerp(DARK, smoothstep(0.085, 0.065, absf(u - block)))
					color = color.lerp(DARK, maxf(_dot(place, Vector2(0.46, 0.13), 0.035), _dot(place, Vector2(0.44, 0.02), 0.030)))
					color = color.lerp(DARK, _dot(place, Vector2(0.27, -0.01), 0.070))
					color = color.lerp(Color(0.86, 0.84, 0.78), _dot(place, Vector2(0.74, 0.50), 0.030))
				# Blue moons in the dark rim.
				color = color.lerp(DARK, smoothstep(0.855, 0.875, u))
				var moon: float = smoothstep(0.25, 0.55, sin(w * PI * 14.0)) * smoothstep(0.885, 0.90, u) * smoothstep(0.945, 0.93, u)
				color = color.lerp(Color(0.10, 0.33, 0.78), moon)
				return color.lerp(Color(0.30, 0.17, 0.08), smoothstep(0.965, 0.98, u)), Color(0.24, 0.13, 0.055))


static func peacock() -> AnimalModel:
	return _butterfly(0.029, [[-14.0, 0.62], [-4.0, 0.72], [8.0, 0.72], [22.0, 0.84], [31.0, 1.0], [40.0, 0.98]], [[-88.0, 0.58], [-70.0, 0.70], [-54.0, 0.80], [-36.0, 0.73], [-6.0, 0.67], [10.0, 0.56]],
			func(hind: bool, under: bool, u: float, w: float, place: Vector2) -> Color:
				if under:
					return _bark(place, u) * 0.55
				var russet := Color(0.42, 0.055, 0.014)
				var color: Color = russet.lerp(Color(0.13, 0.095, 0.070), smoothstep(0.86, 0.92, u))
				if hind:
					var eye := Vector2(0.49, -0.13)
					color = color.lerp(Color(0.13, 0.10, 0.075), smoothstep(0.40, 0.2, u))
					color = color.lerp(Color(0.56, 0.49, 0.38), _dot(place, eye, 0.150, 0.10))
					color = color.lerp(DARK, _dot(place, eye, 0.115, 0.10))
					color = color.lerp(Color(0.09, 0.26, 0.72), maxf(_dot(place, eye + Vector2(0.035, 0.02), 0.040), _dot(place, eye + Vector2(-0.035, -0.03), 0.036)))
				else:
					var eye := Vector2(0.70, 0.40)
					if w > 0.66:
						color = color.lerp(DARK, smoothstep(0.09, 0.07, absf(u - 0.38)))
						color = color.lerp(Color(0.80, 0.56, 0.20), smoothstep(0.075, 0.055, absf(u - 0.54)))
					color = color.lerp(DARK, _dot(place, eye + Vector2(-0.05, -0.02), 0.145, 0.10))
					color = color.lerp(Color(0.84, 0.62, 0.22), _dot(place, eye, 0.120, 0.10) - _dot(place, eye, 0.090, 0.10))
					color = color.lerp(Color(0.34, 0.045, 0.030), _dot(place, eye, 0.085, 0.15))
					color = color.lerp(Color(0.16, 0.34, 0.80), _dot(place, eye + Vector2(0.040, 0.0), 0.050))
					for k: int in 4:
						color = color.lerp(Color(0.70, 0.76, 0.86), _dot(place, eye + Vector2(0.055 - k * 0.010, 0.02 - k * 0.075), 0.016))
				return color, Color(0.20, 0.085, 0.035))


static func red_admiral() -> AnimalModel:
	return _butterfly(0.030, [[-14.0, 0.60], [-4.0, 0.70], [8.0, 0.71], [22.0, 0.84], [31.0, 0.99], [40.0, 0.98]], HIND_ROUND, func(hind: bool, under: bool, u: float, w: float, place: Vector2) -> Color:
		if under and hind:
			return _bark(place, u).lerp(Color(0.20, 0.17, 0.15), 0.35)
		var black := Color(0.024, 0.017, 0.014)
		var red := Color(0.78, 0.085, 0.012)
		var color: Color = black
		if hind:
			color = color.lerp(red, smoothstep(0.80, 0.83, u))
			color = color.lerp(black, smoothstep(0.55, 0.75, cos(w * PI * 12.0)) * smoothstep(0.84, 0.86, u) * smoothstep(0.95, 0.92, u))
		else:
			var line: float = place.y - (0.44 - 0.86 * (place.x - 0.28))
			color = color.lerp(red, smoothstep(0.062, 0.048, absf(line)))
			color = color.lerp(Color(0.84, 0.83, 0.80), maxf(_dot(place, Vector2(0.66, 0.49), 0.050), maxf(_dot(place, Vector2(0.80, 0.50), 0.024), maxf(_dot(place, Vector2(0.80, 0.41), 0.028), _dot(place, Vector2(0.78, 0.33), 0.020)))))
		return color.lerp(Color(0.55, 0.52, 0.47), 0.6 * smoothstep(0.975, 0.985, u)), Color(0.055, 0.038, 0.028))


static func blue() -> AnimalModel:
	return _butterfly(0.016, FORE_ROUND, HIND_ROUND, func(hind: bool, under: bool, u: float, w: float, place: Vector2) -> Color:
		if not under:
			var color: Color = Color(0.17, 0.27, 0.80).lerp(Color(0.30, 0.42, 0.86), u)
			return color.lerp(Color(0.05, 0.05, 0.09), smoothstep(0.935, 0.95, u)).lerp(Color(0.86, 0.86, 0.86), smoothstep(0.965, 0.975, u))
		var color := Color(0.44, 0.40, 0.33)
		var ring: float = smoothstep(0.5, 0.8, sin(w * PI * 12.0)) * smoothstep(0.075, 0.045, absf(u - (0.62 if hind else 0.66)))
		color = color.lerp(Color(0.84, 0.82, 0.78), ring).lerp(DARK, smoothstep(0.6, 0.9, ring))
		return color.lerp(Color(0.82, 0.33, 0.045), smoothstep(0.3, 0.6, sin(w * PI * 12.0)) * smoothstep(0.80, 0.83, u) * smoothstep(0.93, 0.90, u)), Color(0.36, 0.38, 0.48))


# --- Others ---------------------------------------------------------------------------

static func _model(draw: Callable, rig: Dictionary) -> AnimalModel:
	return SmallBeasts._simple(draw, rig)


static func _legs(sketch: AnimalSketch, high: float, wide: float, from: float, apart: float, thick: float, color: Color) -> void:
	for side: float in [-1.0, 1.0]:
		for k: int in 3:
			var z: float = from + k * apart
			sketch.tube(PackedVector3Array([Vector3(side * wide * 0.25, high, z), Vector3(side * wide * 0.72, high * 1.05, z + (k - 1) * apart * 0.7), Vector3(side * wide, 0.0, z + (k - 1) * apart * 1.5)]), PackedFloat32Array([thick, thick * 0.8, thick * 0.4]),
					AnimalSketch.SPINE, PackedFloat32Array([0, 0, 0]), func(c: AnimalSketch.SkinPoint, _along: float, _angle: float) -> void: BirdPlan.paint(c, color, color, 0.0, AnimalSketch.PLAIN, 0.3), 4, 2)


## Glassy wing. folded: angle to the body at rest, radians.
static func _glass_wing(sketch: AnimalSketch, side: float, root: Vector3, long: float, wide: float, forwards: float, folded: float, tint: Color) -> void:
	sketch.sheet(5, 7, false, func(c: AnimalSketch.SkinPoint, row: int, column: int) -> void:
		var s: float = column / 6.0
		var t: float = row / 4.0
		var half: float = wide * (0.25 + 0.75 * sin(clampf(s * 1.15, 0.0, 1.0) * PI * 0.55)) * sqrt(maxf(1.0 - pow(s, 6.0), 0.0))
		var flat := Vector2(s * long, (t - 0.35) * half)
		var turned: Vector2 = flat.rotated(-forwards)
		c.at = root + Vector3(side * turned.x, 0, turned.y)
		var resting: Vector2 = flat.rotated(folded)
		c.folded = root + Vector3(side * resting.x, 0.0006, resting.y)
		c.uv = Vector2(s, t)
		c.part = AnimalSketch.WING
		c.share = s
		c.thin = 0.9
		c.sheen = 0.0
		BirdPlan.paint(c, tint, DARK, 0.75, AnimalSketch.MEMBRANE, 0.75), Vector3.UP, Vector3.UP)


## Buff-tailed bumblebee queen, 22 mm.
static func bumblebee() -> AnimalModel:
	return _model(func(simple: bool) -> ArrayMesh:
		var sketch := AnimalSketch.new()
		var black := Color(0.020, 0.015, 0.012)
		var yellow := Color(0.80, 0.42, 0.020)
		var white := Color(0.80, 0.72, 0.56)
		var skin := BodySkin.new()
		skin.rings = [[1.10, 0.62, 0.10, 0.10, 0.0], [0.90, 0.68, 0.36, 0.38, 0.0], [0.50, 0.76, 0.54, 0.56, 0.0], [0.10, 0.80, 0.54, 0.56, 0.0], [-0.14, 0.82, 0.42, 0.44, 0.0], [-0.42, 0.86, 0.50, 0.52, 0.0], [-0.72, 0.82, 0.40, 0.42, 0.0], [-0.86, 0.74, 0.27, 0.29, 0.0], [-1.06, 0.62, 0.22, 0.24, 0.0], [-1.18, 0.48, 0.10, 0.12, 0.0]]
		skin.draw(sketch, 1 if simple else 3, 7 if simple else 16, func(c: AnimalSketch.SkinPoint, at: Vector3, _ring: float, _angle: float) -> void:
			var color: Color = black
			color = color.lerp(white, smoothstep(0.62, 0.72, at.z))
			color = color.lerp(yellow, smoothstep(0.14, 0.20, at.z) * smoothstep(0.44, 0.38, at.z))
			color = color.lerp(yellow, smoothstep(-0.50, -0.56, at.z) * smoothstep(-0.84, -0.76, at.z))
			BirdPlan.paint(c, color, color * 0.5, 0.5, AnimalSketch.FUR, 0.05))
		for side: float in [-1.0, 1.0]:
			_glass_wing(sketch, side, Vector3(side * 0.0026, 0.0128, -0.0042), 0.0165, 0.0062, 0.10, 1.18, Color(0.36, 0.33, 0.28))
			_glass_wing(sketch, side, Vector3(side * 0.0028, 0.0122, -0.0024), 0.0115, 0.0046, -0.35, 1.25, Color(0.36, 0.33, 0.28))
			if not simple:
				sketch.eye(Vector3(side * 0.0021, 0.0066, -0.0098), 0.0011, Vector3(side, 0.2, -0.4), 0.0, Color(0.03, 0.02, 0.02), 0.9, 0.0, 5, 8)
				sketch.tube(PackedVector3Array([Vector3(side * 0.0010, 0.0074, -0.0108), Vector3(side * 0.0024, 0.0090, -0.0136), Vector3(side * 0.0036, 0.0068, -0.0160)]), PackedFloat32Array([0.00022, 0.0002, 0.0002]), AnimalSketch.SPINE, PackedFloat32Array([0, 0, 0]), _dark, 4, 2)
		if not simple:
			_legs(sketch, 0.0050, 0.0088, -0.0060, 0.0034, 0.0005, black)
		return sketch.commit(), {&"winged": false, &"shoulder": Vector3(0.0026, 0.0128, -0.0042), &"beats": 23.0, &"wing_length": 0.017, &"wing_rise": 0.25, &"fur_long": 0.003, &"breath": 0.02, &"breaths": 2.0, &"shadow_slimmer": 0.0005})


## Large blue dragonfly: 7 cm long, 10 cm across.
static func dragonfly() -> AnimalModel:
	return _model(func(simple: bool) -> ArrayMesh:
		var sketch := AnimalSketch.new()
		var green := Color(0.27, 0.42, 0.07)
		var blue_color := Color(0.05, 0.27, 0.62)
		var skin := BodySkin.new()
		skin.rings = [[5.2, 1.0, 0.10, 0.12, 0.0], [5.0, 1.0, 0.19, 0.20, 0.0], [3.0, 1.0, 0.20, 0.20, 0.0], [1.0, 1.03, 0.19, 0.19, 0.0], [0.5, 1.06, 0.26, 0.26, 0.0], [0.1, 1.12, 0.46, 0.38, 0.0], [-0.6, 1.16, 0.52, 0.40, 0.0], [-1.0, 1.10, 0.30, 0.26, 0.0], [-1.2, 1.08, 0.34, 0.42, 0.0], [-1.6, 1.04, 0.26, 0.32, 0.0]]
		skin.draw(sketch, 1 if simple else 3, 6 if simple else 12, func(c: AnimalSketch.SkinPoint, at: Vector3, ring: float, angle: float) -> void:
			var spots: float = smoothstep(0.0, 0.4, sin(at.z * TAU / 0.62)) * smoothstep(0.25, 0.45, absf(angle - 0.0)) * smoothstep(2.6, 2.2, angle)
			var color: Color = DARK.lerp((green if angle < 1.0 else blue_color), spots) if ring < 4.0 else green.lerp(DARK, smoothstep(0.2, 0.6, sin(angle * 5.0 + at.z * 3.0)))
			if ring > 7.6:
				color = Color(0.13, 0.26, 0.24)
			BirdPlan.paint(c, color, color * 0.6, 0.2, AnimalSketch.PLAIN, 0.55))
		for side: float in [-1.0, 1.0]:
			# It never folds its wings.
			_glass_wing(sketch, side, Vector3(side * 0.0022, 0.0162, -0.0060), 0.050, 0.0118, 0.10, -0.06, Color(0.46, 0.47, 0.44))
			_glass_wing(sketch, side, Vector3(side * 0.0022, 0.0158, -0.0005), 0.047, 0.0160, -0.12, 0.14, Color(0.46, 0.47, 0.44))
		if not simple:
			_legs(sketch, 0.0070, 0.0085, -0.0095, 0.0024, 0.0004, DARK)
		return sketch.commit(), {&"winged": false, &"shoulder": Vector3(0.0022, 0.0160, -0.0035), &"beats": 27.0, &"wing_length": 0.052, &"wing_rise": 0.05, &"breath": 0.0, &"shadow_slimmer": 0.0004})


## Green grasshopper, 2.2 cm; sits in the grass and on the path.
static func grasshopper() -> AnimalModel:
	return _model(func(simple: bool) -> ArrayMesh:
		var sketch := AnimalSketch.new()
		var green := Color(0.23, 0.33, 0.055)
		var brown := Color(0.24, 0.155, 0.070)
		var skin := BodySkin.new()
		skin.rings = [[1.20, 0.52, 0.06, 0.06, 0.0], [0.95, 0.54, 0.15, 0.13, 0.0], [0.40, 0.56, 0.23, 0.18, 0.0], [-0.20, 0.58, 0.27, 0.22, 0.0], [-0.58, 0.62, 0.28, 0.21, 0.0], [-0.80, 0.62, 0.26, 0.19, 0.0], [-0.98, 0.52, 0.16, 0.14, 0.0], [-1.02, 0.42, 0.06, 0.08, 0.0]]
		skin.draw(sketch, 1 if simple else 3, 6 if simple else 12, func(c: AnimalSketch.SkinPoint, _at: Vector3, ring: float, angle: float) -> void:
			BirdPlan.paint(c, green.lerp(brown, smoothstep(0.75, 0.35, angle) * smoothstep(5.0, 3.0, ring)).lerp(green * 1.7, smoothstep(2.0, 2.6, angle)), brown, 0.35, AnimalSketch.PLAIN, 0.35))
		for side: float in [-1.0, 1.0]:
			# The big jumping leg.
			sketch.tube(PackedVector3Array([Vector3(side * 0.0020, 0.0052, -0.0010), Vector3(side * 0.0036, 0.0082, 0.0050), Vector3(side * 0.0040, 0.0112, 0.0112)]), PackedFloat32Array([0.0011, 0.0010, 0.0004]), AnimalSketch.SPINE, PackedFloat32Array([0, 0, 0]),
					func(c: AnimalSketch.SkinPoint, along: float, _angle: float) -> void: BirdPlan.paint(c, green.lerp(brown, 0.6 * absf(sin(along * 14.0))), brown, 0.2, AnimalSketch.PLAIN, 0.35), 4 if simple else 7, 3)
			sketch.tube(PackedVector3Array([Vector3(side * 0.0040, 0.0112, 0.0112), Vector3(side * 0.0044, 0.0056, 0.0086), Vector3(side * 0.0048, 0.0002, 0.0062)]), PackedFloat32Array([0.0004, 0.0003, 0.0003]), AnimalSketch.SPINE, PackedFloat32Array([0, 0, 0]),
					func(c: AnimalSketch.SkinPoint, _along: float, _angle: float) -> void: BirdPlan.paint(c, Color(0.40, 0.13, 0.05), brown, 0.2, AnimalSketch.PLAIN, 0.35), 4, 2)
			sketch.eye(Vector3(side * 0.0014, 0.0074, -0.0084), 0.0008, Vector3(side, 0.2, -0.2), 0.0, Color(0.10, 0.06, 0.03), 0.8, 0.0, 4, 6)
			if not simple:
				sketch.tube(PackedVector3Array([Vector3(side * 0.0006, 0.0080, -0.0090), Vector3(side * 0.0018, 0.0112, -0.0132), Vector3(side * 0.0030, 0.0122, -0.0172)]), PackedFloat32Array([0.0002, 0.00016, 0.0001]), AnimalSketch.SPINE, PackedFloat32Array([0, 0, 0]), _dark, 4, 1)
		if not simple:
			_legs(sketch, 0.0044, 0.0060, -0.0072, 0.0030, 0.00032, green)
		return sketch.commit(), {&"winged": false, &"breath": 0.05, &"breaths": 1.3, &"shadow_slimmer": 0.0004})


static func ladybird() -> AnimalModel:
	return _model(func(simple: bool) -> ArrayMesh:
		var sketch := AnimalSketch.new()
		var red := Color(0.70, 0.045, 0.012)
		var rows: int = 7 if simple else 16
		var columns: int = 10 if simple else 26
		sketch.sheet(rows, columns, true, func(c: AnimalSketch.SkinPoint, row: int, column: int) -> void:
			var a: float = PI * 0.56 * row / (rows - 1)
			var b: float = TAU * column / columns
			var out := Vector3(sin(a) * sin(b), cos(a), sin(a) * cos(b))
			c.at = Vector3(out.x * 0.0030, maxf(out.y, -0.1) * 0.0031 + 0.0010, out.z * 0.0036)
			c.uv = Vector2(b, a) * 0.002
			c.part = AnimalSketch.SPINE
			c.share = 0.0
			c.sheen = 0.0
			c.size = 0.001
			var place := Vector2(absf(c.at.x), c.at.z) * 1000.0
			var color: Color = red
			# Seven spots, the seam, and the black shield with white corners.
			for spot: Vector2 in [Vector2(0.0, -1.7), Vector2(1.55, -0.6), Vector2(0.95, 1.0), Vector2(2.25, 1.35)]:
				color = color.lerp(DARK, smoothstep(0.75, 0.55, place.distance_to(spot)))
			if place.y < -2.2:
				color = DARK.lerp(Color(0.80, 0.78, 0.70), smoothstep(0.65, 0.45, place.distance_to(Vector2(1.5, -2.65))))
			BirdPlan.paint(c, color.lerp(DARK, smoothstep(PI * 0.50, PI * 0.54, a)), color, 0.0, AnimalSketch.PLAIN, 0.85), Vector3.ZERO)
		if not simple:
			_legs(sketch, 0.0009, 0.0042, -0.0016, 0.0016, 0.0002, DARK)
		return sketch.commit(), {&"winged": false, &"breath": 0.0, &"shadow_slimmer": 0.0002})
