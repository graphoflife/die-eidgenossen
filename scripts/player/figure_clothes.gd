class_name FigureClothes
extends RefCounted
## Clothes, legs, shoes and hands. Heights are metres for a figure of 1.80 m.
## Cloth bunches at elbows, knees and belt and hangs in folds below.

const LINEN := Color(0.60, 0.51, 0.37)
const BRASS := Color(0.50, 0.36, 0.13)
## Metres.
const WOMAN_SHOULDER: float = 0.027
const DUST := Color(0.30, 0.215, 0.13)

var look: FigureLook
var sketch: BodySketch
## Metres that the apron lies farther out, over a jacket.
var apron_out: float = 0.0
## Everything about the trunk is this much wider.
var _w: float


func _init(p_look: FigureLook, p_sketch: BodySketch) -> void:
	look = p_look
	sketch = p_sketch
	_w = look.stoutness


func build() -> void:
	var long: bool = is_long(look)
	for side: float in [-1.0, 1.0]:
		_build_leg(side, long)
		_build_arm(side)
	match look.garment:
		FigureLook.Garment.DOUBLET:
			_build_doublet()
		FigureLook.Garment.TUNIC:
			_build_long_garment(0.58, 0.262, 0.020, true)
		FigureLook.Garment.GOWN:
			_build_long_garment(0.15, 0.285, 0.036, true)
		FigureLook.Garment.KIRTLE:
			_build_long_garment(0.075, 0.320, 0.042, false)
		FigureLook.Garment.HABIT:
			_build_long_garment(0.09, 0.290, 0.030, true)
	if look.garment == FigureLook.Garment.HABIT:
		_build_habit_extras()
	_build_shirt()
	if look.apron:
		_build_apron()
	if look.cape:
		_build_cape()


static func is_long(p_look: FigureLook) -> bool:
	return p_look.has_long_skirt()


static func _bell(x: float, wide: float) -> float:
	return exp(-x * x / (wide * wide))


## Hose over a real leg: shin in front, calf behind and higher outside, knee
## cap, thigh muscles that bulge in front.
func _build_leg(side: float, hidden: bool) -> void:
	sketch.part = FigureRig.Part.LEG
	var hose: Color = look.hose_left if side < 0.0 else look.hose_right
	var slim: float = 0.93 if look.woman else 1.0
	var rings: Array[BodySketch.Ring] = [
		BodySketch.ring(0.085, 0.036 * slim, 0.040, 0.040, hose * 0.85, 0.0, side * 0.098, 0.012),
		BodySketch.ring(0.135, 0.035 * slim, 0.037, 0.040, hose * 0.9, 0.0, side * 0.098, 0.012),
		BodySketch.ring(0.215, 0.043 * slim, 0.041, 0.050, hose, 0.0, side * 0.098, 0.010),
		BodySketch.ring(0.310, 0.056 * slim, 0.047, 0.066, hose, 0.0, side * 0.099, 0.008),
		BodySketch.ring(0.385, 0.057 * slim, 0.049, 0.066, hose, 0.0, side * 0.098, 0.004),
		BodySketch.ring(0.450, 0.052 * slim, 0.052, 0.052, hose, 0.0, side * 0.096, 0.000),
		BodySketch.ring(0.505, 0.055 * slim, 0.060, 0.050, hose * 1.04, 0.0, side * 0.096, -0.004),
		BodySketch.ring(0.560, 0.060 * slim, 0.062, 0.058, hose, 0.0, side * 0.096, 0.000)]
	if not hidden:
		rings.append_array([
			BodySketch.ring(0.650, 0.071, 0.079, 0.070, hose, 0.0, side * 0.095, 0.0),
			BodySketch.ring(0.760, 0.083 * _w, 0.090 * _w, 0.082, hose, 0.0, side * 0.093, 0.002),
			BodySketch.ring(0.850, 0.090 * _w, 0.090 * _w, 0.096 * _w, hose, 0.0, side * 0.090, 0.008),
			BodySketch.ring(0.920, 0.090 * _w, 0.086 * _w, 0.118 * _w, hose * 0.92, 0.0, side * 0.080, 0.010),
			BodySketch.ring(0.985, 0.080 * _w, 0.080 * _w, 0.105 * _w, hose * 0.9, 0.0, side * 0.070, 0.008)] as Array[BodySketch.Ring])
	sketch.creases = func(p: Vector3, a: float, _t: float) -> float:
		# Cloth gathers behind the knee, over the ankle and in the groin.
		var behind: float = 0.5 + 0.5 * cos(a)
		var d: float = 0.0040 * _bell(p.y - 0.475, 0.055) * behind * sin(p.y * 190.0 + side * a * 1.5)
		d += 0.0030 * _bell(p.y - 0.15, 0.05) * sin(p.y * 230.0 + a * 1.2)
		return d + 0.0030 * smoothstep(0.62, 0.80, p.y) * sin(p.y * 70.0 + a * side * 2.0 + 1.0)
	sketch.loft(rings, 20, BodySketch.Stuff.CLOTH, false, 3)
	sketch.creases = Callable()
	_build_shoe(side)


## Soft leather boot with a turned-down cuff, or an ankle shoe.
func _build_shaft(side: float) -> void:
	var c: Color = look.leather
	var x: float = side * 0.098
	sketch.part = FigureRig.Part.SHOE
	var rings: Array[BodySketch.Ring] = []
	var top: float = 0.400 if look.tall_boots else 0.150
	if look.tall_boots:
		sketch.part = FigureRig.Part.LEG
		rings.assign([
			BodySketch.ring(0.075, 0.041, 0.056, 0.047, c.lerp(DUST, 0.16), 0.0, x, 0.010),
			BodySketch.ring(0.115, 0.043, 0.050, 0.048, c.lerp(DUST, 0.10), 0.0, x, 0.012),
			BodySketch.ring(0.165, 0.044, 0.046, 0.051, c, 0.0, x, 0.011),
			BodySketch.ring(0.235, 0.052, 0.050, 0.060, c, 0.0, x, 0.010),
			BodySketch.ring(0.320, 0.064, 0.056, 0.074, c, 0.0, x, 0.008),
			BodySketch.ring(top, 0.067, 0.060, 0.074, c, 0.0, x, 0.005),
			BodySketch.ring(top + 0.022, 0.070, 0.064, 0.076, c * 1.3, 0.0, x, 0.004),
			BodySketch.ring(top + 0.018, 0.077, 0.071, 0.083, c * 1.4, 0.0, x, 0.004),
			BodySketch.ring(top - 0.020, 0.080, 0.074, 0.088, c * 1.3, 0.004, x, 0.005),
			BodySketch.ring(top - 0.052, 0.081, 0.075, 0.090, c * 1.2, 0.007, x, 0.006),
			BodySketch.ring(top - 0.050, 0.075, 0.070, 0.084, c * 0.6, 0.007, x, 0.006)])
		sketch.creases = func(p: Vector3, a: float, _t: float) -> float:
			# Old boots sag above the ankle.
			return 0.0065 * _bell(p.y - 0.165, 0.065) * sin(p.y * 165.0 + 1.3 * sin(a + side) + side) + 0.0025 * sin(a * 3.0 + p.y * 30.0) * smoothstep(0.2, 0.3, p.y)
	else:
		rings.assign([
			BodySketch.ring(0.060, 0.041, 0.060, 0.048, c.lerp(DUST, 0.18), 0.0, x, 0.010),
			BodySketch.ring(0.100, 0.041, 0.052, 0.048, c.lerp(DUST, 0.08), 0.0, x, 0.012),
			BodySketch.ring(top, 0.045, 0.047, 0.049, c * 1.1, 0.0, x, 0.012),
			BodySketch.ring(top + 0.006, 0.043, 0.045, 0.047, c * 0.7, 0.0, x, 0.012)])
	sketch.fold_count = 7
	sketch.loft(rings, 18, BodySketch.Stuff.LEATHER, false, 3)
	sketch.creases = Callable()

## Heel, instep, ball and a slightly pointed toe over a thin sole.
func _build_shoe(side: float) -> void:
	_build_shaft(side)
	var c: Color = look.leather
	var x: float = side * 0.098
	sketch.part = FigureRig.Part.SHOE
	# Heel to toe along -z: half width, sole, instep; the foot turns a little outwards.
	var turn := Basis(Vector3.RIGHT, -PI * 0.5)
	var foot: Array[BodySketch.Ring] = []
	for p: Array in [[0.062, 0.018, 0.022, 0.022, 0.0], [0.050, 0.032, 0.036, 0.040, 0.0], [0.020, 0.037, 0.040, 0.064, 0.0], [-0.025, 0.036, 0.040, 0.066, 0.001], [-0.070, 0.041, 0.040, 0.043, 0.004], [-0.110, 0.047, 0.040, 0.027, 0.006], [-0.145, 0.045, 0.038, 0.020, 0.006], [-0.178, 0.031, 0.034, 0.014, 0.002], [-0.200, 0.014, 0.030, 0.006, -0.002]]:
		foot.append(BodySketch.Ring.new(Vector3(x + side * p[4], 0.044, p[0]), p[1], p[2], p[3], c.lerp(DUST, 0.26), 0.0, turn))
	sketch.boxy = 2.5
	sketch.creases = func(p: Vector3, a: float, _t: float) -> float:
		return 0.0022 * _bell(p.z + 0.085, 0.030) * sin(p.z * 330.0) * maxf(cos(a), 0.0)
	sketch.loft(foot, 16, BodySketch.Stuff.LEATHER, true, 2)
	sketch.creases = Callable()
	var sole: Array[BodySketch.Ring] = []
	for p: Array in [[0.066, 0.016], [0.045, 0.034], [0.0, 0.036], [-0.05, 0.036], [-0.110, 0.050], [-0.150, 0.047], [-0.185, 0.030], [-0.208, 0.010]]:
		sole.append(BodySketch.Ring.new(Vector3(x + side * (0.006 if p[0] < -0.06 else 0.0), 0.008, p[0]), p[1], 0.008, 0.006, c * 0.42, 0.0, turn))
	sketch.loft(sole, 10, BodySketch.Stuff.LEATHER, true)
	sketch.boxy = 2.0


## Ribs, breast, shoulder blades and the slope of the shoulders, as rings.
func _trunk(c: Color, lowest: float, thick: float, collar: float) -> Array[BodySketch.Ring]:
	var bust: float = 0.026 if look.woman else 0.0
	var narrow: float = 0.87 if look.woman else 1.0
	var belly: float = maxf(_w - 1.0, 0.0)
	var t: float = thick
	var rings: Array[BodySketch.Ring] = [
		BodySketch.ring(lowest, 0.152 * _w * narrow + t, 0.108 * _w + t, 0.118 * _w + t, c * 0.85),
		BodySketch.ring(1.055, 0.139 * _w * narrow + t, 0.104 * _w + belly * 0.05 + t, 0.099 * _w + t, c * 0.92),
		BodySketch.ring(1.110, (0.138 if not look.woman else 0.122) * _w + t, 0.108 * _w + belly * 0.05 + t, 0.096 * _w + t, c),
		BodySketch.ring(1.180, 0.150 * narrow * lerpf(1.0, _w, 0.7) + t, 0.114 * _w + bust * 0.3 + t, 0.104 + t, c),
		BodySketch.ring(1.255, 0.166 * narrow + t, 0.119 + bust + t, 0.117 + t, c),
		BodySketch.ring(1.320, 0.178 * narrow + t, 0.117 + bust * 0.75 + t, 0.126 + t, c),
		BodySketch.ring(1.375, 0.182 * narrow + t, 0.106 + bust * 0.2 + t, 0.128 + t, c),
		BodySketch.ring(1.415, 0.172 * narrow + t, 0.090 + t, 0.122 + t, c),
		BodySketch.ring(1.447, 0.147 * narrow + t, 0.076 + t, 0.108 + t, c),
		BodySketch.ring(1.474, 0.109 + t * 0.6, 0.062 + t, 0.092 + t, c),
		BodySketch.ring(1.495 + collar * 0.3, 0.071 + t * 0.5, 0.056 + t, 0.074 + t, c)]
	if look.woman:  # shoulders that slope
		for r: BodySketch.Ring in rings:
			r.wide *= 1.0 - 0.09 * smoothstep(1.28, 1.40, r.at.y) * smoothstep(1.50, 1.47, r.at.y)
	for i: int in rings.size():
		rings[i].at.z = 0.012 * smoothstep(1.2, 1.45, rings[i].at.y)
	if collar > 0.0:
		rings.append(BodySketch.ring(1.500 + collar, 0.066 + t * 0.4, 0.060 + t * 0.6, 0.068 + t * 0.4, c * 1.1, 0.0, 0.0, 0.012))
		rings.append(BodySketch.ring(1.500 + collar - 0.004, 0.061 + t * 0.2, 0.055 + t * 0.4, 0.062 + t * 0.2, c * 0.5, 0.0, 0.0, 0.012))
	return rings


## Where the padded doublet is at this height and this far aside: z of its front or back.
func on_trunk(x: float, y: float, front: bool, thick: float = 0.012) -> float:
	const BOXY: float = 2.35
	var rings: Array[BodySketch.Ring] = _trunk(Color.BLACK, 1.0, thick, 0.022)
	var k: int = 0
	while k < rings.size() - 2 and rings[k + 1].at.y < y:
		k += 1
	var t: float = clampf(inverse_lerp(rings[k].at.y, rings[k + 1].at.y, y), 0.0, 1.0)
	var deep: float = lerpf(rings[k].front, rings[k + 1].front, t) if front else lerpf(rings[k].back, rings[k + 1].back, t)
	var share: float = minf(absf(x) / lerpf(rings[k].wide, rings[k + 1].wide, t), 1.0)
	return lerpf(rings[k].at.z, rings[k + 1].at.z, t) + deep * pow(1.0 - pow(share, BOXY), 1.0 / BOXY) * (-1.0 if front else 1.0)


## Bunches over the belt, pulls from the armpits, a soft hollow of the spine.
func _trunk_creases(p: Vector3, a: float, _t: float) -> float:
	var d: float = 0.0060 * _bell(p.y - 1.095, 0.045) * sin(a * 11.0 + 2.0 * sin(a * 2.0) + p.y * 30.0)
	var side: float = absf(sin(a))
	d += 0.0045 * _bell(p.y - 1.30, 0.075) * smoothstep(0.55, 0.95, side) * sin(p.y * 95.0 + cos(a) * 9.0)
	d += 0.0028 * smoothstep(1.10, 1.22, p.y) * smoothstep(1.46, 1.36, p.y) * sin(a * 4.0 + p.y * 38.0 + 1.0)
	return d - 0.006 * _bell(sin(a * 0.5), 0.09) * smoothstep(1.05, 1.15, p.y) * smoothstep(1.46, 1.38, p.y)


## Short padded doublet, laced in front, with a pleated skirt and belt.
func _build_doublet() -> void:
	var c: Color = look.main_color
	sketch.part = FigureRig.Part.TORSO
	sketch.boxy = 2.35
	sketch.creases = _trunk_creases
	sketch.loft(_trunk(c, 1.0, 0.012, 0.022), 40, BodySketch.Stuff.CLOTH, false, 3)
	sketch.creases = Callable()
	sketch.boxy = 2.0
	# Skirt of the doublet in deep pleats, hem turned under.
	sketch.part = FigureRig.Part.SKIRT
	sketch.fold_count = 26
	sketch.loft([
		BodySketch.ring(0.838, 0.202 * _w, 0.158 * _w, 0.180 * _w, c * 0.4, 0.014),
		BodySketch.ring(0.832, 0.212 * _w, 0.168 * _w, 0.190 * _w, look.second_color * 0.9, 0.016),
		BodySketch.ring(0.850, 0.212 * _w, 0.167 * _w, 0.189 * _w, look.second_color * 0.9, 0.016),
		BodySketch.ring(0.853, 0.209 * _w, 0.165 * _w, 0.187 * _w, c * 0.8, 0.016),
		BodySketch.ring(0.93, 0.190 * _w, 0.146 * _w, 0.164 * _w, c, 0.014),
		BodySketch.ring(1.005, 0.168 * _w, 0.127 * _w, 0.136 * _w, c, 0.008),
		BodySketch.ring(1.045, 0.153 * _w, 0.118 * _w, 0.116 * _w, c * 0.75, 0.003)], 84, BodySketch.Stuff.CLOTH, false, 2)
	_build_belt(1.045, 0.154, 0.119, 0.114)
	_build_lacing()


## The doublet stays open a hand wide over the shirt, cords pull it together.
func _build_lacing() -> void:
	sketch.part = FigureRig.Part.TORSO
	var strip: Array[Vector3] = []
	var wide: Array[float] = []
	for p: Vector2 in [Vector2(1.075, 0.008), Vector2(1.15, 0.012), Vector2(1.23, 0.016), Vector2(1.31, 0.021), Vector2(1.38, 0.027), Vector2(1.44, 0.032), Vector2(1.485, 0.030)]:
		strip.append(Vector3(0, p.x, -_chest_front(p.x) - 0.001))
		wide.append(p.y)
	sketch.rope(strip, wide, 10, BodySketch.Stuff.LINEN, LINEN, 0.22, 2)
	if not look.fine:
		return
	for i: int in 5:
		var y: float = 1.105 + i * 0.066
		for side: float in [-1.0, 1.0]:
			var half: float = 0.018 + 0.020 * (y - 1.08) / 0.36
			sketch.rope([Vector3(-side * half, y, -_chest_front(y) - 0.001), Vector3(0, y + 0.018, -_chest_front(y + 0.018) - 0.0085), Vector3(side * half, y + 0.036, -_chest_front(y + 0.036) - 0.001)], [0.0022, 0.0024, 0.0022], 5, BodySketch.Stuff.LEATHER, look.leather * 0.8, 1.0, 2)
			sketch.ball(Vector3(side * half, y, -_chest_front(y) - 0.002), Vector3(0.0045, 0.0045, 0.002), 6, BodySketch.Stuff.METAL, BRASS)


## How far the front of a doublet stands out at this height.
func _chest_front(y: float) -> float:
	const HEIGHTS: Array[float] = [1.055, 1.11, 1.18, 1.255, 1.32, 1.375, 1.415, 1.447, 1.474, 1.50]
	const FRONTS: Array[float] = [0.116, 0.120, 0.125, 0.127, 0.123, 0.110, 0.092, 0.077, 0.063, 0.058]
	for i: int in HEIGHTS.size() - 1:
		if y <= HEIGHTS[i + 1]:
			var t: float = clampf((y - HEIGHTS[i]) / (HEIGHTS[i + 1] - HEIGHTS[i]), 0.0, 1.0)
			return lerpf(FRONTS[i], FRONTS[i + 1], t) * (lerpf(_w, 1.0, smoothstep(1.1, 1.25, y)))
	return FRONTS[-1]


func _build_belt(y: float, wide: float, front: float, back: float) -> void:
	var c: Color = look.leather * 1.25
	sketch.part = FigureRig.Part.TORSO
	var rings: Array[BodySketch.Ring] = []
	for p: Vector2 in [Vector2(-0.021, 0.001), Vector2(-0.019, 0.007), Vector2(-0.012, 0.0085), Vector2(0.012, 0.0085), Vector2(0.019, 0.007), Vector2(0.021, 0.001)]:
		rings.append(BodySketch.ring(y + p.x, (wide + p.y) * _w, (front + p.y) * _w, (back + p.y) * _w, c * (0.7 if absf(p.x) > 0.02 else 1.0)))
	sketch.boxy = 2.3
	sketch.loft(rings, 32, BodySketch.Stuff.LEATHER)
	sketch.boxy = 2.0
	var z: float = -(front + 0.0115) * _w
	sketch.rope([Vector3(-0.022, y - 0.025, z), Vector3(0.022, y - 0.025, z), Vector3(0.022, y + 0.025, z), Vector3(-0.022, y + 0.025, z), Vector3(-0.022, y - 0.025, z)], [0.0038, 0.0038, 0.0038, 0.0038, 0.0038], 7, BodySketch.Stuff.METAL, BRASS)
	if look.fine:
		sketch.rope([Vector3(-0.022, y, z - 0.003), Vector3(0.020, y, z - 0.005)], [0.0028, 0.002], 6, BodySketch.Stuff.METAL, BRASS)
		# The end of the belt hangs down beside the buckle.
		sketch.part = FigureRig.SKIRT_FL
		sketch.rope([Vector3(-0.030, y + 0.004, z - 0.002), Vector3(-0.044, y - 0.03, z - 0.010), Vector3(-0.050, y - 0.10, z - 0.030), Vector3(-0.052, y - 0.17, z - 0.048)], [0.015, 0.015, 0.014, 0.008], 6, BodySketch.Stuff.LEATHER, c, 0.18, 2)


## Tunic, gown, kirtle and habit differ in length and width.
func _build_long_garment(hem: float, hem_wide: float, folds: float, belted: bool, above: Color = look.main_color) -> void:
	var c: Color = look.main_color
	sketch.part = FigureRig.Part.TORSO
	sketch.boxy = 2.3
	sketch.creases = _trunk_creases
	var trunk: Array[BodySketch.Ring] = _trunk(above, 1.02, 0.008, 0.0)
	trunk.append(BodySketch.ring(1.500, 0.066, 0.052, 0.068, above * 0.5, 0.0, 0.0, 0.012))
	sketch.loft(trunk, 40, BodySketch.Stuff.CLOTH, false, 3)
	sketch.creases = Callable()
	sketch.boxy = 2.0
	sketch.part = FigureRig.Part.SKIRT
	sketch.fold_count = 17 if hem < 0.4 else 15
	sketch.fold_start = look.height * 40.0
	var waist: float = (0.134 if look.woman else 0.151) * _w
	var wide_hem: float = hem_wide * lerpf(1.0, _w, 0.6)
	var rings: Array[BodySketch.Ring] = [BodySketch.ring(hem + 0.030, wide_hem * 0.93, wide_hem * 0.75, wide_hem * 0.99, c * 0.35, folds * 0.9)]
	for t: float in [0.0, 0.05, 0.16, 0.34, 0.55, 0.76, 0.92, 1.0]:
		var y: float = lerpf(hem, 1.058, t)
		# Falls almost straight from the hips, not like a cone.
		var wide: float = lerpf(wide_hem, waist, pow(t, 1.35) if t < 0.76 else lerpf(pow(0.76, 1.35), 1.0, (t - 0.76) / 0.24))
		var dirt: float = smoothstep(0.42, 0.05, y)
		var dye: Color = c.lerp(DUST * 0.55, 0.38 * dirt)
		if t < 0.1 and look.trimmed:
			dye = look.second_color.lerp(DUST * 0.6, 0.38 * dirt)
		# Room for the leg that stays behind.
		var back: float = wide * lerpf(1.06, 0.90, smoothstep(0.5, 0.9, t))
		rings.append(BodySketch.ring(y, wide, wide * 0.80, back, dye, folds * lerpf(1.0, 0.10, pow(t, 1.6))))
		if is_equal_approx(t, 0.05) and look.trimmed:
			rings.append(BodySketch.ring(y + 0.003, wide - 0.001, wide * 0.80 - 0.001, back - 0.001, c.lerp(DUST * 0.55, 0.38 * dirt), folds * 0.98))
	sketch.creases = func(p: Vector3, a: float, _t: float) -> float:
		# Long pulls across the folds, an uneven hem line.
		return 0.006 * sin(p.y * 9.0 + a * 3.0) * smoothstep(1.0, 0.7, p.y) + 0.004 * sin(p.y * 21.0 - a * 5.0) * smoothstep(1.0, 0.8, p.y)
	sketch.loft(rings, 88, BodySketch.Stuff.CLOTH, false, 2)
	sketch.creases = Callable()
	if look.garment == FigureLook.Garment.GOWN:
		_build_front_edge(hem, wide_hem, waist)
	if belted and look.garment != FigureLook.Garment.HABIT:
		_build_belt(1.058, 0.153 if not look.woman else 0.136, 0.120 if not look.woman else 0.112, 0.116 if not look.woman else 0.108)


## Fur along the opening of a gown, from the neck to the hem, and a fur collar.
func _build_front_edge(hem: float, wide_hem: float, waist: float) -> void:
	var fur: Color = look.second_color
	sketch.part = FigureRig.Part.TORSO
	var opening: Array[Vector3] = [Vector3(0, 1.05, -waist * 0.80), Vector3(0, 1.17, -0.124 * _w), Vector3(0, 1.28, -0.130), Vector3(0, 1.38, -0.112), Vector3(0, 1.46, -0.076)]
	var thick: Array[float] = [0.020, 0.024, 0.031, 0.040, 0.040]
	if look.headwear == FigureLook.Headwear.HOOD:  # it ends under the cape
		opening.resize(3)
		thick.resize(3)
	sketch.rope(opening, thick, 10, BodySketch.Stuff.FUR, fur, 0.35, 2)
	sketch.part = FigureRig.Part.SKIRT
	sketch.rope([Vector3(0, hem + 0.01, -wide_hem * 0.82), Vector3(0, lerpf(hem, 1.058, 0.5), -lerpf(wide_hem, waist, 0.40) * 0.82 - 0.004), Vector3(0, 1.05, -waist * 0.82)], [0.034, 0.028, 0.020], 8, BodySketch.Stuff.FUR, fur, 0.4, 3)
	if look.headwear != FigureLook.Headwear.HOOD:  # its cape lies over the neck
		_build_collar_roll(fur, 0.026, BodySketch.Stuff.FUR)


## Soft roll around the neck: fur, or a scarf.
func _build_collar_roll(c: Color, thick: float, stuff: int) -> void:
	sketch.part = FigureRig.CHEST
	var points: Array[Vector3] = []
	var radii: Array[float] = []
	for i: int in 13:
		var a: float = TAU * i / 12.0
		points.append(Vector3(sin(a) * 0.092, 1.492 + cos(a) * 0.026, cos(a) * 0.092 + 0.016))
		radii.append(thick * (1.0 + 0.10 * sin(a * 3.0)))
	sketch.rope(points, radii, 10, stuff, c, 0.9, 2)


func build_winter_collar() -> void:
	_build_collar_roll(Color(0.20, 0.115, 0.060), 0.030, BodySketch.Stuff.FUR)


## Hood lying on the back and a rope with knots.
func _build_habit_extras() -> void:
	var c: Color = look.main_color
	var linen := Color(0.52, 0.44, 0.30)
	FigureHats.new(look, sketch).shoulder_collar(c * 1.10)
	sketch.part = FigureRig.CHEST
	sketch.rope([Vector3(0, 1.515, 0.085), Vector3(0, 1.47, 0.150), Vector3(0, 1.36, 0.178), Vector3(0, 1.24, 0.158)], [0.062, 0.088, 0.070, 0.012], 14, BodySketch.Stuff.CLOTH, c, 0.42, 3)
	sketch.part = FigureRig.Part.TORSO
	sketch.loft([BodySketch.ring(1.045, 0.153 * _w, 0.122 * _w, 0.118 * _w, linen), BodySketch.ring(1.055, 0.162 * _w, 0.131 * _w, 0.127 * _w, linen), BodySketch.ring(1.066, 0.162 * _w, 0.131 * _w, 0.127 * _w, linen), BodySketch.ring(1.076, 0.153 * _w, 0.122 * _w, 0.118 * _w, linen)], 24, BodySketch.Stuff.WICKER)
	sketch.part = FigureRig.SKIRT_FR
	var fall: Array[Vector3] = [Vector3(0.05, 1.06, -0.134 * _w), Vector3(0.060, 0.90, -0.165 * _w), Vector3(0.062, 0.72, -0.200 * _w), Vector3(0.062, 0.55, -0.228 * _w)]
	sketch.rope(fall, [0.007, 0.007, 0.007, 0.008], 6, BodySketch.Stuff.WICKER, linen, 1.0, 2)
	for i: int in 3:
		sketch.ball(fall[1].lerp(fall[3], 0.35 + i * 0.3), Vector3(0.012, 0.014, 0.012), 7, BodySketch.Stuff.WICKER, linen)


## One sleeve from the shoulder to the wrist, following the bones; the seam
## at the shoulder is piped.
func _build_arm(side: float) -> void:
	sketch.part = FigureRig.Part.ARM
	var c: Color = look.main_color
	var wide_sleeve: bool = look.garment == FigureLook.Garment.GOWN or look.garment == FigureLook.Garment.HABIT
	var slim: float = 0.71 if look.woman else 0.94
	var puff: float = 1.05 if look.slashed_sleeves else 1.0
	# Way of the sleeve and its half width aside and in depth.
	var way: Array[Vector3] = [Vector3(0.112, 1.418, 0.010), Vector3(0.140, 1.418, 0.010), Vector3(0.170, 1.396, 0.010), Vector3(0.187, 1.345, 0.011), Vector3(0.194, 1.280, 0.013), Vector3(0.200, 1.210, 0.016), Vector3(0.204, 1.147, 0.018)]
	var size: Array[Vector2] = [Vector2(0.050, 0.062), Vector2(0.060, 0.070), Vector2(0.066, 0.071), Vector2(0.062, 0.068), Vector2(0.057, 0.063), Vector2(0.050, 0.056), Vector2(0.047, 0.052)]
	if not look.slashed_sleeves:  # the seam lies flat on the shoulder
		way[0].y = 1.406
		way[1] = Vector3(0.136, 1.400, 0.010)
		way[2] = Vector3(0.164, 1.378, 0.010)
		way[3].y = 1.334
	else:
		# Over the round muscle of the shoulder, then slimmer down to the elbow.
		way[1] = Vector3(0.138, 1.412, 0.010)
		way[2] = Vector3(0.172, 1.392, 0.010)
		size[2] = Vector2(0.069, 0.074)
		size[4] = Vector2(0.054, 0.060)
		size[5] = Vector2(0.047, 0.053)
	if look.woman:  # shoulders closer together
		for i: int in way.size():
			way[i].x -= WOMAN_SHOULDER * smoothstep(1.15, 1.35, way[i].y)
	var upper: Array[BodySketch.Ring] = _sleeve(way, size, side, c, slim * lerpf(1.0, _w, 0.35), puff)
	sketch.creases = _arm_creases.bind(side)
	if look.slashed_sleeves:
		sketch.fold_count = 11
		for i: int in range(2, upper.size()):
			upper[i].folds = 0.005 if i < 5 else 0.003
	var lower_way: Array[Vector3] = [Vector3(0.204, 1.147, 0.018), Vector3(0.209, 1.085, 0.016), Vector3(0.214, 1.020, 0.012), Vector3(0.219, 0.950, 0.007), Vector3(0.222, 0.900, 0.004)]
	var lower_size: Array[Vector2] = [Vector2(0.047, 0.052), Vector2(0.046, 0.051), Vector2(0.041, 0.045), Vector2(0.034, 0.037), Vector2(0.031, 0.034)]
	if wide_sleeve:
		lower_size = [Vector2(0.050, 0.055), Vector2(0.052, 0.062), Vector2(0.053, 0.070), Vector2(0.056, 0.082), Vector2(0.058, 0.090)]
	if look.slashed_sleeves:
		sketch.loft(upper, 26, BodySketch.Stuff.SLASHED, false, 3)
		# The shirt comes out in a puff at the elbow, where the sleeve is open.
		sketch.creases = Callable()
		sketch.fold_count = 9
		sketch.fold_start = side
		sketch.loft(_sleeve([Vector3(0.203, 1.180, 0.017), Vector3(0.204, 1.160, 0.018), Vector3(0.205, 1.138, 0.018), Vector3(0.206, 1.115, 0.018)], [Vector2(0.046, 0.050), Vector2(0.056, 0.060), Vector2(0.056, 0.060), Vector2(0.045, 0.049)], side, LINEN, 1.0, 1.0, 0.009), 24, BodySketch.Stuff.LINEN, false, 2)
		lower_way[0] = Vector3(0.206, 1.122, 0.018)
	else:
		upper.pop_back()
		var whole: Array[BodySketch.Ring] = upper
		whole.append_array(_sleeve(lower_way, lower_size, side, c, slim, 1.0))
		_close_cuff(whole)
		sketch.loft(whole, 22, BodySketch.Stuff.CLOTH, false, 3)
	if look.slashed_sleeves:
		sketch.creases = _arm_creases.bind(side)
		var fore: Array[BodySketch.Ring] = _sleeve(lower_way, lower_size, side, c, slim, 1.0)
		_close_cuff(fore)
		sketch.loft(fore, 22, BodySketch.Stuff.CLOTH, false, 3)
	sketch.creases = Callable()
	# Shirt cuff.
	if not look.woman and not wide_sleeve:
		sketch.fold_count = 9
		sketch.loft(_sleeve([Vector3(0.222, 0.910, 0.004), Vector3(0.222, 0.893, 0.003), Vector3(0.223, 0.880, 0.002), Vector3(0.223, 0.884, 0.002)], [Vector2(0.029, 0.031), Vector2(0.031, 0.033), Vector2(0.032, 0.035), Vector2(0.026, 0.029)], side, LINEN, 1.0, 1.0, 0.003), 18, BodySketch.Stuff.LINEN)
	var hand := StringName(("woman" if look.woman else "man") + ("" if look.fine else "_simple"))
	var small: float = 0.92 if look.woman else 1.0
	sketch.hand(FigureParts.shared().hands[hand], look.skin, side < 0.0, Transform3D(Basis.from_scale(Vector3.ONE * small), FigureRig.JOINTS[FigureRig.HAND_R] * (1.0 - small)))


func _close_cuff(rings: Array[BodySketch.Ring]) -> void:
	var last: BodySketch.Ring = rings[-1]
	rings.append(BodySketch.Ring.new(last.at + Vector3.UP * 0.004, last.wide * 0.85, last.front * 0.85, last.back * 0.85, last.color * 0.35, 0.0, last.turn))


## Rings across a line; drawn from the shoulder down, so seen from below they
## run the same way round as all others.
func _sleeve(way: Array[Vector3], size: Array[Vector2], side: float, c: Color, slim: float, puff: float, folds: float = 0.0) -> Array[BodySketch.Ring]:
	var rings: Array[BodySketch.Ring] = []
	for i: int in way.size():
		var ahead: Vector3 = (way[mini(i + 1, way.size() - 1)] - way[maxi(i - 1, 0)]) * Vector3(side, 1, 1)
		var y: Vector3 = ahead.normalized()
		var x: Vector3 = y.cross(Vector3.BACK).normalized()
		rings.append(BodySketch.Ring.new(way[i] * Vector3(side, 1, 1), size[i].x * slim * puff, size[i].y * slim * puff, size[i].y * slim * puff, c, folds, Basis(x, y, x.cross(y))))
	return rings


func _arm_creases(p: Vector3, a: float, _t: float, side: float) -> float:
	# Rings of cloth in the bend of the elbow, spirals along the sleeve.
	var inner: float = 0.45 + 0.55 * maxf(-cos(a), 0.0)
	var d: float = 0.0060 * _bell(p.y - 1.150, 0.060) * inner * sin(p.y * 175.0 + sin(a * 2.0 + side) * 1.6)
	d += 0.0032 * sin(p.y * 46.0 + a * 2.0 * side + 1.7) * smoothstep(1.42, 1.34, p.y)
	return d + 0.0045 * _bell(p.y - 0.945, 0.045) * sin(p.y * 210.0 + sin(a + side * 2.0) * 1.2)


## Collar of the shirt with small gathers.
func _build_shirt() -> void:
	if look.garment != FigureLook.Garment.DOUBLET and look.garment != FigureLook.Garment.TUNIC:
		return
	sketch.part = FigureRig.Part.NECKLINE
	sketch.fold_count = 19
	sketch.loft([BodySketch.ring(1.468, 0.074, 0.060, 0.078, LINEN * 0.8, 0.003, 0.0, 0.012), BodySketch.ring(1.500, 0.067, 0.061, 0.068, LINEN, 0.004, 0.0, 0.010), BodySketch.ring(1.532, 0.068, 0.066, 0.068, LINEN, 0.005, 0.0, 0.006),
			BodySketch.ring(1.530, 0.063, 0.061, 0.063, LINEN * 0.55, 0.004, 0.0, 0.006), BodySketch.ring(1.495, 0.060, 0.056, 0.060, LINEN * 0.3, 0.0, 0.0, 0.010)], 36, BodySketch.Stuff.LINEN)


func _build_apron() -> void:
	var c: Color = look.apron_color if look.is_late() else look.second_color
	var low: float = 0.24 if look.woman else 0.50
	var hem: Vector2 = Vector2(0.075, 0.320) if look.woman else (Vector2(0.58, 0.262) if look.garment == FigureLook.Garment.TUNIC else Vector2(0.84, 0.21))
	var waist: float = (0.134 if look.woman else 0.151) * _w
	var rows: Array[PackedVector3Array] = []
	var tints: Array[PackedColorArray] = []
	sketch.part = FigureRig.Part.SKIRT
	var columns: int = sketch.sides(40)
	var steps: int = maxi(int(14 * sketch.detail), 6)
	for k: int in steps + 1:
		var t: float = float(k) / steps
		var y: float = lerpf(low, 1.066, t)
		var s: float = clampf((y - hem.x) / (1.058 - hem.x), 0.0, 1.0)
		var under: float = lerpf(hem.y * lerpf(1.0, _w, 0.6), waist, pow(s, 1.35) if s < 0.76 else lerpf(pow(0.76, 1.35), 1.0, (s - 0.76) / 0.24)) + 0.024 * lerpf(1.0, 0.35, t) + apron_out
		var row := PackedVector3Array()
		var shades := PackedColorArray()
		for i: int in columns + 1:
			var u: float = 1.0 - 2.0 * i / columns
			var a: float = PI - u * lerpf(1.05, 0.92, t)
			var fold: float = sin(u * 15.0 + 1.5 * sin(u * 4.0)) * 0.65 + sin(u * 26.0 + 1.0) * 0.35
			var out: float = fold * lerpf(0.013, 0.003, t)
			row.append(Vector3(sin(a) * (under + out), y + 0.008 * sin(u * 5.0) * (1.0 - t), cos(a) * (under * 0.82 + out)))
			shades.append(c.lerp(DUST, 0.25 * smoothstep(0.35, 0.0, t)) * clampf(1.0 + out * 26.0, 0.55, 1.15))
		rows.append(row)
		tints.append(shades)
	sketch.surface(rows, tints, BodySketch.Stuff.LINEN, false)
	sketch.part = FigureRig.Part.TORSO
	waist += apron_out
	sketch.loft([BodySketch.ring(1.052, waist, waist * 0.82, waist * 0.80, c * 0.8), BodySketch.ring(1.056, waist + 0.010, waist * 0.82 + 0.010, waist * 0.80 + 0.010, c), BodySketch.ring(1.078, waist + 0.010, waist * 0.82 + 0.010, waist * 0.80 + 0.010, c), BodySketch.ring(1.082, waist, waist * 0.82, waist * 0.80, c * 0.8)], 28, BodySketch.Stuff.LINEN)


## Short cape for townspeople, hanging in folds from the shoulders.
func _build_cape() -> void:
	var c: Color = look.cloak_color
	sketch.part = FigureRig.Part.CAPE_CLOTH
	var rows: Array[PackedVector3Array] = []
	var tints: Array[PackedColorArray] = []
	var columns: int = sketch.sides(64)
	# Height, half width, depth of the folds.
	var cut: Array[Vector3] = [Vector3(0.72, 0.322, 0.026), Vector3(0.80, 0.316, 0.024), Vector3(0.92, 0.308, 0.020), Vector3(1.05, 0.300, 0.016), Vector3(1.18, 0.292, 0.012), Vector3(1.30, 0.276, 0.007), Vector3(1.385, 0.248, 0.004), Vector3(1.440, 0.186, 0.002), Vector3(1.478, 0.120, 0.001), Vector3(1.500, 0.088, 0.0)]
	for p: Vector3 in cut:
		var row := PackedVector3Array()
		var shades := PackedColorArray()
		for i: int in columns + 1:
			var a: float = lerpf(-2.35, 2.35, float(i) / columns)
			var fold: float = sin(a * 9.0 + 1.2 * sin(a * 2.0)) * 0.6 + sin(a * 5.0 + 1.0) * 0.4
			var r: float = p.y * lerpf(1.0, _w, 0.6)
			row.append(Vector3(sin(a) * (r + p.z * fold), p.x, cos(a) * (r * 0.70 + p.z * fold) + 0.016))
			shades.append(c * clampf(1.0 + p.z * fold * 22.0, 0.5, 1.15))
		rows.append(row)
		tints.append(shades)
	sketch.surface(rows, tints, BodySketch.Stuff.CLOTH, false)
