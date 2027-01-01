class_name FigureClothes
extends RefCounted
## Clothes, legs, shoes and hands. Heights are metres for a figure of 1.80 m.
## Simple and bold, as a cartoon would draw it (choice of the user, 26 December 2026): few
## large clear shapes, smooth cloth, a broad edge at every hem and cuff, big boots and one
## second colour. No lacing, pleats, seams or little metal parts.

const LINEN := Color(0.68, 0.60, 0.46)
const BRASS := Color(0.50, 0.36, 0.13)
## Metres.
const WOMAN_SHOULDER: float = 0.008
## Widest part of the hips: height and half width of cloth over it, man and woman.
const HIP_AT: float = 0.915
const HIP_MAN: float = 0.176
const HIP_WOMAN: float = 0.176
## Half width of the waist under a belt or apron.
const WAIST_MAN: float = 0.130
const WAIST_WOMAN: float = 0.112
## Hem of a kirtle over the ground, half width there.
const KIRTLE_HEM: float = 0.135
const KIRTLE_WIDE: float = 0.255
## Hem and half width of the skirts of about 1890.
const LATE_SKIRT := Vector2(0.095, 0.280)
## Height of the coloured edge of a skirt, metres, and how far it stands out.
const HEM_BAND: float = 0.085
const HEM_OUT: float = 0.005
## Half height and thickness of a belt; half the size of its plain buckle.
const BELT := Vector2(0.034, 0.013)
const BUCKLE: float = 0.034
## Coloured strip down the breast: half width at the waist and at the neck.
const FRONT := Vector2(0.028, 0.072)
## The cuff turned back over the sleeve: height where it begins, how far it stands off there.
const CUFF := Vector2(1.000, 0.022)
## The shade of a hem that has no colour of its own.
const DARKER: float = 0.62
## The turned top of a boot is the lighter inside of the leather.
const BOOT_TOP: float = 1.9
## Thigh and seat under a skirt to the knee, as a share of their size.
const UNDER_SKIRT: float = 0.80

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
	var c: Color = look.main_color
	var trunk: Array[BodySketch.Ring] = _trunk(c, 1.0, 0.012, 0.022) if look.garment == FigureLook.Garment.DOUBLET else _trunk(c, 1.02, 0.008, 0.0)
	sketch.melt = FigureMelt.new(trunk, _upper_sleeve(1.0, c), 2.2)
	var long: bool = is_long(look)
	for side: float in [-1.0, 1.0]:
		_build_leg(side, long)
		_build_arm(side)
	match look.garment:
		FigureLook.Garment.DOUBLET:
			_build_doublet()
		FigureLook.Garment.TUNIC:
			_build_long_garment(0.58, 0.244, true)
		FigureLook.Garment.GOWN:
			_build_long_garment(0.15 if not look.rich else 0.085, 0.265 if not look.rich else 0.300, true)
		FigureLook.Garment.KIRTLE:
			_build_long_garment(KIRTLE_HEM, KIRTLE_WIDE, false)
			_build_front(1.085, 1.475, 0.008)
		FigureLook.Garment.HABIT:
			_build_long_garment(0.09, 0.268, false)
	if look.garment == FigureLook.Garment.HABIT:
		_build_habit_extras()
	_build_shirt()
	if look.apron:
		_build_apron()
	if look.cape:
		_build_cape()
	if look.breastplate or look.festive or look.rich:
		FigureFinery.new(self).build()


static func is_long(p_look: FigureLook) -> bool:
	return p_look.has_long_skirt()


static func _bell(x: float, wide: float) -> float:
	return exp(-x * x / (wide * wide))


## Long and simple: a full thigh, a small knee, the calf high and behind, a narrow ankle.
func _build_leg(side: float, hidden: bool) -> void:
	sketch.part = FigureRig.Part.LEG
	var hose: Color = look.hose_left if side < 0.0 else look.hose_right
	var slim: float = 0.92 if look.woman else 1.0
	var x: float = side * 0.098
	var rings: Array[BodySketch.Ring] = [
		BodySketch.ring(0.070, 0.033 * slim, 0.036, 0.036, hose * 0.9, 0.0, x, 0.012),
		BodySketch.ring(0.135, 0.031 * slim, 0.033, 0.036, hose, 0.0, x, 0.013),
		BodySketch.ring(0.225, 0.042 * slim, 0.038, 0.052, hose, 0.0, x, 0.012),
		BodySketch.ring(0.330, 0.056 * slim, 0.044, 0.068, hose, 0.0, x, 0.008),
		BodySketch.ring(0.400, 0.051 * slim, 0.045, 0.058, hose, 0.0, x, 0.003),
		BodySketch.ring(0.470, 0.045 * slim, 0.050, 0.044, hose, 0.0, side * 0.096, -0.002),
		BodySketch.ring(0.530, 0.050 * slim, 0.056, 0.046, hose, 0.0, side * 0.096, -0.002)]
	if hidden:
		# Under a long skirt nobody sees a knee: it ends in a point, so that it never comes through.
		rings[5] = BodySketch.ring(0.430, 0.030 * slim, 0.026, 0.036, hose, 0.0, x, 0.004)
		rings[6] = BodySketch.ring(0.455, 0.010, 0.010, 0.012, hose, 0.0, x, 0.006)
	else:
		rings.append_array([
			BodySketch.ring(0.640, 0.067, 0.076, 0.062, hose, 0.0, side * 0.096, -0.002),
			BodySketch.ring(0.760, 0.080 * _w, 0.091 * _w, 0.080, hose, 0.0, side * 0.094, 0.000),
			BodySketch.ring(0.850, 0.082 * _w, 0.092 * _w, 0.096 * _w, hose, 0.0, side * 0.090, 0.006),
			BodySketch.ring(0.920, 0.077 * _w, 0.086 * _w, 0.106 * _w, hose, 0.0, side * 0.080, 0.010),
			BodySketch.ring(0.985, 0.064 * _w, 0.080 * _w, 0.090 * _w, hose, 0.0, side * 0.070, 0.008)] as Array[BodySketch.Ring])
	if look.garment == FigureLook.Garment.TUNIC:
		slim_under(rings)
	sketch.loft(rings, 20, BodySketch.Stuff.CLOTH, false, 3)
	_build_shoe(side)


## Under a skirt to the knee thigh and seat are slimmer, so that they do not come through in a run.
static func slim_under(rings: Array[BodySketch.Ring]) -> void:
	for r: BodySketch.Ring in rings:
		var less: float = lerpf(1.0, UNDER_SKIRT, smoothstep(0.62, 0.76, r.at.y))
		r.wide *= less
		r.front *= less
		r.back *= less


## The boot in two clear pieces: the foot with the calf, and one broad top turned down.
func _build_shaft(side: float) -> void:
	var c: Color = look.leather
	var x: float = side * 0.098
	if look.tall_boots:
		sketch.part = FigureRig.Part.LEG
		sketch.loft([BodySketch.ring(0.060, 0.043, 0.052, 0.047, c, 0.0, x, 0.008), BodySketch.ring(0.120, 0.042, 0.045, 0.047, c, 0.0, x, 0.012), BodySketch.ring(0.200, 0.048, 0.046, 0.058, c, 0.0, x, 0.012), BodySketch.ring(0.330, 0.064, 0.053, 0.078, c, 0.0, x, 0.007)] as Array[BodySketch.Ring], 18, BodySketch.Stuff.LEATHER, false, 3)
		sketch.loft([BodySketch.ring(0.285, 0.064, 0.053, 0.076, c, 0.0, x, 0.008), BodySketch.ring(0.280, 0.074, 0.062, 0.086, c * BOOT_TOP, 0.0, x, 0.008), BodySketch.ring(0.375, 0.084, 0.071, 0.092, c * BOOT_TOP, 0.0, x, 0.005), BodySketch.ring(0.386, 0.079, 0.066, 0.086, c * BOOT_TOP, 0.0, x, 0.005),
				BodySketch.ring(0.372, 0.058, 0.048, 0.064, c * 0.6, 0.0, x, 0.005)] as Array[BodySketch.Ring], 20, BodySketch.Stuff.LEATHER)
		return
	sketch.part = FigureRig.Part.SHOE
	sketch.loft([BodySketch.ring(0.050, 0.043, 0.054, 0.047, c, 0.0, x, 0.008), BodySketch.ring(0.100, 0.041, 0.046, 0.046, c, 0.0, x, 0.012), BodySketch.ring(0.165, 0.044, 0.045, 0.050, c, 0.0, x, 0.013)] as Array[BodySketch.Ring], 18, BodySketch.Stuff.LEATHER)
	build_boot_top(x, 0.142, 0.205)


## The top of a short boot, turned down between these heights.
func build_boot_top(x: float, low: float, high: float) -> void:
	var c: Color = look.leather * BOOT_TOP
	sketch.loft([BodySketch.ring(low + 0.005, 0.044, 0.046, 0.050, c * 0.5, 0.0, x, 0.013), BodySketch.ring(low, 0.053, 0.054, 0.060, c, 0.0, x, 0.013), BodySketch.ring(high - 0.008, 0.058, 0.057, 0.065, c, 0.0, x, 0.012), BodySketch.ring(high, 0.054, 0.053, 0.061, c, 0.0, x, 0.012),
			BodySketch.ring(high - 0.012, 0.040, 0.037, 0.048, c * 0.3, 0.0, x, 0.012)] as Array[BodySketch.Ring], 18, BodySketch.Stuff.LEATHER)


## Short, round in front, over one thick dark sole.
func _build_shoe(side: float) -> void:
	_build_shaft(side)
	_build_foot(side, look.leather, look.leather * 0.42)


func _build_foot(side: float, c: Color, sole_color: Color) -> void:
	var x: float = side * 0.098
	sketch.part = FigureRig.Part.SHOE
	var turn := Basis(Vector3.RIGHT, -PI * 0.5)
	var foot: Array[BodySketch.Ring] = []
	# Along the foot, half width, sole, instep.
	for p: Array in [[0.054, 0.018, 0.024, 0.020], [0.044, 0.033, 0.030, 0.038], [0.014, 0.039, 0.032, 0.056], [-0.025, 0.040, 0.032, 0.060], [-0.068, 0.046, 0.032, 0.045], [-0.102, 0.050, 0.032, 0.036], [-0.130, 0.044, 0.030, 0.028], [-0.147, 0.029, 0.026, 0.016]]:
		foot.append(BodySketch.Ring.new(Vector3(x + side * 0.004, 0.048, p[0]), p[1], p[2], p[3], c, 0.0, turn))
	sketch.boxy = 2.4
	sketch.loft(foot, 16, BodySketch.Stuff.LEATHER, true, 2)
	var sole: Array[BodySketch.Ring] = []
	for p: Array in [[0.060, 0.020], [0.048, 0.037], [0.0, 0.041], [-0.05, 0.045], [-0.098, 0.054], [-0.134, 0.047], [-0.155, 0.027]]:
		sole.append(BodySketch.Ring.new(Vector3(x + side * 0.004, 0.012, p[0]), p[1], 0.012, 0.010, sole_color, 0.0, turn))
	sketch.loft(sole, 12, BodySketch.Stuff.LEATHER, true)
	sketch.boxy = 2.0


## Ribs, breast, shoulder blades and the slope of the shoulders, as rings.
func _trunk(c: Color, lowest: float, thick: float, collar: float) -> Array[BodySketch.Ring]:
	var belly: float = maxf(_w - 1.0, 0.0)
	var t: float = thick
	var w: float = _w
	var over: float = lerpf(1.0, _w, 0.7)
	var high: float = collar * 0.3
	# Height, half width, front, back: slopes from the neck over the shoulder, a chest, a waist, hips.
	var form: Array[Vector4] = [Vector4(lowest, 0.143 * w, 0.099 * w, 0.106 * w), Vector4(1.055, 0.128 * w, 0.095 * w + belly * 0.05, 0.088 * w), Vector4(1.110, 0.125 * w, 0.096 * w + belly * 0.05, 0.083 * w), Vector4(1.180, 0.134 * over, 0.101 * w, 0.090),
		Vector4(1.255, 0.147 * over, 0.108, 0.102), Vector4(1.320, 0.157, 0.110, 0.109), Vector4(1.375, 0.158, 0.099, 0.110), Vector4(1.415, 0.143, 0.083, 0.103), Vector4(1.447, 0.112, 0.069, 0.092), Vector4(1.474, 0.083, 0.058, 0.080), Vector4(1.495 + high, 0.066, 0.054, 0.068)]
	if look.woman:
		form = [Vector4(lowest, 0.140 * w, 0.094 * w, 0.108 * w), Vector4(1.055, 0.115 * w, 0.087 * w + belly * 0.05, 0.081 * w), Vector4(1.110, 0.107 * w, 0.086 * w + belly * 0.05, 0.075 * w), Vector4(1.180, 0.115 * over, 0.093 * w, 0.080),
			Vector4(1.255, 0.129 * over, 0.116, 0.090), Vector4(1.320, 0.139, 0.118, 0.098), Vector4(1.375, 0.138, 0.097, 0.100), Vector4(1.415, 0.125, 0.078, 0.094), Vector4(1.447, 0.100, 0.064, 0.084), Vector4(1.474, 0.077, 0.055, 0.073), Vector4(1.495 + high, 0.063, 0.052, 0.065)]
	if lowest > 1.01:  # it ends inside a skirt
		form[0] = Vector4(lowest, form[1].y * 0.92, form[1].z * 0.92, form[1].w * 0.92)
	var rings: Array[BodySketch.Ring] = []
	for p: Vector4 in form:
		var out: float = t * lerpf(1.0, 0.5, smoothstep(1.44, 1.49, p.x))
		rings.append(BodySketch.ring(p.x, p.y + out, p.z + t, p.w + t, c * lerpf(0.86, 1.0, smoothstep(1.02, 1.11, p.x))))
	for i: int in rings.size():
		rings[i].at.z = 0.012 * smoothstep(1.2, 1.45, rings[i].at.y)
	if collar > 0.0:
		rings.append(BodySketch.ring(1.500 + collar, 0.066 + t * 0.4, 0.060 + t * 0.6, 0.068 + t * 0.4, c * 1.1, 0.0, 0.0, 0.012))
		rings.append(BodySketch.ring(1.500 + collar - 0.004, 0.061 + t * 0.2, 0.055 + t * 0.4, 0.062 + t * 0.2, c * 0.5, 0.0, 0.0, 0.012))
	for r: BodySketch.Ring in rings:
		var y: float = r.at.y
		var waist: float = _bell(y - 1.090, 0.085)
		var up: float = _bell(y - 1.350, 0.060)
		if look.woman:
			# From the neck to the arm in one line.
			r.wide *= 1.0 - 0.050 * waist + 0.030 * up + 0.05 * _bell(y - 1.445, 0.026)
			r.front *= 1.0 - 0.060 * waist
			r.back *= 1.0 - 0.040 * waist
		else:
			r.wide *= 1.0 - 0.075 * waist + 0.045 * up
			r.front *= 1.0 - 0.090 * waist
			r.back *= 1.0 - 0.060 * waist
		r.color = c * (0.5 if r.color.v < c.v * 0.6 else 1.0)
	return rings


## Where the padded doublet is at this height and this far aside: z of its front or back.
func on_trunk(x: float, y: float, front: bool, thick: float = 0.012) -> float:
	const BOXY: float = 2.2
	var rings: Array[BodySketch.Ring] = _trunk(Color.BLACK, 1.0, thick, 0.022)
	var k: int = 0
	while k < rings.size() - 2 and rings[k + 1].at.y < y:
		k += 1
	var t: float = clampf(inverse_lerp(rings[k].at.y, rings[k + 1].at.y, y), 0.0, 1.0)
	var deep: float = lerpf(rings[k].front, rings[k + 1].front, t) if front else lerpf(rings[k].back, rings[k + 1].back, t)
	var share: float = minf(absf(x) / lerpf(rings[k].wide, rings[k + 1].wide, t), 1.0)
	return lerpf(rings[k].at.z, rings[k + 1].at.z, t) + deep * pow(1.0 - pow(share, BOXY), 1.0 / BOXY) * (-1.0 if front else 1.0)


## A strap over the shoulder that lies on the cloth everywhere. marks: the places it passes; cloth: how thick
## the clothes are; half: half its width; off: how far it lies over them. Low on the body it keeps to its marks.
func lay_strap(marks: Array[Vector3], cloth: float, half: float, off: float, stuff: int, color: Color) -> void:
	const BETWEEN: int = 4
	const LIES := Vector2(1.24, 1.33)
	var body := FigureMelt.new(_trunk(Color.BLACK, 1.0, cloth, 0.0), _shoulder_of(1.0, cloth), 2.2)
	var path: Array[Vector3] = []
	var outs: Array[Vector3] = []
	for i: int in (marks.size() - 1) * BETWEEN + 1:
		var k: int = mini(floori(float(i) / BETWEEN), marks.size() - 2)
		var p: Vector3 = marks[k].cubic_interpolate(marks[k + 1], marks[maxi(k - 1, 0)], marks[mini(k + 2, marks.size() - 1)], float(i) / BETWEEN - k)
		path.append(p.lerp(body.lift(p, off), smoothstep(LIES.x, LIES.y, p.y)))
		# Down at the belt it lies flat in front and behind, not edge on.
		outs.append(body.normal.lerp(Vector3.BACK * signf(p.z), 0.85 * smoothstep(1.24, 1.10, p.y)).normalized())
	sketch.part = FigureRig.Part.TORSO
	sketch.strap(path, outs, half, 0.006, stuff, color)


func _shoulder_of(side: float, _over: float) -> Array[BodySketch.Ring]:
	return _upper_sleeve(side, look.main_color)


func _build_doublet() -> void:
	sketch.part = FigureRig.Part.TORSO
	sketch.boxy = 2.2
	sketch.loft(_trunk(look.main_color, 1.0, 0.012, 0.022), 40, BodySketch.Stuff.CLOTH, false, 3)
	sketch.boxy = 2.0
	_build_skirt(0.850, 0.229, 1.045, look.second_color)
	if look.breastplate:
		return
	_build_belt(1.045, 0.134, 0.101, 0.098)
	_build_front(1.075, 1.505, 0.012)


## One smooth bell from the waist to the hem, with a broad edge in the second colour.
func _build_skirt(hem: float, hem_wide: float, waist: float, band: Color) -> void:
	var c: Color = look.main_color
	var out: float = hem_wide * lerpf(1.0, _w, 0.6)
	var top: float = hem + HEM_BAND
	var heights: Array[float] = [hem, top, top + 0.001]
	for t: float in [0.35, 0.50, 0.65, 0.78, 0.90, 1.0]:
		heights.append(maxf(lerpf(hem, waist, t), top + 0.002 + 0.01 * t))
	var rings: Array[BodySketch.Ring] = [BodySketch.ring(hem + 0.025, out * 0.86, out * 0.70, out * 0.80, band * 0.35)]
	for y: float in heights:
		var t: float = inverse_lerp(hem, waist, y)
		var is_band: bool = y <= top
		var size: float = _skirt_wide(y, hem, out) + (HEM_OUT if is_band else 0.0)
		rings.append(BodySketch.ring(y, size, size * lerpf(0.82, 0.78, t), size * lerpf(0.94, 0.84, t), band if is_band else c))
	sketch.part = FigureRig.Part.SKIRT
	sketch.loft(rings, 48, BodySketch.Stuff.CLOTH)


## One plain strip down the breast, wider towards the neck.
func _build_front(low: float, high: float, thick: float) -> void:
	const STEPS: int = 10
	var rows: Array[PackedVector3Array] = []
	var tints: Array[PackedColorArray] = []
	for k: int in STEPS + 1:
		var t: float = float(k) / STEPS
		var y: float = lerpf(low, high, t)
		# Under the collar it is no wider than the neck.
		var half: float = minf(lerpf(FRONT.x, FRONT.y, t * t), 0.060 if t > 0.9 else 1.0)
		var row := PackedVector3Array()
		var shades := PackedColorArray()
		for i: int in 9:
			var u: float = 1.0 - i / 4.0
			row.append(Vector3(u * half, y, on_trunk(u * half, y, true, thick) - (0.008 + 0.004 * t if absf(u) < 0.99 else -0.003)))
			shades.append(look.second_color)
		rows.append(row)
		tints.append(shades)
	sketch.part = FigureRig.Part.TORSO
	sketch.surface(rows, tints, BodySketch.Stuff.CLOTH, false)


## Broad, with a large square buckle.
func _build_belt(y: float, wide: float, front: float, back: float) -> void:
	var c: Color = look.leather * 1.5
	sketch.part = FigureRig.Part.TORSO
	sketch.boxy = 2.3
	var rings: Array[BodySketch.Ring] = []
	for p: Vector2 in [Vector2(-1.0, 0.0), Vector2(-0.90, 1.0), Vector2(0.90, 1.0), Vector2(1.0, 0.0)]:
		# Its lower edge lies over the beginning of the skirt.
		var skirt: float = _skirt_wide(y + p.x * BELT.x, 0.5, 1.0) / _w
		rings.append(BodySketch.ring(y + p.x * BELT.x, (maxf(wide, skirt) + p.y * BELT.y) * _w, (maxf(front, skirt * 0.79) + p.y * BELT.y) * _w, (maxf(back, skirt * 0.86) + p.y * BELT.y) * _w, c))
	sketch.loft(rings, 32, BodySketch.Stuff.LEATHER)
	var z: float = -(maxf(front, _skirt_wide(y - BELT.x * 0.5, 0.5, 1.0) / _w * 0.79) + BELT.y) * _w - 0.004
	var turn := Basis(Vector3.RIGHT, -PI * 0.5)
	sketch.boxy = 5.0
	for inside: bool in [false, true]:
		var half: float = BUCKLE * (0.55 if inside else 1.0)
		var tint: Color = c * 0.7 if inside else BRASS
		sketch.loft([BodySketch.Ring.new(Vector3(0, y, z + 0.006), half, half, half, tint, 0.0, turn), BodySketch.Ring.new(Vector3(0, y, z - (0.007 if inside else 0.003)), half, half, half, tint, 0.0, turn)] as Array[BodySketch.Ring], 38, BodySketch.Stuff.LEATHER if inside else BodySketch.Stuff.METAL, true)
	sketch.boxy = 2.0


func _waist() -> float:
	return (WAIST_WOMAN if look.woman else WAIST_MAN) * _w


## Half width of a skirt: over the round of the hips, then down to the hem almost straight.
func _skirt_wide(y: float, hem: float, hem_wide: float) -> float:
	var hip: float = minf((HIP_WOMAN if look.woman else HIP_MAN) * _w, hem_wide)
	if y > HIP_AT:
		var up: float = clampf((y - HIP_AT) / (1.058 - HIP_AT), 0.0, 1.0)
		return lerpf(hip, _waist(), up * up * (1.6 - 0.6 * up))
	return lerpf(hem_wide, hip, pow(clampf((y - hem) / (HIP_AT - hem), 0.0, 1.0), 0.85))


## Tunic, gown, kirtle and habit differ in length and width.
func _build_long_garment(hem: float, hem_wide: float, belted: bool, above: Color = look.main_color) -> void:
	sketch.part = FigureRig.Part.TORSO
	sketch.boxy = 2.2
	var trunk: Array[BodySketch.Ring] = _trunk(above, 1.02, 0.008, 0.0)
	for r: BodySketch.Ring in trunk:  # room for the throat
		r.front += 0.013 * smoothstep(1.45, 1.49, r.at.y)
	trunk.append(BodySketch.ring(1.500, 0.068, 0.071, 0.070, above * 0.5, 0.0, 0.0, 0.012))
	sketch.loft(trunk, 40, BodySketch.Stuff.CLOTH, false, 3)
	sketch.boxy = 2.0
	_build_skirt(hem, hem_wide, 1.058, _hem_color())
	if look.garment == FigureLook.Garment.GOWN and not look.rich:
		_build_front_edge(hem, hem_wide * lerpf(1.0, _w, 0.6), _waist())
	if belted and not look.apron and not look.rich:
		_build_belt(1.058, _waist() / _w + 0.004, 0.092 if look.woman else 0.098, 0.088 if look.woman else 0.094)
	if look.garment == FigureLook.Garment.TUNIC:
		_build_front(1.085, 1.475, 0.008)


## A friar has no second colour, only a darker hem.
func _hem_color() -> Color:
	return look.main_color * DARKER if look.garment == FigureLook.Garment.HABIT else look.second_color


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
	var down: Array[Vector3] = []
	var wide: Array[float] = []
	for i: int in 7:
		var y: float = lerpf(hem + 0.005, 1.05, i / 6.0)
		down.append(Vector3(0, y, -_skirt_wide(y, hem, wide_hem) * lerpf(0.82, 0.78, i / 6.0) - 0.006))
		wide.append(lerpf(0.040, 0.026, i / 6.0))
	sketch.rope(down, wide, 8, BodySketch.Stuff.FUR, fur, 0.4)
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


## One smooth sleeve from the neck to the wrist: a sloping shoulder, a slim elbow without
## any band, and a broad cuff turned back.
func _build_arm(side: float) -> void:
	sketch.part = FigureRig.Part.ARM
	var c: Color = look.main_color
	var rings: Array[BodySketch.Ring] = _upper_sleeve(side, c)
	rings.append_array(_lower_sleeve(side, c))
	var cuff: Array[BodySketch.Ring] = _cuff_over(rings, CUFF.x, CUFF.y * (0.6 if _has_wide_sleeves() else 1.0), _hem_color())
	_close_cuff(rings)
	sketch.loft(rings, 26, BodySketch.Stuff.CLOTH, false, 3)
	sketch.loft(cuff, 20, BodySketch.Stuff.CLOTH)
	_simple_hand(side)


## Rings of a cuff that lies turned back over the end of this sleeve, before it is closed.
## from: height of its upper edge; out: how far it stands off there.
func _cuff_over(sleeve: Array[BodySketch.Ring], from: float, out: float, c: Color) -> Array[BodySketch.Ring]:
	var end: float = sleeve[-1].at.y
	var rings: Array[BodySketch.Ring] = []
	# Height, how far off: the inside of the upper edge, down to the wrist and in again.
	for p: Vector2 in [Vector2(from - 0.012, 0.0), Vector2(from, out), Vector2(lerpf(from, end, 0.5), out * 0.75 + 0.002), Vector2(end - 0.005, 0.006), Vector2(end - 0.011, 0.003), Vector2(end - 0.005, -0.005)]:
		var k: int = sleeve.size() - 2
		while k > 0 and sleeve[k].at.y < p.x:
			k -= 1
		var a: BodySketch.Ring = sleeve[k]
		var b: BodySketch.Ring = sleeve[k + 1]
		var t: float = inverse_lerp(a.at.y, b.at.y, p.x)
		rings.append(BodySketch.Ring.new(a.at.lerp(b.at, t), lerpf(a.wide, b.wide, t) + p.y, lerpf(a.front, b.front, t) + p.y, lerpf(a.back, b.back, t) + p.y, c, 0.0, b.turn))
	return rings


func _has_wide_sleeves() -> bool:
	return look.garment == FigureLook.Garment.GOWN or look.garment == FigureLook.Garment.HABIT


func _slim() -> float:
	return (0.74 if look.woman else 0.92) * lerpf(1.0, _w, 0.35)


## From inside the chest over the shoulder to the elbow.
func _upper_sleeve(side: float, c: Color) -> Array[BodySketch.Ring]:
	var way: Array[Vector3] = [Vector3(0.080, 1.392, 0.010), Vector3(0.118, 1.390, 0.010), Vector3(0.150, 1.368, 0.010), Vector3(0.174, 1.325, 0.011), Vector3(0.189, 1.270, 0.013), Vector3(0.198, 1.210, 0.016), Vector3(0.204, 1.150, 0.018)]
	var size: Array[Vector2] = [Vector2(0.050, 0.060), Vector2(0.060, 0.068), Vector2(0.064, 0.070), Vector2(0.060, 0.066), Vector2(0.053, 0.059), Vector2(0.047, 0.052), Vector2(0.043, 0.048)]
	if look.woman:
		for i: int in way.size():
			way[i].x -= WOMAN_SHOULDER * smoothstep(1.15, 1.35, way[i].y)
	return _sleeve(way, size, side, c, _slim(), 1.0)


func _lower_sleeve(side: float, c: Color) -> Array[BodySketch.Ring]:
	var way: Array[Vector3] = [Vector3(0.208, 1.090, 0.016), Vector3(0.213, 1.030, 0.012), Vector3(0.219, 0.965, 0.008), Vector3(0.222, 0.905, 0.005)]
	var size: Array[Vector2] = [Vector2(0.045, 0.049), Vector2(0.042, 0.046), Vector2(0.035, 0.038), Vector2(0.029, 0.032)]
	if _has_wide_sleeves():
		size = [Vector2(0.050, 0.060), Vector2(0.053, 0.070), Vector2(0.058, 0.086), Vector2(0.061, 0.096)]
	return _sleeve(way, size, side, c, _slim(), 1.0)


## Palm, four fingers side by side, a thumb. Nothing is spread, whatever the hand does.
func _simple_hand(side: float) -> void:
	var small: float = FigureBuild.hand(look)
	var wrist: Vector3 = FigureRig.JOINTS[FigureRig.HAND_R]
	var skin := Color(look.skin, 0.42)
	var put := func(p: Vector3) -> Vector3: return (wrist + (p - wrist) * small) * Vector3(side, 1, 1)
	sketch.boxy = 2.6
	sketch.part = FigureRig.Part.PALM
	var palm: Array[BodySketch.Ring] = []
	# Height, middle, half as thick, to the front, to the back.
	for p: Array in [[0.806, 0.2235, 0.0090, 0.0360, 0.0340], [0.822, 0.2230, 0.0130, 0.0385, 0.0350], [0.848, 0.2225, 0.0155, 0.0370, 0.0335], [0.872, 0.2220, 0.0170, 0.0300, 0.0280], [0.892, 0.2220, 0.0165, 0.0215, 0.0215], [0.912, 0.2215, 0.0145, 0.0175, 0.0175], [0.930, 0.2210, 0.0100, 0.0120, 0.0120]]:
		palm.append(BodySketch.Ring.new(put.call(Vector3(p[1], p[0], 0.0)), p[2] * small, p[3] * small, p[4] * small, skin))
	sketch.loft(palm, 18, BodySketch.Stuff.SKIN, true, 2)
	sketch.boxy = 2.0
	sketch.part = FigureRig.Part.HAND
	# Where each finger lies, where it ends, how thick it is.
	for f: Vector3 in [Vector3(-0.0275, 0.728, 0.0102), Vector3(-0.0092, 0.718, 0.0106), Vector3(0.0090, 0.725, 0.0102), Vector3(0.0262, 0.744, 0.0090)]:
		var line: Array[Vector3] = []
		var thick: Array[float] = []
		# Enough rings that each of the three joints bends round.
		for high: float in [0.826, 0.808, 0.793, 0.783, 0.775, 0.764, 0.756, 0.748, 0.740]:
			if high > f.y + 0.014:
				var down: float = inverse_lerp(0.826, 0.728, high)
				line.append(put.call(Vector3(0.2235 + 0.0012 * sin(down * PI) - 0.0018 * down, high, f.x * (1.0 - 0.09 * down))))
				thick.append(f.z * small * (1.0 - 0.10 * down))
		line.append_array([put.call(Vector3(0.2215, f.y + 0.010, f.x * 0.90)), put.call(Vector3(0.2210, f.y + 0.003, f.x * 0.90))])
		thick.append_array([f.z * small * 0.86, f.z * small * 0.55])
		sketch.rope(line, thick, 10, BodySketch.Stuff.SKIN, skin)
	sketch.part = FigureRig.Part.THUMB
	sketch.rope([put.call(Vector3(0.216, 0.880, -0.012)), put.call(Vector3(0.211, 0.856, -0.029)), put.call(Vector3(0.2085, 0.838, -0.0375)), put.call(Vector3(0.207, 0.830, -0.040)), put.call(Vector3(0.2062, 0.820, -0.042)), put.call(Vector3(0.206, 0.806, -0.043)), put.call(Vector3(0.206, 0.799, -0.043))], [0.0120 * small, 0.0140 * small, 0.0130 * small, 0.0122 * small, 0.0112 * small, 0.0100 * small, 0.0060 * small], 10, BodySketch.Stuff.SKIN, skin, 1.0, 2)


func _close_cuff(rings: Array[BodySketch.Ring]) -> void:
	var last: BodySketch.Ring = rings[-1]
	rings.append(BodySketch.Ring.new(last.at + Vector3.UP * 0.004, last.wide * 0.85, last.front * 0.85, last.back * 0.85, last.color * 0.35, 0.0, last.turn))
	# Closed round the arm: nobody looks into the sleeve.
	rings.append(BodySketch.Ring.new(last.at + Vector3.UP * 0.010, last.wide * 0.30, last.front * 0.30, last.back * 0.30, last.color * 0.25, 0.0, last.turn))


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


## Collar of the shirt: one broad stand-up band.
func _build_shirt() -> void:
	if look.garment not in [FigureLook.Garment.DOUBLET, FigureLook.Garment.TUNIC, FigureLook.Garment.KIRTLE]:
		return
	sketch.part = FigureRig.Part.NECKLINE
	sketch.loft([BodySketch.ring(1.468, 0.074, 0.060, 0.078, LINEN, 0.0, 0.0, 0.012), BodySketch.ring(1.500, 0.087, 0.081, 0.088, LINEN, 0.0, 0.0, 0.010), BodySketch.ring(1.532, 0.092, 0.090, 0.092, LINEN, 0.0, 0.0, 0.006),
			BodySketch.ring(1.536, 0.069, 0.067, 0.069, LINEN, 0.0, 0.0, 0.006), BodySketch.ring(1.495, 0.060, 0.056, 0.060, LINEN * 0.4, 0.0, 0.0, 0.010)], 30, BodySketch.Stuff.LINEN)


## A smooth apron, tied behind.
func _build_apron() -> void:
	var c: Color = look.apron_color if look.is_late() else look.second_color
	var low: float = 0.30 if look.woman else 0.50
	var hem: Vector2 = (LATE_SKIRT if look.is_late() else Vector2(KIRTLE_HEM, KIRTLE_WIDE)) if look.woman else (Vector2(0.58, 0.244) if look.garment == FigureLook.Garment.TUNIC else Vector2(0.85, 0.229))
	var waist: float = _waist()
	var rows: Array[PackedVector3Array] = []
	var tints: Array[PackedColorArray] = []
	sketch.part = FigureRig.Part.SKIRT
	var columns: int = sketch.sides(24)
	var steps: int = maxi(int(14 * sketch.detail), 6)
	for k: int in steps + 1:
		var t: float = float(k) / steps
		var y: float = lerpf(low, 1.066, t)
		var under: float = _skirt_wide(y, hem.x, hem.y * lerpf(1.0, _w, 0.6)) + lerpf(0.030, 0.012, t) + apron_out
		var row := PackedVector3Array()
		var shades := PackedColorArray()
		for i: int in columns + 1:
			var u: float = 1.0 - 2.0 * i / columns
			var a: float = PI - u * lerpf(0.80, 0.86, t)
			row.append(Vector3(sin(a) * under, y, cos(a) * under * 0.82))
			shades.append(c)
		rows.append(row)
		tints.append(shades)
	sketch.surface(rows, tints, BodySketch.Stuff.LINEN, false)
	sketch.part = FigureRig.Part.TORSO
	waist += apron_out
	var band: Array[BodySketch.Ring] = []
	for p: Vector2 in [Vector2(1.044, 0.002), Vector2(1.046, 0.011), Vector2(1.084, 0.009), Vector2(1.086, 0.0)]:
		band.append(BodySketch.ring(p.x, waist + p.y, waist * 0.82 + p.y, waist * 0.80 + p.y, c))
	sketch.loft(band, 28, BodySketch.Stuff.LINEN)
	# Bow and two ends.
	var knot := Vector3(0.0, 1.065, waist * 0.80 + 0.016)
	for side: float in [-1.0, 1.0]:
		sketch.part = FigureRig.HIPS
		sketch.rope([knot, knot + Vector3(side * 0.045, 0.022, 0.012), knot + Vector3(side * 0.078, 0.004, 0.010), knot + Vector3(side * 0.045, -0.014, 0.010), knot], [0.007, 0.015, 0.017, 0.013, 0.006], 6, BodySketch.Stuff.LINEN, c, 0.35)
		sketch.part = FigureRig.Part.SKIRT
		sketch.rope([knot, knot + Vector3(side * 0.020, -0.10, 0.034), knot + Vector3(side * 0.036, -0.27, 0.052)], [0.008, 0.016, 0.022], 6, BodySketch.Stuff.LINEN, c, 0.18)


## Short cape for townspeople: it hangs smooth from the shoulders, with a broad edge.
func _build_cape() -> void:
	sketch.part = FigureRig.Part.CAPE_CLOTH
	var rows: Array[PackedVector3Array] = []
	var tints: Array[PackedColorArray] = []
	var columns: int = sketch.sides(40)
	# Height, half width.
	for p: Vector2 in [Vector2(0.720, 0.335), Vector2(0.800, 0.330), Vector2(0.801, 0.325), Vector2(0.92, 0.315), Vector2(1.05, 0.305), Vector2(1.18, 0.294), Vector2(1.30, 0.276), Vector2(1.385, 0.248), Vector2(1.440, 0.186), Vector2(1.478, 0.120), Vector2(1.500, 0.088)]:
		var row := PackedVector3Array()
		var shades := PackedColorArray()
		for i: int in columns + 1:
			var a: float = lerpf(-2.35, 2.35, float(i) / columns)
			var r: float = p.y * lerpf(1.0, _w, 0.6)
			row.append(Vector3(sin(a) * r, p.x, cos(a) * r * 0.70 + 0.016))
			shades.append(look.lining_color if p.x <= 0.8 else look.cloak_color)
		rows.append(row)
		tints.append(shades)
	sketch.surface(rows, tints, BodySketch.Stuff.CLOTH, false)
