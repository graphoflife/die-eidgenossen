class_name FigureHats
extends RefCounted
## Everything worn on the head: hats, hoods, veils, kerchiefs.
## Shells follow the head: angle around (0 = back, PI = face) and height above
## the eyes in metres.

const EYES: float = 1.682
## Height above the eyes, half width, depth behind and in front of the widest head without hair.
const OUTLINE: Array[Vector4] = [Vector4(-0.150, 0.056, 0.070, 0.070), Vector4(-0.115, 0.060, 0.076, 0.060), Vector4(-0.080, 0.064, 0.092, 0.066), Vector4(-0.040, 0.071, 0.109, 0.080), Vector4(0.0, 0.0755, 0.117, 0.093), Vector4(0.038, 0.0820, 0.117, 0.0985),
	Vector4(0.070, 0.0790, 0.117, 0.093), Vector4(0.095, 0.0670, 0.104, 0.080), Vector4(0.112, 0.050, 0.079, 0.060), Vector4(CROWN, 0.0002, 0.0002, 0.0002)]
const CROWN: float = 0.1300
## Knots, ribbons and edges are this much darker than the cloth.
const DEEP: float = 0.80
## How far a veil falls in beside the jaw, metres.
const JAW: float = 0.026
## The same at its front edge, as a multiple: the hand at the bow lies there.
const AT_CHEEK: float = 1.7
## Half thickness of the padded roll of a rich lady.
const ROLL: float = 0.028

var look: FigureLook
var sketch: BodySketch


func _init(p_look: FigureLook, p_sketch: BodySketch) -> void:
	look = p_look
	sketch = p_sketch


func build() -> void:
	sketch.part = FigureRig.HEAD
	match look.headwear:
		FigureLook.Headwear.FELT_HAT:
			_brimmed_hat(0.119, 0.143, 1.0)
		FigureLook.Headwear.STRAW_HAT:
			_brimmed_hat(0.160, 0.092, 0.0)
		FigureLook.Headwear.CAP:
			_cap()
		FigureLook.Headwear.COIF:
			_coif()
		FigureLook.Headwear.VEIL:
			_veil()
		FigureLook.Headwear.KERCHIEF:
			_kerchief()
		FigureLook.Headwear.HOOD:
			_hood()
		FigureLook.Headwear.CHAPERON:
			_chaperon()
		FigureLook.Headwear.BALL_CAP:
			_ball_cap()
			_peak(0.074, look.hat_color, BodySketch.Stuff.CLOTH, 0.030)
		FigureLook.Headwear.SKI_HELMET:
			SkiOutfit.draw_helmet(sketch, look.hat_color, look.trim_color)
		FigureLook.Headwear.IRON_HAT:
			_iron_hat()
		FigureLook.Headwear.FLAT_HAT:
			_flat_hat()
		FigureLook.Headwear.ROLL_VEIL:
			_roll_veil()
		FigureLook.Headwear.PEAKED_CAP:
			_low_cap()
			_peak()
		FigureLook.Headwear.KNIT_CAP:
			_knit_cap()
		FigureLook.Headwear.BOWLER:
			_brimmed_hat(0.052, 0.122, 0.0)
		FigureLook.Headwear.LADY_HAT:
			_brimmed_hat(0.070, 0.088, 0.25)
			_bow()
		FigureLook.Headwear.HEADSCARF:
			_headscarf()
		FigureLook.Headwear.RAIN_HAT:
			_rain_hat()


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
## bag: how far it stands off the back of the head, metres.
func _shell(lowest: Vector3, thick: float, color: Color, stuff: int, bag: float = 0.0) -> void:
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
			var out: float = thick * (0.35 if y == 0 else 1.0)
			var full: float = clampf(size.x / 0.05, 0.0, 1.0)
			row.append(Vector3(sin(a) * (size.x + out * full), EYES + up + out * (1.0 - full) + thick * full * smoothstep(0.02, 0.1, up) * 0.6, cos(a) * (_depth(size, cos(a)) + out * full) + 0.002 + bag * pow(maxf(cos(a), 0.0), 1.5) * smoothstep(-0.066, -0.010, up) * full))
			shades.append(color * (0.4 if y == 0 else 1.0))
		rows.append(row)
		tints.append(shades)
	sketch.surface(rows, tints, stuff, true)


## A round crown with a broad band and an even brim. pinned: how far it is turned up at the
## right side, where the feather sits.
func _brimmed_hat(brim: float, crown: float, pinned: float) -> void:
	const WIDE := Vector2(0.0875, 0.1130)
	const BAND: float = 0.040
	sketch.part = FigureRig.HAT
	var straw: bool = look.headwear == FigureLook.Headwear.STRAW_HAT
	var base := Vector3(0, 1.737, 0.002)
	var around: int = sketch.sides(48)
	# Share of the brim, height, height over the brim as a share of the crown. First the underside.
	var line: Array[Vector3] = [Vector3(-0.12, 0.010, 0), Vector3(0, -0.003, 0), Vector3(0.5, -0.004, 0), Vector3(1.0, -0.003, 0), Vector3(1.04, 0.003, 0), Vector3(1.0, 0.008, 0), Vector3(0.5, 0.008, 0), Vector3(0.05, 0.010, 0)]
	for t: float in [0.10, 0.30, 0.50, 0.68, 0.82, 0.92, 0.98, 1.0]:
		line.append(Vector3(0, 0.010, t))
	var rows: Array[PackedVector3Array] = []
	var tints: Array[PackedColorArray] = []
	for k: int in line.size():
		var p: Vector3 = line[k]
		var narrow: float = pow(maxf(1.0 - pow(p.z, 2.6), 0.0), 0.5)
		var far: float = brim * p.x
		var row := PackedVector3Array()
		var shades := PackedColorArray()
		for i: int in around + 1:
			var a: float = TAU * (i % around) / around
			var out := Vector3(sin(a), 0, cos(a))
			var up: float = pinned * 0.75 * smoothstep(0.1, 1.0, cos(a - 0.95)) - 0.06
			row.append(base + Vector3(out.x * WIDE.x * narrow, p.y + crown * p.z, out.z * WIDE.y * narrow + 0.015 * p.z) + out * far * cos(up) + Vector3.UP * maxf(far, 0.0) * sin(up))
			shades.append(look.hat_color * (0.6 if k < 4 else 1.25))
		rows.append(row)
		tints.append(shades)
	sketch.surface(rows, tints, BodySketch.Stuff.WICKER if straw else BodySketch.Stuff.FELT, true)
	var band: Array[BodySketch.Ring] = []
	var ribbon: Color = look.trim_color if look.is_late() else look.cloak_color if look.has_cloak and look.fine else look.second_color
	for p: Vector2 in [Vector2(0.008, 0.0), Vector2(0.010, 0.006), Vector2(0.010 + BAND, 0.005), Vector2(0.012 + BAND, -0.003)]:
		band.append(BodySketch.Ring.new(base + Vector3.UP * p.x, WIDE.x + p.y, WIDE.y + p.y, WIDE.y + p.y, ribbon))
	sketch.loft(band, 36, BodySketch.Stuff.CLOTH)
	if look.feather:
		_build_feather()


## One large tail feather that sweeps back from the turned-up side.
func _build_feather() -> void:
	const QUILL := Color(0.46, 0.40, 0.29)
	sketch.part = FigureRig.FEATHER
	_feather(FigureRig.JOINTS[FigureRig.FEATHER] + Vector3(-0.003, 0.0, 0.0), Vector3(0.050, 0.225, 0.270), 0.050, QUILL)


## A bent quill with a vane that stands up at both sides like a flat V.
func _feather(root: Vector3, reach: Vector3, wide: float, color: Color) -> void:
	const STEPS: int = 14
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
		var droop: Vector3 = ahead * 0.55 * open
		var row := PackedVector3Array()
		var shades := PackedColorArray()
		for u: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
			var half: float = open * (0.62 if u > 0.0 else 1.0)
			row.append(p + side * u * half + droop * absf(u) + up * 0.12 * half * u * u)
			shades.append(color * (1.08 - 0.25 * absf(u)))
		rows.append(row)
		tints.append(shades)
		if i % 2 == 0:
			quill.append(p)
			radii.append(0.0040 * (1.0 - 0.75 * t))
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
	sketch.loft(rings, 36, BodySketch.Stuff.CLOTH, false, 2)


## Linen around chin and neck, a second cloth over the head that falls on the shoulders in one piece.
func _veil() -> void:
	var linen: Color = look.second_color
	sketch.part = FigureRig.Part.NECKLINE
	sketch.loft([BodySketch.ring(1.450, 0.088, 0.034, 0.080, linen * 0.85, 0.0, 0.0, 0.008), BodySketch.ring(1.474, 0.090, 0.066, 0.090, linen * 0.95, 0.0, 0.0, 0.010), BodySketch.ring(1.510, 0.070, 0.068, 0.074, linen, 0.0, 0.0, 0.008),
			BodySketch.ring(1.548, 0.066, 0.080, 0.074, linen, 0.0, 0.0, -0.006), BodySketch.ring(1.558, 0.068, 0.092, 0.080, linen, 0.0, 0.0, -0.004), BodySketch.ring(1.570, 0.070, 0.090, 0.084, linen, 0.0, 0.0, -0.002)], 36, BodySketch.Stuff.LINEN, false, 2)
	_drape(linen, Vector3(0.050, -0.235, -0.300), 0.0145, 0.085, BodySketch.Stuff.LINEN, Vector2(0.20, 0.52), JAW)


## A soft cloth over the head that hangs down from its widest place and falls into a few broad
## folds. lowest: its edge at the forehead, beside the neck and in the middle of the back.
## flare: how much wider it is at the hem. opening: where the edge climbs from the side to the
## forehead, as cos of the angle from the face.
## tuck: how far it falls in beside the jaw.
func _drape(color: Color, lowest: Vector3, thick: float, flare: float, stuff: int = BodySketch.Stuff.LINEN, opening := Vector2(0.20, 0.52), tuck: float = 0.0) -> void:
	const WIDEST: float = 0.034
	sketch.part = FigureRig.Part.NECKLINE
	var around: int = sketch.sides(56)
	var levels: int = maxi(int(26 * sketch.detail), 12)
	var rows: Array[PackedVector3Array] = []
	var tints: Array[PackedColorArray] = []
	for y: int in levels + 1:
		var row := PackedVector3Array()
		var shades := PackedColorArray()
		for i: int in around + 1:
			var a: float = TAU * (i % around) / around
			var front: float = -cos(a)
			var side: float = lerpf(lowest.y, lowest.z, smoothstep(0.35, 1.0, -front))
			var edge: float = lerpf(side, lowest.x, smoothstep(opening.x, opening.y, front))
			var up: float = lerpf(edge, CROWN - 0.0001, pow(float(y) / levels, 0.85))
			var size: Vector3 = _outline(maxf(up, WIDEST))
			var full: float = clampf(size.x / 0.05, 0.0, 1.0)
			var down: float = clampf((WIDEST - up) / (WIDEST - lowest.z), 0.0, 1.0)
			var fold: float = 0.011 * smoothstep(0.10, 0.60, down) * cos(a * 7.0)
			var out: float = thick * full + flare * down * down + fold
			# Down the back it lies closer to the nape first, then on the shoulders.
			var nape: float = 0.4 * minf(flare, 0.040) * sin(PI * clampf(down * 1.4, 0.0, 1.0)) * maxf(cos(a), 0.0)
			var ahead: float = smoothstep(-0.15, 0.25, front)
			# Beside the jaw it falls in towards the neck: room for a hand at the cheek, with the bow.
			var jaw: float = tuck * sin(PI * clampf(down * lerpf(1.5, 1.25, ahead), 0.0, 1.0)) * lerpf(1.0, AT_CHEEK, ahead)
			row.append(Vector3(sin(a) * (size.x + out - jaw), EYES + up + thick * (1.0 - full), cos(a) * (_depth(size, cos(a)) + out * 0.80 - nape) + 0.002))
			shades.append(color * clampf(1.0 + fold * 14.0, 0.8, 1.1))
		rows.append(row)
		tints.append(shades)
	sketch.surface(rows, tints, stuff, true)


## Coloured cloth tied at the nape: its corner and two broad ends hang down, hair shows at the forehead.
func _kerchief() -> void:
	var c: Color = look.hat_color
	_drape(c, Vector3(0.078, -0.052, -0.150), 0.0165, 0.0, BodySketch.Stuff.LINEN, Vector2(-0.45, 0.62))
	sketch.part = FigureRig.Part.NECKLINE
	var knot := Vector3(0, EYES - 0.066, 0.139)
	sketch.ball(knot, Vector3(0.022, 0.017, 0.015), 10, BodySketch.Stuff.LINEN, c * DEEP)
	for side: float in [-1.0, 1.0]:
		sketch.rope([Vector3(side * 0.086, EYES - 0.050, 0.068), Vector3(side * 0.070, EYES - 0.052, 0.104), knot], [0.001, 0.012, 0.011], 8, BodySketch.Stuff.LINEN, c * DEEP, 0.5, 2)
		sketch.rope([knot, knot + Vector3(side * 0.030, -0.028, 0.010), knot + Vector3(side * 0.050, -0.080, 0.006), knot + Vector3(side * 0.052, -0.135, 0.0)], [0.008, 0.021, 0.029, 0.016], 8, BodySketch.Stuff.LINEN, c * DEEP, 0.22, 2)


## Hood with a shoulder collar and a long tail, pulled over the head.
func _hood() -> void:
	var c: Color = look.hat_color
	_shell(Vector3(0.058, -0.105, -0.105), 0.0200, c, BodySketch.Stuff.CLOTH)
	sketch.rope([Vector3(0, EYES + 0.085, 0.070), Vector3(0, EYES + 0.062, 0.118), Vector3(0.008, EYES - 0.010, 0.142), Vector3(0.016, EYES - 0.110, 0.140), Vector3(0.012, EYES - 0.200, 0.138)], [0.044, 0.030, 0.021, 0.017, 0.011], 12, BodySketch.Stuff.CLOTH, c * 0.95, 1.0, 3)
	shoulder_collar(c)


## The part of a hood that lies on the shoulders.
func shoulder_collar(c: Color) -> void:
	sketch.part = FigureRig.Part.TORSO
	var w: float = lerpf(1.0, look.stoutness, 0.7)
	var edge: Color = c * FigureClothes.DARKER
	sketch.loft([BodySketch.ring(1.290, 0.232 * w, 0.160 * w, 0.170 * w, c * 0.4, 0.0, 0.0, 0.010), BodySketch.ring(1.278, 0.246 * w, 0.174 * w, 0.184 * w, edge, 0.0, 0.0, 0.010), BodySketch.ring(1.330, 0.243 * w, 0.164 * w, 0.177 * w, edge, 0.0, 0.0, 0.010), BodySketch.ring(1.331, 0.238 * w, 0.159 * w, 0.172 * w, c, 0.0, 0.0, 0.010),
			BodySketch.ring(1.400, 0.218 * w, 0.142 * w, 0.162 * w, c, 0.0, 0.0, 0.012), BodySketch.ring(1.452, 0.158 * w, 0.120 * w, 0.140 * w, c, 0.0, 0.0, 0.014), BodySketch.ring(1.492, 0.122, 0.096, 0.112, c, 0.0, 0.0, 0.012), BodySketch.ring(1.508, 0.086, 0.076, 0.086, c, 0.0, 0.0, 0.012)], 40, BodySketch.Stuff.CLOTH)
	sketch.part = FigureRig.Part.NECKLINE
	sketch.loft([BodySketch.ring(1.480, 0.094, 0.082, 0.094, c, 0.0, 0.0, 0.012), BodySketch.ring(1.500, 0.092, 0.088, 0.094, c, 0.0, 0.0, 0.008), BodySketch.ring(1.530, 0.090, 0.094, 0.094, c, 0.0, 0.0, 0.002), BodySketch.ring(1.546, 0.084, 0.106, 0.092, c * 0.95, 0.0, 0.0, -0.002), BodySketch.ring(1.585, 0.086, 0.088, 0.098, c * 0.7, 0.0, 0.0, 0.0)], 32, BodySketch.Stuff.CLOTH, false, 2)


## Padded roll with cloth falling to one shoulder, for the well-to-do.
func _chaperon() -> void:
	sketch.part = FigureRig.HAT
	var c: Color = look.hat_color
	var ring: Array[Vector3] = []
	var radii: Array[float] = []
	for i: int in 17:
		var a: float = TAU * i / 16.0
		ring.append(Vector3(sin(a) * 0.096, 1.742 - cos(a) * 0.012, cos(a) * 0.115))
		radii.append(0.030)
	sketch.rope(ring, radii, 12, BodySketch.Stuff.CLOTH, c, 1.0, 2)
	var at := Vector3(0, 1.742, 0.002)
	var crown: Array[BodySketch.Ring] = []
	for p: Vector2 in [Vector2(0.0, 0.090), Vector2(0.035, 0.090), Vector2(0.062, 0.070), Vector2(0.074, 0.035), Vector2(0.077, 0.001)]:
		crown.append(BodySketch.Ring.new(at + Vector3.UP * p.x, p.y, p.y * 1.14, p.y * 1.25, c))
	sketch.loft(crown, 24, BodySketch.Stuff.CLOTH, false, 2)
	sketch.rope([Vector3(-0.075, 1.775, 0.03), Vector3(-0.128, 1.755, 0.045), Vector3(-0.142, 1.65, 0.050), Vector3(-0.140, 1.53, 0.048), Vector3(-0.150, 1.42, 0.045)], [0.026, 0.040, 0.046, 0.044, 0.034], 14, BodySketch.Stuff.CLOTH, c * 0.95, 0.35, 3)


## Round steel helmet with a sloping brim and a low ridge, a strap under the chin.
func _iron_hat() -> void:
	sketch.part = FigureRig.HAT
	var c: Color = FigureFinery.STEEL
	var rings: Array[BodySketch.Ring] = []
	for p: Vector3 in [Vector3(0.006, 0.082, 0.35), Vector3(-0.022, 0.146, 0.45), Vector3(-0.024, 0.151, 1.25), Vector3(-0.018, 0.150, 1.15), Vector3(0.006, 0.108, 0.95), Vector3(0.018, 0.0970, 0.8), Vector3(0.045, 0.0950, 1.0), Vector3(0.074, 0.0840, 1.0), Vector3(0.096, 0.0610, 1.0), Vector3(0.110, 0.0300, 1.0), Vector3(0.114, 0.001, 1.0)]:
		rings.append(BodySketch.Ring.new(Vector3(0, 1.740 + p.x, 0.003), p.y, p.y + 0.024 * minf(p.y / 0.09, 1.0), p.y + 0.026 * minf(p.y / 0.09, 1.0), c * p.z, 0.0, Basis(Vector3.RIGHT, 0.03)))
	sketch.creases = func(p: Vector3, a: float, _t: float) -> float: return 0.007 * pow(absf(cos(a)), 24.0) * smoothstep(1.765, 1.80, p.y)
	sketch.loft(rings, 48, BodySketch.Stuff.METAL, false, 2)
	sketch.creases = Callable()
	sketch.part = FigureRig.HEAD
	for side: float in [-1.0, 1.0]:
		sketch.rope([Vector3(side * 0.083, EYES + 0.045, -0.012), Vector3(side * 0.080, EYES - 0.040, -0.014), Vector3(side * 0.066, EYES - 0.090, -0.026), Vector3(side * 0.034, EYES - 0.123, -0.052), Vector3(0, EYES - 0.128, -0.058)], [0.006, 0.006, 0.006, 0.006, 0.006], 6, BodySketch.Stuff.LEATHER, look.leather, 0.4, 2)


## Wide and flat, worn at a slant, with two large plumes that sweep back.
func _flat_hat() -> void:
	sketch.part = FigureRig.HAT
	var c: Color = look.hat_color
	var tilt := Basis(Vector3.BACK, 0.16) * Basis(Vector3.RIGHT, 0.10)
	var rings: Array[BodySketch.Ring] = []
	for p: Vector3 in [Vector3(0.004, 0.084, 0.4), Vector3(0.000, 0.094, 0.8), Vector3(0.020, 0.094, 0.9), Vector3(0.028, 0.110, 0.6), Vector3(0.036, 0.150, 0.8), Vector3(0.052, 0.158, 1.1), Vector3(0.070, 0.148, 1.1), Vector3(0.088, 0.110, 1.0), Vector3(0.100, 0.055, 1.0), Vector3(0.102, 0.001, 1.0)]:
		rings.append(BodySketch.Ring.new(Vector3(0, 1.738, 0.003) + tilt * Vector3(0, p.x, 0), p.y, p.y + 0.018, p.y + 0.022, c * p.z, 0.0, tilt))
	sketch.loft(rings, 44, BodySketch.Stuff.FELT, false, 2)
	if not look.feather:
		return
	sketch.part = FigureRig.FEATHER
	var root := Vector3(0.104, 1.768, -0.030)
	sketch.ball(root, Vector3(0.010, 0.014, 0.014), 10, BodySketch.Stuff.METAL, FigureFinery.GOLD)
	_feather(root, Vector3(0.030, 0.200, 0.330), 0.055, look.second_color)
	_feather(root + Vector3(0.004, -0.004, 0.006), Vector3(0.080, 0.110, 0.290), 0.050, look.trim_color)


## A padded roll in gold cloth over fine linen that falls on the back; her hair shows below it.
func _roll_veil() -> void:
	_drape(look.apron_color, Vector3(0.072, -0.200, -0.330), 0.0165, 0.088, BodySketch.Stuff.LINEN, Vector2(0.10, 0.56), JAW)
	sketch.part = FigureRig.HEAD
	var ring: Array[Vector3] = []
	var radii: Array[float] = []
	for i: int in 34:  # one piece over the seam
		ring.append(_on_roll(TAU * i / 32.0))
		radii.append(ROLL)
	sketch.rope(ring, radii, 14, BodySketch.Stuff.CLOTH, look.hat_color, 1.0, 1)
	for i: int in 6:  # a broad ribbon wound round it
		var a: float = TAU * (i + 0.5) / 6.0
		var out := Vector3(sin(a), 0.0, cos(a))
		var along: Vector3 = (_on_roll(a + 0.05) - _on_roll(a - 0.05)).normalized()
		var turn: Array[Vector3] = []
		var broad: Array[float] = []
		for k: int in 14:
			var b: float = TAU * k / 12.0
			turn.append(_on_roll(a) + (out * cos(b) + Vector3.UP * sin(b)) * (ROLL - 0.0025) + along * 0.010 * cos(b))
			broad.append(0.0075)
		sketch.rope(turn, broad, 6, BodySketch.Stuff.CLOTH, look.trim_color, 1.0, 1)


## Middle of the padded roll in this direction; it rises softly over the ears.
static func _on_roll(a: float) -> Vector3:
	return Vector3(sin(a) * 0.098, 1.764 - cos(a) * 0.022 + 0.030 * sin(a) * sin(a), cos(a) * 0.112)


## Low cloth cap: a stiff band, a soft flat top that hangs a little over it.
func _low_cap() -> void:
	sketch.part = FigureRig.HAT
	var rings: Array[BodySketch.Ring] = []
	for p: Vector3 in [Vector3(0.000, 0.078, 0.5), Vector3(-0.002, 0.0885, 0.8), Vector3(0.026, 0.0880, 0.95), Vector3(0.031, 0.0905, 0.8), Vector3(0.046, 0.1010, 1.05), Vector3(0.060, 0.0960, 1.1), Vector3(0.072, 0.0720, 1.05), Vector3(0.078, 0.036, 1.0), Vector3(0.079, 0.001, 1.0)]:
		rings.append(BodySketch.Ring.new(Vector3(0, 1.733 + p.x, 0.003 + p.x * 0.10), p.y, p.y * 1.24, p.y * 1.27, look.hat_color * p.z, 0.0, Basis(Vector3.RIGHT, 0.05)))
	sketch.loft(rings, 36, BodySketch.Stuff.CLOTH, false, 2)


## Round and close, with a button on top; its long peak bends down at the sides.
func _ball_cap() -> void:
	sketch.part = FigureRig.HAT
	var rings: Array[BodySketch.Ring] = []
	for p: Vector3 in [Vector3(0.000, 0.080, 0.5), Vector3(-0.002, 0.0900, 0.9), Vector3(0.024, 0.0915, 1.0), Vector3(0.050, 0.0870, 1.0), Vector3(0.073, 0.0720, 1.0), Vector3(0.088, 0.0480, 1.0), Vector3(0.096, 0.0200, 1.0), Vector3(0.097, 0.001, 1.0)]:
		rings.append(BodySketch.Ring.new(Vector3(0, 1.733 + p.x, 0.003), p.y, p.y * 1.24, p.y * 1.27, look.hat_color * p.z, 0.0, Basis(Vector3.RIGHT, 0.04)))
	sketch.loft(rings, 36, BodySketch.Stuff.CLOTH, false, 2)
	sketch.ball(Vector3(0, 1.832, 0.003), Vector3(0.009, 0.006, 0.009), 8, BodySketch.Stuff.CLOTH, look.trim_color)


## Shiny leather over the eyes, or cloth: as long as `out_by` metres, bent down by `bent`.
func _peak(out_by: float = 0.050, c := Color(0.030, 0.026, 0.024), stuff: int = BodySketch.Stuff.LEATHER, bent: float = 0.0) -> void:
	sketch.part = FigureRig.HAT
	var rows: Array[PackedVector3Array] = []
	var tints: Array[PackedColorArray] = []
	var columns: int = sketch.sides(26)
	for p: Vector3 in [Vector3(-0.004, 0.0, 0.5), Vector3(out_by * 0.52, -0.006, 1.0), Vector3(out_by, -0.016, 1.0), Vector3(out_by, -0.012, 1.3), Vector3(out_by * 0.52, -0.001, 1.2), Vector3(-0.004, 0.006, 1.0)]:
		var row := PackedVector3Array()
		var shades := PackedColorArray()
		for i: int in columns + 1:
			var a: float = lerpf(-1.05, 1.05, float(i) / columns)
			var out: float = p.x * sqrt(maxf(cos(a * 1.45), 0.0))
			row.append(Vector3(-sin(a) * (0.093 + out * 0.5), 1.732 + p.y * cos(a) - 0.004 * cos(a) - bent * sin(a) * sin(a) * p.x / out_by, -cos(a) * (0.114 + out)))
			shades.append(c * p.z)
		rows.append(row)
		tints.append(shades)
	sketch.surface(rows, tints, stuff, false)


## Knitted wool cap with a turned-up edge and a small tuft.
func _knit_cap() -> void:
	var c: Color = look.hat_color
	_shell(Vector3(0.056, 0.030, 0.008), 0.0150, c, BodySketch.Stuff.KNIT)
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
	_drape(c, Vector3(0.066, -0.120, -0.235), 0.0165, 0.040, BodySketch.Stuff.CLOTH)
	sketch.part = FigureRig.HEAD
	for side: float in [-1.0, 1.0]:
		sketch.rope([Vector3(side * 0.088, EYES + 0.010, 0.022), Vector3(side * 0.086, EYES - 0.050, 0.000), Vector3(side * 0.069, EYES - 0.104, -0.026), Vector3(side * 0.034, EYES - 0.131, -0.056), Vector3(0, EYES - 0.137, -0.066)], [0.003, 0.012, 0.016, 0.014, 0.010], 8, BodySketch.Stuff.CLOTH, c, 0.4, 3)
		sketch.rope([Vector3(0, EYES - 0.137, -0.070), Vector3(side * 0.022, EYES - 0.158, -0.080), Vector3(side * 0.032, EYES - 0.190, -0.084)], [0.009, 0.015, 0.005], 8, BodySketch.Stuff.CLOTH, c * 0.95, 0.3, 2)
	sketch.ball(Vector3(0, EYES - 0.137, -0.070), Vector3(0.012, 0.010, 0.009), 8, BodySketch.Stuff.CLOTH, c * 0.9)


## Close linen cap with a broad edge round the face, gathered into a soft bag behind.
func _coif() -> void:
	var c: Color = look.hat_color
	_shell(Vector3(0.066, -0.050, -0.066), 0.0090, c, BodySketch.Stuff.LINEN, 0.030)
	var edge: Array[Vector3] = []
	var radii: Array[float] = []
	for i: int in 25:  # from ear to ear over the forehead
		var a: float = lerpf(-1.60, 1.60, i / 24.0)
		var up: float = lerpf(-0.050, 0.066, smoothstep(0.25, 0.75, cos(a)))
		var size: Vector3 = _outline(up)
		edge.append(Vector3(sin(a) * (size.x + 0.010), EYES + up, -cos(a) * (_depth(size, -cos(a)) + 0.010) + 0.002))
		radii.append(0.0100)
	sketch.rope(edge, radii, 8, BodySketch.Stuff.LINEN, c * DEEP, 0.55)
	for side: float in [-1.0, 1.0]:  # ribbons under the chin
		sketch.rope([Vector3(side * 0.077, EYES - 0.050, -0.008), Vector3(side * 0.068, EYES - 0.085, -0.020), Vector3(side * 0.036, EYES - 0.121, -0.052), Vector3(0, EYES - 0.126, -0.058)], [0.006, 0.006, 0.006, 0.006], 6, BodySketch.Stuff.LINEN, c * DEEP, 0.5, 2)


## Oiled cloth: a round crown and a soft brim that hangs down, longer behind.
func _rain_hat() -> void:
	sketch.part = FigureRig.HAT
	var c: Color = look.hat_color
	var rings: Array[BodySketch.Ring] = []
	# Height, half width, how much longer behind, shade.
	for p: Vector4 in [Vector4(0.002, 0.086, 0.0, 0.5), Vector4(-0.030, 0.142, 0.026, 0.6), Vector4(-0.034, 0.147, 0.030, 1.0), Vector4(-0.028, 0.146, 0.030, 1.05), Vector4(0.004, 0.106, 0.008, 1.0), Vector4(0.016, 0.0960, 0.0, 0.85), Vector4(0.048, 0.0930, 0.0, 1.0), Vector4(0.080, 0.0780, 0.0, 1.0), Vector4(0.100, 0.050, 0.0, 1.0), Vector4(0.108, 0.001, 0.0, 1.0)]:
		rings.append(BodySketch.Ring.new(Vector3(0, 1.742 + p.x, 0.003), p.y, p.y * 1.16, p.y * 1.30 + p.z, c * p.w, 0.0, Basis(Vector3.RIGHT, 0.06)))
	sketch.loft(rings, 44, BodySketch.Stuff.LEATHER, false, 2)
