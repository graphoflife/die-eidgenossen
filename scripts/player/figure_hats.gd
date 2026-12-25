class_name FigureHats
extends RefCounted
## Everything worn on the head: hats, hoods, veils, kerchiefs.
## Shells follow the head: angle around (0 = back, PI = face) and height above
## the eyes in metres.

const EYES: float = 1.682
## Height above the eyes, half width, depth behind and in front of the widest head without hair.
const OUTLINE: Array[Vector4] = [Vector4(-0.150, 0.056, 0.070, 0.070), Vector4(-0.115, 0.060, 0.076, 0.060), Vector4(-0.080, 0.064, 0.086, 0.066), Vector4(-0.040, 0.071, 0.103, 0.080), Vector4(0.0, 0.0755, 0.117, 0.093), Vector4(0.038, 0.0820, 0.117, 0.0985),
	Vector4(0.070, 0.0790, 0.109, 0.093), Vector4(0.095, 0.0670, 0.094, 0.080), Vector4(0.112, 0.050, 0.070, 0.060), Vector4(CROWN, 0.0002, 0.0002, 0.0002)]
const CROWN: float = 0.1300

var look: FigureLook
var sketch: BodySketch


func _init(p_look: FigureLook, p_sketch: BodySketch) -> void:
	look = p_look
	sketch = p_sketch


func build() -> void:
	sketch.part = FigureRig.HEAD
	match look.headwear:
		FigureLook.Headwear.FELT_HAT:
			_felt_hat(0.088, 0.128, 1.0)
		FigureLook.Headwear.STRAW_HAT:
			_felt_hat(0.145, 0.080, 0.0)
		FigureLook.Headwear.CAP:
			_cap()
		FigureLook.Headwear.COIF:
			_shell(Vector3(0.062, -0.050, -0.088), 0.0125, look.second_color, 0.0010, BodySketch.Stuff.LINEN)
			for side: float in [-1.0, 1.0]:  # ribbons under the chin
				sketch.rope([Vector3(side * 0.077, EYES - 0.050, -0.008), Vector3(side * 0.068, EYES - 0.085, -0.020), Vector3(side * 0.036, EYES - 0.121, -0.052), Vector3(0, EYES - 0.126, -0.058)], [0.004, 0.004, 0.004, 0.004], 5, BodySketch.Stuff.LINEN, look.second_color, 0.5, 2)
		FigureLook.Headwear.VEIL:
			_veil()
		FigureLook.Headwear.KERCHIEF:
			_kerchief()
		FigureLook.Headwear.HOOD:
			_hood()
		FigureLook.Headwear.CHAPERON:
			_chaperon()
		FigureLook.Headwear.PEAKED_CAP:
			_low_cap()
			_peak()
		FigureLook.Headwear.KNIT_CAP:
			_knit_cap()
		FigureLook.Headwear.BOWLER:
			_felt_hat(0.040, 0.112, 0.0)
		FigureLook.Headwear.LADY_HAT:
			_felt_hat(0.052, 0.075, 0.25)
			_bow()
		FigureLook.Headwear.HEADSCARF:
			_headscarf()


## Half width, depth behind and depth in front at this height above the eyes.
static func _outline(up: float) -> Vector3:
	for i: int in OUTLINE.size() - 1:
		if up <= OUTLINE[i + 1].x:
			var t: float = clampf((up - OUTLINE[i].x) / (OUTLINE[i + 1].x - OUTLINE[i].x), 0.0, 1.0)
			var from: Vector4 = OUTLINE[i]
			if i == OUTLINE.size() - 2:  # round crown
				return Vector3(from.y, from.z, from.w) * sqrt(1.0 - t * t)
			var found: Vector4 = from.cubic_interpolate(OUTLINE[i + 1], OUTLINE[maxi(i - 1, 0)], OUTLINE[mini(i + 2, OUTLINE.size() - 1)], t)
			return Vector3(found.y, found.z, found.w)
	return Vector3(0.0002, 0.0002, 0.0002)


## Half depth on this side: behind or in front.
static func _depth(size: Vector3, z: float) -> float:
	return size.y if z > 0.0 else size.z


## Cloth over the head. lowest: height of its edge at the face, the sides and the back.
func _shell(lowest: Vector3, thick: float, color: Color, waves: float, stuff: int) -> void:
	var around: int = sketch.sides(48)
	var levels: int = maxi(int(20 * sketch.detail), 9)
	var rows: Array[PackedVector3Array] = []
	var tints: Array[PackedColorArray] = []
	for y: int in levels + 2:
		var row := PackedVector3Array()
		var shades := PackedColorArray()
		for i: int in around + 1:
			var a: float = TAU * (i % around) / around
			var front: float = -cos(a)
			var edge: float = lerpf(lowest.y, lowest.x, smoothstep(0.25, 0.75, front)) if front > 0.0 else lerpf(lowest.y, lowest.z, smoothstep(0.0, 0.9, -front))
			# The first row is the seam that is turned in.
			var t: float = maxf(float(y - 1) / levels, 0.0)
			var up: float = lerpf(edge, CROWN - 0.0001, pow(t, 0.85))
			var size: Vector3 = _outline(up)
			var wave: float = waves * (sin(a * 9.0 + up * 40.0) * 0.6 + sin(a * 5.0 - up * 70.0 + 1.0) * 0.4)
			var out: float = (thick + wave) * (0.35 if y == 0 else 1.0)
			var full: float = clampf(size.x / 0.05, 0.0, 1.0)
			row.append(Vector3(sin(a) * (size.x + out * full), EYES + up + out * (1.0 - full) + thick * full * smoothstep(0.02, 0.1, up) * 0.6, cos(a) * (_depth(size, cos(a)) + out * full) + 0.002))
			shades.append(color * (0.4 if y == 0 else clampf(1.0 + wave * 60.0, 0.6, 1.15)))
		rows.append(row)
		tints.append(shades)
	sketch.surface(rows, tints, stuff, true)


## Tall round crown and a soft brim: a peak shades the eyes, the back and the
## right side are turned up, where the feathers sit. Worn, dented, not quite round.
func _felt_hat(brim: float, crown: float, pinned: float) -> void:
	sketch.part = FigureRig.HAT
	var straw: bool = look.headwear == FigureLook.Headwear.STRAW_HAT
	var base := Vector3(0, 1.737, 0.002)
	const WIDE: float = 0.0875
	const DEEP: float = 0.1130
	var around: int = sketch.sides(64)
	# Share of the brim's width, height. First the underside, then the top.
	var outline: Array[Vector2] = [Vector2(-0.12, 0.010), Vector2(0.0, -0.002), Vector2(0.3, -0.003), Vector2(0.65, -0.003), Vector2(0.95, -0.002), Vector2(1.02, 0.001), Vector2(1.01, 0.005), Vector2(0.94, 0.006),
		Vector2(0.65, 0.005), Vector2(0.3, 0.006), Vector2(0.08, 0.009), Vector2(0.0, 0.022)]
	var rows: Array[PackedVector3Array] = []
	var tints: Array[PackedColorArray] = []
	var levels: int = maxi(int(12 * sketch.detail), 5)
	for k: int in outline.size() + levels:
		var row := PackedVector3Array()
		var shades := PackedColorArray()
		for i: int in around + 1:
			var a: float = TAU * (i % around) / around
			var out := Vector3(sin(a), 0, cos(a))
			var p: Vector3
			var tone: float = 1.0
			if k < outline.size():
				var t: float = outline[k].x
				# How far the brim stands up here, radians.
				var up: float = -0.10 + 0.07 * sin(a * 3.0 + 0.6) + 0.05 * sin(a * 5.0 + 2.0)
				up += pinned * (0.95 * smoothstep(0.15, 0.95, cos(a - 0.95)) + 0.34 * smoothstep(-0.3, 0.6, out.z))
				var long: float = brim * t * (1.0 + 0.03 * sin(a * 5.0) + 0.22 * maxf(-out.z, 0.0))
				var bent: float = up * lerpf(0.35, 1.0, maxf(t, 0.0))
				p = base + Vector3(out.x * WIDE, outline[k].y, out.z * DEEP) + out * long * cos(bent) + Vector3.UP * maxf(long, 0.0) * sin(bent)
				tone = 0.55 if k < 5 else 1.0
			else:
				var t: float = float(k - outline.size() + 1) / levels
				var r: float = pow(maxf(cos(t * PI * 0.5), 0.0), 0.52) if k < outline.size() + levels - 1 else 0.0
				# Leans back a little; pinched in front, a soft knock on the left.
				var knock: float = 0.013 * smoothstep(0.3, 0.8, t) * exp(-pow(angle_difference(a, -1.9) / 0.6, 2.0)) + 0.012 * smoothstep(0.35, 0.9, t) * exp(-pow(angle_difference(a, PI - 0.45) / 0.38, 2.0))
				knock += 0.004 * sin(a * 3.0 + t * 5.0) * sin(t * PI)
				p = base + Vector3(out.x * (WIDE - knock) * r, 0.022 + crown * sin(t * PI * 0.5) * (1.0 - 0.10 * (1.0 - r)) - knock * 0.7, out.z * (DEEP - knock) * r + 0.022 * t * t)
				tone = 1.0 - knock * 18.0
			row.append(p)
			shades.append(look.hat_color * tone)
		rows.append(row)
		tints.append(shades)
	sketch.surface(rows, tints, BodySketch.Stuff.WICKER if straw else BodySketch.Stuff.FELT, true)
	# Band around the crown.
	var band: Array[BodySketch.Ring] = []
	for p: Vector2 in [Vector2(0.014, 0.000), Vector2(0.016, 0.0035), Vector2(0.036, 0.0030), Vector2(0.038, -0.002)]:
		band.append(BodySketch.Ring.new(base + Vector3.UP * p.x, WIDE + p.y, DEEP + p.y, DEEP + p.y, look.leather * 1.5))
	sketch.loft(band, 40, BodySketch.Stuff.LEATHER)
	if look.feather:
		_feathers()


## Two long tail feathers that sweep back from the turned-up side.
func _feathers() -> void:
	sketch.part = FigureRig.FEATHER
	var root: Vector3 = FigureRig.JOINTS[FigureRig.FEATHER] + Vector3(-0.003, 0.0, 0.0)
	sketch.ball(root + Vector3(0.002, -0.004, -0.004), Vector3(0.007, 0.012, 0.012), 10, BodySketch.Stuff.METAL, Color(0.42, 0.33, 0.18))
	_feather(root, Vector3(0.050, 0.225, 0.270), 0.026, Color(0.62, 0.53, 0.37), Color(0.46, 0.13, 0.045))
	_feather(root + Vector3(0, -0.004, 0.010), Vector3(0.055, 0.130, 0.225), 0.018, Color(0.050, 0.075, 0.080), Color(0.035, 0.115, 0.105))


## A bent quill with a vane that stands up at both sides like a flat V.
func _feather(root: Vector3, reach: Vector3, wide: float, color: Color, tip: Color) -> void:
	const STEPS: int = 22
	var quill: Array[Vector3] = []
	var radii: Array[float] = []
	var rows: Array[PackedVector3Array] = []
	var tints: Array[PackedColorArray] = []
	for i: int in STEPS + 1:
		var t: float = float(i) / STEPS
		var p: Vector3 = root + Vector3(reach.x * sin(t * 1.7), reach.y * sin(t * 2.15), reach.z * pow(t, 1.35))
		var ahead: Vector3 = Vector3(reach.x * 1.7 * cos(t * 1.7), reach.y * 2.15 * cos(t * 2.15), reach.z * 1.35 * pow(t + 0.01, 0.35)).normalized()
		var side: Vector3 = ahead.cross(Vector3(0.80, 0.0, 0.60)).normalized()
		var up: Vector3 = side.cross(ahead)
		var open: float = wide * pow(sin(PI * clampf(t * 0.95 + 0.045, 0.0, 1.0)), 0.5) * smoothstep(0.04, 0.20, t)
		# Barbs stick together in groups; here and there a gap.
		var split: float = 1.0 - 0.16 * float(i % 5 == 3) - 0.08 * float(i % 3 == 1)
		var droop: Vector3 = ahead * 0.55 * open
		var c: Color = color.lerp(tip, smoothstep(0.62, 0.95, t))
		var row := PackedVector3Array()
		var shades := PackedColorArray()
		for u: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
			var half: float = open * (0.62 if u > 0.0 else 1.0) * split
			row.append(p + side * u * half + droop * absf(u) + up * 0.12 * half * u * u)
			shades.append(c * (1.08 - 0.25 * absf(u)))
		rows.append(row)
		tints.append(shades)
		if i % 2 == 0:
			quill.append(p)
			radii.append(0.0016 * (1.0 - 0.75 * t))
	sketch.surface(rows, tints, BodySketch.Stuff.HAIR, false)
	sketch.rope(quill, radii, 5, BodySketch.Stuff.HAIR, Color(0.62, 0.53, 0.38))


## Round felted wool cap with a turned-up edge.
func _cap() -> void:
	sketch.part = FigureRig.HAT
	var c: Color = look.hat_color
	var at: Vector3 = Vector3(0.003, 1.728, 0.004)
	var rings: Array[BodySketch.Ring] = []
	for p: Vector3 in [Vector3(0.010, 0.080, 0.5), Vector3(0.0, 0.092, 0.7), Vector3(0.010, 0.0985, 0.95), Vector3(0.032, 0.1005, 1.05), Vector3(0.044, 0.096, 0.95), Vector3(0.046, 0.0905, 0.65), Vector3(0.056, 0.0935, 0.95), Vector3(0.076, 0.092, 1.0), Vector3(0.093, 0.076, 1.0), Vector3(0.102, 0.045, 1.0), Vector3(0.104, 0.001, 1.0)]:
		rings.append(BodySketch.Ring.new(at + Vector3(0, p.x, p.x * 0.14), p.y, p.y * 1.16, p.y * 1.25, c * p.z, 0.0, Basis(Vector3.RIGHT, 0.07) * Basis(Vector3.BACK, 0.05)))
	sketch.creases = func(_p: Vector3, a: float, t: float) -> float: return 0.0022 * sin(a * 4.0 + t * 6.0) + 0.0018 * sin(a * 7.0 - t * 9.0)
	sketch.loft(rings, 36, BodySketch.Stuff.CLOTH, false, 2)
	sketch.creases = Callable()


## Linen around chin and neck, a second cloth over the head that falls on the shoulders.
func _veil() -> void:
	var linen: Color = look.second_color
	sketch.part = FigureRig.Part.NECKLINE
	sketch.fold_count = 8
	sketch.creases = func(p: Vector3, a: float, _t: float) -> float: return 0.0030 * sin(p.y * 210.0 + cos(a) * 5.0) * smoothstep(1.57, 1.54, p.y)
	sketch.loft([BodySketch.ring(1.450, 0.088, 0.034, 0.080, linen * 0.85, 0.006, 0.0, 0.008), BodySketch.ring(1.474, 0.090, 0.066, 0.090, linen * 0.95, 0.005, 0.0, 0.010), BodySketch.ring(1.510, 0.070, 0.068, 0.074, linen, 0.002, 0.0, 0.008),
			BodySketch.ring(1.548, 0.066, 0.080, 0.074, linen, 0.0, 0.0, -0.006), BodySketch.ring(1.558, 0.068, 0.092, 0.080, linen, 0.0, 0.0, -0.004), BodySketch.ring(1.570, 0.070, 0.090, 0.084, linen, 0.0, 0.0, -0.002)], 36, BodySketch.Stuff.LINEN, false, 2)
	sketch.creases = Callable()
	sketch.part = FigureRig.HEAD
	_shell(Vector3(0.045, -0.030, -0.040), 0.0145, linen, 0.0010, BodySketch.Stuff.LINEN)
	_fall(linen, -0.028, 0.155, 1.95, 0.0150)


## Cloth that hangs from a shell at the sides and the back, open in front.
func _fall(c: Color, from: float, long: float, open: float, thick: float) -> void:
	sketch.part = FigureRig.Part.NECKLINE
	var columns: int = sketch.sides(44)
	var steps: int = maxi(int(9 * sketch.detail), 4)
	var rows: Array[PackedVector3Array] = []
	var tints: Array[PackedColorArray] = []
	for y: int in steps + 1:
		var down: float = 1.0 - float(y) / steps
		var row := PackedVector3Array()
		var shades := PackedColorArray()
		for i: int in columns + 1:
			var a: float = lerpf(-open, open, float(i) / columns)
			var size: Vector3 = _outline(from)
			var fold: float = sin(a * 7.0 + 0.8) * 0.6 + sin(a * 11.0 + 2.0) * 0.4
			var out: float = thick + 0.028 * down * down + 0.011 * fold * down
			row.append(Vector3(sin(a) * (size.x + out), EYES + from - long * down * (0.88 + 0.12 * cos(a)) + 0.004, cos(a) * (_depth(size, cos(a)) + out * 0.8) + 0.002))
			shades.append(c * clampf(1.0 + fold * down * 0.28, 0.6, 1.15))
		rows.append(row)
		tints.append(shades)
	sketch.surface(rows, tints, BodySketch.Stuff.LINEN, false)


## Coloured cloth tied behind the head, hair shows at the forehead.
func _kerchief() -> void:
	var c: Color = look.second_color
	_shell(Vector3(0.076, -0.012, -0.070), 0.0145, c, 0.0014, BodySketch.Stuff.LINEN)
	var knot := Vector3(0, EYES - 0.062, 0.108)
	sketch.ball(knot, Vector3(0.020, 0.015, 0.013), 10, BodySketch.Stuff.LINEN, c)
	for side: float in [-1.0, 1.0]:
		sketch.rope([knot, knot + Vector3(side * 0.024, -0.030, 0.012), knot + Vector3(side * 0.034, -0.075, 0.008), knot + Vector3(side * 0.030, -0.120, 0.002)], [0.007, 0.018, 0.024, 0.012], 8, BodySketch.Stuff.LINEN, c * 0.92, 0.22, 2)


## Hood with a shoulder collar and a long tail, pulled over the head.
func _hood() -> void:
	var c: Color = look.hat_color
	_shell(Vector3(0.058, -0.105, -0.105), 0.0200, c, 0.0022, BodySketch.Stuff.CLOTH)
	sketch.rope([Vector3(0, EYES + 0.085, 0.070), Vector3(0, EYES + 0.062, 0.118), Vector3(0.008, EYES - 0.010, 0.142), Vector3(0.016, EYES - 0.110, 0.140), Vector3(0.012, EYES - 0.200, 0.138)], [0.044, 0.030, 0.021, 0.017, 0.011], 12, BodySketch.Stuff.CLOTH, c * 0.95, 1.0, 3)
	shoulder_collar(c)


## The part of a hood that lies on the shoulders.
func shoulder_collar(c: Color) -> void:
	sketch.part = FigureRig.Part.TORSO
	sketch.fold_count = 11
	var w: float = lerpf(1.0, look.stoutness, 0.7)
	sketch.creases = func(p: Vector3, a: float, _t: float) -> float: return 0.0045 * sin(p.y * 130.0 + cos(a) * 7.0) * smoothstep(1.40, 1.46, p.y) * smoothstep(1.57, 1.52, p.y)
	sketch.loft([BodySketch.ring(1.290, 0.255 * w, 0.160 * w, 0.170 * w, c * 0.4, 0.014, 0.0, 0.010), BodySketch.ring(1.286, 0.264 * w, 0.168 * w, 0.178 * w, c * 0.85, 0.015, 0.0, 0.010), BodySketch.ring(1.340, 0.262 * w, 0.156 * w, 0.170 * w, c, 0.012, 0.0, 0.010),
			BodySketch.ring(1.400, 0.258 * w, 0.142 * w, 0.162 * w, c, 0.007, 0.0, 0.012), BodySketch.ring(1.452, 0.212 * w, 0.120 * w, 0.140 * w, c, 0.004, 0.0, 0.014), BodySketch.ring(1.492, 0.122, 0.096, 0.112, c, 0.002, 0.0, 0.012)], 48, BodySketch.Stuff.CLOTH, false, 2)
	sketch.part = FigureRig.Part.NECKLINE
	sketch.loft([BodySketch.ring(1.488, 0.124, 0.098, 0.114, c, 0.002, 0.0, 0.012), BodySketch.ring(1.530, 0.090, 0.094, 0.094, c, 0.0, 0.0, 0.002), BodySketch.ring(1.546, 0.084, 0.110, 0.090, c * 0.95, 0.0, 0.0, -0.002), BodySketch.ring(1.560, 0.086, 0.102, 0.096, c * 0.7, 0.0, 0.0, 0.0)], 32, BodySketch.Stuff.CLOTH, false, 2)
	sketch.creases = Callable()


## Padded roll with cloth falling to one shoulder, for the well-to-do.
func _chaperon() -> void:
	sketch.part = FigureRig.HAT
	var c: Color = look.hat_color
	var ring: Array[Vector3] = []
	var radii: Array[float] = []
	for i: int in 17:
		var a: float = TAU * i / 16.0
		ring.append(Vector3(sin(a) * 0.096, 1.742 - cos(a) * 0.012, cos(a) * 0.115))
		radii.append(0.026 + 0.002 * sin(a * 5.0))
	sketch.creases = func(p: Vector3, a: float, _t: float) -> float: return 0.0022 * sin(atan2(p.x, p.z) * 14.0 + a * 2.0)
	sketch.rope(ring, radii, 12, BodySketch.Stuff.CLOTH, c, 1.0, 2)
	sketch.creases = func(_p: Vector3, a: float, t: float) -> float: return 0.004 * sin(a * 6.0 + t * 7.0)
	var at := Vector3(0, 1.742, 0.002)
	var crown: Array[BodySketch.Ring] = []
	for p: Vector2 in [Vector2(0.0, 0.090), Vector2(0.035, 0.090), Vector2(0.062, 0.070), Vector2(0.074, 0.035), Vector2(0.077, 0.001)]:
		crown.append(BodySketch.Ring.new(at + Vector3.UP * p.x, p.y, p.y * 1.14, p.y * 1.25, c))
	sketch.loft(crown, 24, BodySketch.Stuff.CLOTH, false, 2)
	sketch.rope([Vector3(-0.075, 1.775, 0.03), Vector3(-0.128, 1.755, 0.045), Vector3(-0.142, 1.65, 0.050), Vector3(-0.140, 1.53, 0.048), Vector3(-0.150, 1.42, 0.045)], [0.026, 0.040, 0.046, 0.044, 0.034], 14, BodySketch.Stuff.CLOTH, c * 0.95, 0.35, 3)
	sketch.creases = Callable()


## Low cloth cap: a stiff band, a soft flat top that hangs a little over it.
func _low_cap() -> void:
	sketch.part = FigureRig.HAT
	var rings: Array[BodySketch.Ring] = []
	for p: Vector3 in [Vector3(0.000, 0.078, 0.5), Vector3(-0.002, 0.0885, 0.8), Vector3(0.026, 0.0880, 0.95), Vector3(0.031, 0.0905, 0.8), Vector3(0.046, 0.1010, 1.05), Vector3(0.060, 0.0960, 1.1), Vector3(0.072, 0.0720, 1.05), Vector3(0.078, 0.036, 1.0), Vector3(0.079, 0.001, 1.0)]:
		rings.append(BodySketch.Ring.new(Vector3(0, 1.733 + p.x, 0.003 + p.x * 0.10), p.y, p.y * 1.24, p.y * 1.27, look.hat_color * p.z, 0.0, Basis(Vector3.RIGHT, 0.05)))
	sketch.creases = func(_p: Vector3, a: float, t: float) -> float: return 0.0022 * sin(a * 5.0 + t * 6.0) * smoothstep(0.35, 0.6, t)
	sketch.loft(rings, 36, BodySketch.Stuff.CLOTH, false, 2)
	sketch.creases = Callable()


## Shiny leather over the eyes.
func _peak() -> void:
	sketch.part = FigureRig.HAT
	var rows: Array[PackedVector3Array] = []
	var tints: Array[PackedColorArray] = []
	var columns: int = sketch.sides(26)
	for p: Vector3 in [Vector3(-0.004, 0.0, 0.5), Vector3(0.026, -0.006, 1.0), Vector3(0.050, -0.016, 1.0), Vector3(0.050, -0.012, 1.3), Vector3(0.026, -0.001, 1.2), Vector3(-0.004, 0.006, 1.0)]:
		var row := PackedVector3Array()
		var shades := PackedColorArray()
		for i: int in columns + 1:
			var a: float = lerpf(-1.05, 1.05, float(i) / columns)
			var out: float = p.x * sqrt(maxf(cos(a * 1.45), 0.0))
			row.append(Vector3(-sin(a) * (0.093 + out * 0.5), 1.732 + p.y * cos(a) - 0.004 * cos(a), -cos(a) * (0.114 + out)))
			shades.append(Color(0.030, 0.026, 0.024) * p.z)
		rows.append(row)
		tints.append(shades)
	sketch.surface(rows, tints, BodySketch.Stuff.LEATHER, false)


## Knitted wool cap with a turned-up edge and a small tuft.
func _knit_cap() -> void:
	var c: Color = look.hat_color
	_shell(Vector3(0.056, 0.030, 0.008), 0.0150, c, 0.0012, BodySketch.Stuff.KNIT)
	sketch.part = FigureRig.HEAD
	var band: Array[BodySketch.Ring] = []
	for p: Vector3 in [Vector3(0.022, 0.012, 0.6), Vector3(0.022, 0.0200, 1.0), Vector3(0.046, 0.0215, 1.0), Vector3(0.070, 0.0200, 1.0), Vector3(0.072, 0.012, 0.6)]:
		var size: Vector3 = _outline(p.x)
		band.append(BodySketch.Ring.new(Vector3(0, EYES + p.x - 0.004, 0.002), size.x + p.y, size.z + p.y, size.y + p.y, look.trim_color * p.z, 0.0, Basis(Vector3.RIGHT, 0.17)))
	sketch.loft(band, 40, BodySketch.Stuff.KNIT, false, 2)
	sketch.ball(Vector3(0, EYES + CROWN + 0.022, 0.006), Vector3(0.019, 0.017, 0.019), 10, BodySketch.Stuff.FUR, look.trim_color)


## Ribbon and bow at the left of a small hat.
func _bow() -> void:
	sketch.part = FigureRig.HAT
	var at := Vector3(-0.080, 1.768, -0.052)
	for way: Vector3 in [Vector3(0.010, 0.040, -0.026), Vector3(-0.014, 0.034, 0.026), Vector3(-0.008, 0.012, -0.036)]:
		sketch.rope([at, at + way * 0.6 + Vector3(-0.012, 0.0, 0.0), at + way], [0.006, 0.017, 0.012], 8, BodySketch.Stuff.LINEN, look.trim_color, 0.35, 2)
	sketch.ball(at, Vector3(0.009, 0.010, 0.010), 8, BodySketch.Stuff.LINEN, look.trim_color * 0.8)


## Wool cloth over the head, tied under the chin, a corner falls on the back.
func _headscarf() -> void:
	var c: Color = look.hat_color
	sketch.part = FigureRig.HEAD
	_shell(Vector3(0.066, -0.098, -0.098), 0.0145, c, 0.0016, BodySketch.Stuff.CLOTH)
	for side: float in [-1.0, 1.0]:
		sketch.rope([Vector3(side * 0.075, EYES - 0.070, -0.010), Vector3(side * 0.066, EYES - 0.104, -0.026), Vector3(side * 0.034, EYES - 0.131, -0.056), Vector3(0, EYES - 0.137, -0.066)], [0.016, 0.018, 0.014, 0.010], 8, BodySketch.Stuff.CLOTH, c, 0.4, 3)
		sketch.rope([Vector3(0, EYES - 0.137, -0.070), Vector3(side * 0.022, EYES - 0.158, -0.080), Vector3(side * 0.032, EYES - 0.190, -0.084)], [0.009, 0.015, 0.005], 8, BodySketch.Stuff.CLOTH, c * 0.95, 0.3, 2)
	sketch.ball(Vector3(0, EYES - 0.137, -0.070), Vector3(0.012, 0.010, 0.009), 8, BodySketch.Stuff.CLOTH, c * 0.9)
	_fall(c, -0.090, 0.110, 1.7, 0.0145)
