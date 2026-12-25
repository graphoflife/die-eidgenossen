class_name FigureClothes1890
extends FigureClothes
## Clothes of the winter of 1892/93: shirt and braces, waistcoat, wool jacket,
## trousers or knickerbockers, long skirts, knitted things, nailed boots.
## What is documented and what is only plausible: docs/HISTORY.md.

const SHIRT := Color(0.58, 0.54, 0.46)
const COLLAR := Color(0.70, 0.68, 0.63)
const HORN := Color(0.085, 0.060, 0.040)
const NAIL := Color(0.20, 0.19, 0.18)
## Thickness over the body, metres: shirt, waistcoat, jacket, coat.
const THIN: float = 0.006
const VEST: float = 0.012
const THICK: float = 0.020
const HEAVY: float = 0.026
## Way of a sleeve and its half width aside and in depth.
const MAN_SHOULDER: float = 0.013
## Half width and half length of a snowshoe, metres.
const HOOP := Vector2(0.135, 0.185)
const ASH := Color(0.330, 0.215, 0.115)
const CORD := Color(0.250, 0.200, 0.135)
const UPPER_WAY: Array[Vector3] = [Vector3(0.112, 1.406, 0.010), Vector3(0.136, 1.402, 0.010), Vector3(0.166, 1.382, 0.010), Vector3(0.187, 1.336, 0.011), Vector3(0.194, 1.280, 0.013), Vector3(0.200, 1.210, 0.016), Vector3(0.204, 1.147, 0.018)]
const UPPER_SIZE: Array[Vector2] = [Vector2(0.050, 0.062), Vector2(0.060, 0.070), Vector2(0.066, 0.071), Vector2(0.061, 0.067), Vector2(0.055, 0.061), Vector2(0.050, 0.056), Vector2(0.047, 0.052)]
const LOWER_WAY: Array[Vector3] = [Vector3(0.209, 1.085, 0.016), Vector3(0.214, 1.020, 0.012), Vector3(0.219, 0.950, 0.007), Vector3(0.222, 0.905, 0.004)]
const LOWER_SIZE: Array[Vector2] = [Vector2(0.046, 0.051), Vector2(0.042, 0.046), Vector2(0.036, 0.040), Vector2(0.034, 0.037)]


func build() -> void:
	for side: float in [-1.0, 1.0]:
		if look.woman:
			_build_leg(side, true)
		else:
			_build_trouser(side)
		_build_sleeve(side)
		_build_hand(side)
	match look.garment:
		FigureLook.Garment.SHIRT:
			_build_shirt_body()
			_build_braces()
		FigureLook.Garment.WAISTCOAT:
			_build_shirt_body()
			_build_waistcoat()
		FigureLook.Garment.JACKET:
			_build_jacket(0.800, THICK)
		FigureLook.Garment.GREATCOAT:
			_build_jacket(0.480, HEAVY)
		FigureLook.Garment.SKIRT:
			_build_long_garment(0.095, 0.300, 0.034, false, look.second_color)
			_build_waistband()
		FigureLook.Garment.KNIT_JACKET:
			_build_long_garment(0.095, 0.300, 0.034, false, look.second_color)
			_build_over_hips(look.top_color, 0.905, 0.017, BodySketch.Stuff.KNIT)
			_build_front_line(1.02, 0.017)
			_build_buttons(1.02, 1.42, 7, 0.017)
		FigureLook.Garment.WINTER_COAT:
			_build_long_garment(0.095, 0.300, 0.034, false, look.second_color)
			_build_over_hips(look.top_color, 0.620, 0.021, BodySketch.Stuff.CLOTH)
			_build_front_line(1.02, 0.021)
			_build_buttons(1.02, 1.42, 6, 0.021)
			_build_collar_roll(look.trim_color, 0.023, BodySketch.Stuff.FUR)
	if look.scarf:
		_build_scarf()
	elif look.garment != FigureLook.Garment.WINTER_COAT:
		_build_neck()
	if look.shawl:
		_build_shawl()
	if look.apron:
		apron_out = 0.0 if not look.woman or look.garment == FigureLook.Garment.SKIRT else 0.017
		_build_apron()


# ---- legs ----

func _build_trouser(side: float) -> void:
	sketch.part = FigureRig.Part.LEG
	var c: Color = look.hose_left
	var x: float = side * 0.098
	var short: bool = look.legs == FigureLook.Legs.KNICKERBOCKERS
	var rings: Array[BodySketch.Ring] = []
	if short:
		_build_stocking(side)
		rings.assign([
			BodySketch.ring(0.418, 0.058, 0.052, 0.062, c * 0.5, 0.0, x, 0.004),
			BodySketch.ring(0.414, 0.063, 0.057, 0.067, c * 0.8, 0.0, x, 0.004),
			BodySketch.ring(0.440, 0.064, 0.059, 0.066, c * 0.9, 0.0, x, 0.003),
			BodySketch.ring(0.462, 0.080, 0.078, 0.080, c, 0.006, x, 0.0),
			BodySketch.ring(0.520, 0.085, 0.086, 0.082, c, 0.005, side * 0.097, -0.003),
			BodySketch.ring(0.620, 0.085, 0.089, 0.080, c, 0.003, side * 0.096, 0.0)])
	elif look.gaiters:  # tucked in
		_build_stocking(side)
		rings.assign([
			BodySketch.ring(0.360, 0.050, 0.046, 0.058, c * 0.6, 0.0, x, 0.004),
			BodySketch.ring(0.385, 0.060, 0.054, 0.066, c * 0.8, 0.0, x, 0.004),
			BodySketch.ring(0.425, 0.074, 0.072, 0.076, c, 0.003, x, 0.002),
			BodySketch.ring(0.500, 0.076, 0.080, 0.073, c, 0.003, side * 0.096, -0.002),
			BodySketch.ring(0.600, 0.078, 0.084, 0.074, c, 0.0, side * 0.096, 0.0)])
	else:
		rings.assign([
			BodySketch.ring(0.112, 0.056, 0.066, 0.060, c * 0.4, 0.0, x, 0.006),
			BodySketch.ring(0.104, 0.063, 0.074, 0.066, c.lerp(DUST * 0.5, 0.35), 0.0, x, 0.006),
			BodySketch.ring(0.180, 0.062, 0.068, 0.066, c.lerp(DUST * 0.5, 0.15), 0.0, x, 0.007),
			BodySketch.ring(0.300, 0.066, 0.064, 0.074, c, 0.0, x, 0.006),
			BodySketch.ring(0.420, 0.067, 0.066, 0.071, c, 0.0, x, 0.002),
			BodySketch.ring(0.500, 0.068, 0.073, 0.064, c, 0.0, side * 0.096, -0.002),
			BodySketch.ring(0.600, 0.074, 0.080, 0.070, c, 0.0, side * 0.096, 0.0)])
	rings.append_array([
		BodySketch.ring(0.720, 0.085, 0.092, 0.083, c, 0.0, side * 0.094, 0.001),
		BodySketch.ring(0.830, 0.093 * _w, 0.095 * _w, 0.098 * _w, c, 0.0, side * 0.090, 0.006),
		BodySketch.ring(0.920, 0.093 * _w, 0.092 * _w, 0.121 * _w, c, 0.0, side * 0.080, 0.009),
		BodySketch.ring(1.000, 0.086 * _w, 0.092 * _w, 0.106 * _w, c, 0.0, side * 0.070, 0.007),
		BodySketch.ring(1.055, 0.078 * _w, 0.100 * _w, 0.096 * _w, c * 0.95, 0.0, side * 0.066, 0.004)] as Array[BodySketch.Ring])
	sketch.fold_count = 9
	sketch.fold_start = side
	sketch.creases = func(p: Vector3, a: float, _t: float) -> float:
		var d: float = 0.0055 * _bell(p.y - 0.480, 0.070) * sin(p.y * 120.0 + side * a * 1.5)
		d += 0.0050 * _bell(p.y - 0.165, 0.060) * sin(p.y * 130.0 + a * 1.3) * (0.0 if short or look.gaiters else 1.0)
		return d + 0.0035 * smoothstep(0.62, 0.80, p.y) * sin(p.y * 62.0 + a * side * 2.0 + 1.0)
	sketch.loft(rings, 22, BodySketch.Stuff.CLOTH, false, 3)
	sketch.creases = Callable()
	_build_shoe(side)
	if look.gaiters:
		_build_gaiter(side)


## Long knitted wool stockings.
func _build_stocking(side: float) -> void:
	var c: Color = look.hose_right
	sketch.loft([
		BodySketch.ring(0.150, 0.036, 0.040, 0.043, c * 0.9, 0.0, side * 0.098, 0.012),
		BodySketch.ring(0.215, 0.042, 0.041, 0.050, c, 0.0, side * 0.098, 0.010),
		BodySketch.ring(0.310, 0.059, 0.050, 0.069, c, 0.0, side * 0.099, 0.008),
		BodySketch.ring(0.385, 0.060, 0.052, 0.069, c, 0.0, side * 0.098, 0.004),
		BodySketch.ring(0.450, 0.055, 0.054, 0.056, c, 0.0, side * 0.096, 0.0)], 20, BodySketch.Stuff.KNIT, false, 3)


## Heavy wool cloth, buttoned outside, with a strap under the boot.
func _build_gaiter(side: float) -> void:
	sketch.part = FigureRig.Part.LEG
	var c: Color = look.trim_color
	var x: float = side * 0.098
	sketch.creases = func(p: Vector3, a: float, _t: float) -> float: return 0.0035 * _bell(p.y - 0.170, 0.060) * sin(p.y * 170.0 + a + side)
	sketch.loft([
		BodySketch.ring(0.066, 0.055, 0.080, 0.062, c.lerp(DUST, 0.10), 0.0, x, 0.006),
		BodySketch.ring(0.115, 0.053, 0.064, 0.060, c, 0.0, x, 0.010),
		BodySketch.ring(0.215, 0.056, 0.057, 0.064, c, 0.0, x, 0.010),
		BodySketch.ring(0.310, 0.069, 0.060, 0.079, c, 0.0, x, 0.008),
		BodySketch.ring(0.392, 0.070, 0.062, 0.078, c, 0.0, x, 0.004),
		BodySketch.ring(0.390, 0.064, 0.056, 0.072, c * 0.5, 0.0, x, 0.004)], 20, BodySketch.Stuff.CLOTH, false, 3)
	sketch.creases = Callable()
	for i: int in (6 if look.fine else 0):
		var y: float = 0.12 + i * 0.048
		sketch.ball(Vector3(x + side * (0.055 + 0.015 * smoothstep(0.2, 0.33, y)), y, -0.012), Vector3(0.003, 0.0055, 0.0055), 6, BodySketch.Stuff.METAL, HORN)


## Ankle boot with laces.
func _build_shaft(side: float) -> void:
	var c: Color = look.leather
	var x: float = side * 0.098
	sketch.part = FigureRig.Part.SHOE
	sketch.creases = func(p: Vector3, a: float, _t: float) -> float: return 0.0028 * _bell(p.y - 0.120, 0.035) * sin(p.y * 200.0 + a)
	sketch.loft([
		BodySketch.ring(0.056, 0.043, 0.066, 0.051, c.lerp(DUST, 0.12), 0.0, x, 0.010),
		BodySketch.ring(0.100, 0.043, 0.056, 0.051, c, 0.0, x, 0.012),
		BodySketch.ring(0.150, 0.044, 0.047, 0.051, c, 0.0, x, 0.012),
		BodySketch.ring(0.198, 0.047, 0.046, 0.054, c * 1.1, 0.0, x, 0.011),
		BodySketch.ring(0.203, 0.043, 0.042, 0.050, c * 0.5, 0.0, x, 0.011)], 18, BodySketch.Stuff.LEATHER, false, 2)
	sketch.creases = Callable()
	for i: int in (5 if look.fine and not look.gaiters else 0):
		var y: float = 0.098 + i * 0.021
		var z: float = 0.012 - lerpf(0.0600, 0.0490, i / 4.0)
		sketch.rope([Vector3(x - 0.014, y, z + 0.004), Vector3(x, y + 0.004, z - 0.002), Vector3(x + 0.014, y, z + 0.004)], [0.0018, 0.0022, 0.0018], 5, BodySketch.Stuff.LEATHER, HORN, 1.0)


func _build_shoe(side: float) -> void:
	super(side)
	if look.snowshoes:
		_build_snowshoe(side)
	# Heel, and hobnails round the edge of the sole.
	var x: float = side * 0.098
	var turn := Basis(Vector3.RIGHT, -PI * 0.5)
	sketch.loft([BodySketch.Ring.new(Vector3(x, 0.010, 0.066), 0.024, 0.012, 0.010, look.leather * 0.35, 0.0, turn), BodySketch.Ring.new(Vector3(x, 0.010, 0.040), 0.037, 0.012, 0.010, look.leather * 0.35, 0.0, turn), BodySketch.Ring.new(Vector3(x, 0.010, 0.006), 0.036, 0.012, 0.010, look.leather * 0.35, 0.0, turn)], 10, BodySketch.Stuff.LEATHER, true)
	if not look.fine:
		return
	for p: Vector2 in [Vector2(-0.050, 0.037), Vector2(-0.080, 0.045), Vector2(-0.110, 0.050), Vector2(-0.140, 0.047), Vector2(-0.168, 0.037), Vector2(-0.192, 0.024)]:
		for edge: float in [-1.0, 1.0]:
			sketch.ball(Vector3(x + side * 0.006 + edge * p.y, 0.007, p.x), Vector3(0.004, 0.005, 0.005), 6, BodySketch.Stuff.METAL, NAIL)


## A bent hoop of ash wood with a net of cords, bound over the boot. The hoops
## stand a little outwards, so that they pass each other.
func _build_snowshoe(side: float) -> void:
	sketch.part = FigureRig.FOOT_L if side < 0.0 else FigureRig.FOOT_R
	var middle := Vector3(side * 0.150, 0.004, -0.050)
	var hoop: Array[Vector3] = []
	var thick: Array[float] = []
	for i: int in 21:
		var a: float = TAU * i / 20.0
		hoop.append(middle + Vector3(sin(a) * HOOP.x, 0.0, cos(a) * HOOP.y))
		thick.append(0.0085)
	sketch.rope(hoop, thick, 6, BodySketch.Stuff.LEATHER, ASH)
	for i: int in 5:
		var t: float = (i - 2) / 2.6
		var reach: float = sqrt(1.0 - t * t)
		for way: Vector3 in [Vector3(HOOP.x * reach, 0.0, 0.0), Vector3(0.0, 0.0, HOOP.y * reach)]:
			var at: Vector3 = middle + (Vector3(0.0, 0.0, t * HOOP.y) if way.x > 0.0 else Vector3(t * HOOP.x, 0.0, 0.0))
			sketch.rope([at - way, at + way], [0.0032, 0.0032], 4, BodySketch.Stuff.LEATHER, CORD)
	# The strap over the instep.
	var x: float = side * 0.102
	sketch.rope([Vector3(x - 0.058, 0.006, -0.075), Vector3(x - 0.046, 0.055, -0.070), Vector3(x, 0.082, -0.062), Vector3(x + 0.046, 0.055, -0.070), Vector3(x + 0.058, 0.006, -0.075)], [0.006, 0.006, 0.006, 0.006, 0.006], 5, BodySketch.Stuff.LEATHER, look.leather)


# ---- arms ----

func _over() -> float:
	match look.garment:
		FigureLook.Garment.JACKET, FigureLook.Garment.KNIT_JACKET:
			return 0.007
		FigureLook.Garment.GREATCOAT, FigureLook.Garment.WINTER_COAT:
			return 0.011
	return 0.0


func _sleeve_color() -> Color:
	match look.garment:
		FigureLook.Garment.JACKET, FigureLook.Garment.GREATCOAT:
			return look.main_color
		FigureLook.Garment.KNIT_JACKET, FigureLook.Garment.WINTER_COAT:
			return look.top_color
	return look.second_color


func _build_sleeve(side: float) -> void:
	sketch.part = FigureRig.Part.ARM
	var c: Color = _sleeve_color()
	var over: float = _over()
	var slim: float = 0.80 if look.woman else 0.94
	var stuff: int = BodySketch.Stuff.CLOTH
	if look.garment == FigureLook.Garment.KNIT_JACKET:
		stuff = BodySketch.Stuff.KNIT
	elif over == 0.0:
		stuff = BodySketch.Stuff.LINEN
	var way: Array[Vector3] = UPPER_WAY.duplicate()
	var size: Array[Vector2] = UPPER_SIZE.duplicate()
	if not look.rolled_sleeves:
		way.append_array(LOWER_WAY)
		size.append_array(LOWER_SIZE)
	for i: int in way.size():
		size[i] += Vector2(over, over) * smoothstep(1.41, 1.34, way[i].y)
		if not look.woman:  # no padding: the seam follows the shoulder
			way[i].x -= MAN_SHOULDER * smoothstep(1.15, 1.33, way[i].y)
			way[i].y -= 0.007 * smoothstep(1.33, 1.38, way[i].y)
			size[i] *= 1.0 - 0.07 * smoothstep(1.25, 1.33, way[i].y)
		if look.woman:
			way[i].x -= WOMAN_SHOULDER * smoothstep(1.15, 1.35, way[i].y)
			# Sleeves of 1893 are gathered full at the shoulder.
			size[i] *= 1.0 + 0.20 * _bell(way[i].y - 1.345, 0.055)
	if look.rolled_sleeves:
		# Turned over twice above the elbow.
		for p: Vector2 in [Vector2(1.176, 0.0045), Vector2(1.150, 0.0080), Vector2(1.128, 0.0060), Vector2(1.130, -0.0060)]:
			way.append(Vector3(0.203, p.x, 0.0175))
			size.append(Vector2(0.047, 0.052) + Vector2(p.y, p.y))
		way.remove_at(6)
		size.remove_at(6)
		_build_bare_arm(side)
	var rings: Array[BodySketch.Ring] = _sleeve(way, size, side, c, slim * lerpf(1.0, _w, 0.35), 1.0)
	if not look.rolled_sleeves:
		_close_cuff(rings)
	sketch.creases = _arm_creases.bind(side)
	sketch.loft(rings, 22, stuff, false, 3)
	sketch.creases = Callable()
	if over > 0.0 and not look.woman:  # the shirt looks out
		sketch.loft(_sleeve([Vector3(0.222, 0.912, 0.004), Vector3(0.222, 0.893, 0.003), Vector3(0.222, 0.890, 0.003)], [Vector2(0.032, 0.035), Vector2(0.032, 0.035), Vector2(0.027, 0.030)], side, COLLAR, 1.0, 1.0), 16, BodySketch.Stuff.LINEN)


func _build_bare_arm(side: float) -> void:
	var c := Color(look.skin.r, look.skin.g, look.skin.b, 0.42)
	sketch.loft(_sleeve([Vector3(0.203, 1.165, 0.018), Vector3(0.205, 1.120, 0.018), Vector3(0.209, 1.070, 0.015), Vector3(0.214, 1.010, 0.011), Vector3(0.219, 0.945, 0.006), Vector3(0.222, 0.905, 0.004), Vector3(0.222, 0.885, 0.003)],
			[Vector2(0.040, 0.044), Vector2(0.042, 0.047), Vector2(0.041, 0.047), Vector2(0.035, 0.040), Vector2(0.026, 0.031), Vector2(0.023, 0.029), Vector2(0.022, 0.028)], side, c, 0.92 if look.woman else 1.0, 1.0), 18, BodySketch.Stuff.SKIN, false, 3)


func _build_hand(side: float) -> void:
	if look.mittens:
		_build_mitten(side)
		return
	sketch.part = FigureRig.Part.ARM
	var shape := StringName(("woman" if look.woman else "man") + ("" if look.fine else "_simple"))
	var small: float = 0.92 if look.woman else 1.0
	sketch.hand(FigureParts.shared().hands[shape], look.skin, side < 0.0, Transform3D(Basis.from_scale(Vector3.ONE * small), FigureRig.JOINTS[FigureRig.HAND_R] * (1.0 - small)))


## Knitted: one bag for the fingers, one for the thumb, a ribbed cuff over the sleeve.
func _build_mitten(side: float) -> void:
	var c: Color = look.mitten_color
	var s: float = 0.92 if look.woman else 1.0
	sketch.part = FigureRig.Part.HAND
	var rings: Array[BodySketch.Ring] = []
	for p: Array in [[0.902, 0.030, 0.034, 0.0], [0.880, 0.026, 0.038, 0.0], [0.850, 0.026, 0.047, -0.001], [0.815, 0.025, 0.049, -0.002], [0.780, 0.023, 0.045, -0.002], [0.748, 0.019, 0.036, -0.002], [0.728, 0.011, 0.022, -0.002]]:
		rings.append(BodySketch.ring(p[0], p[1] * s, p[2] * s, p[2] * s, c, 0.0, side * 0.224, p[3]))
	rings.reverse()
	sketch.loft(rings, 16, BodySketch.Stuff.KNIT, true, 2)
	sketch.part = FigureRig.THUMB_L if side < 0.0 else FigureRig.THUMB_R
	sketch.rope([Vector3(side * 0.218, 0.872, -0.018), Vector3(side * 0.211, 0.850, -0.040), Vector3(side * 0.207, 0.826, -0.054), Vector3(side * 0.206, 0.806, -0.060)], [0.016, 0.0165, 0.0155, 0.009], 10, BodySketch.Stuff.KNIT, c, 1.0, 2)
	sketch.part = FigureRig.Part.ARM
	var over: float = _over()
	sketch.loft(_sleeve([Vector3(0.217, 0.972, 0.008), Vector3(0.217, 0.976, 0.008), Vector3(0.219, 0.950, 0.006), Vector3(0.222, 0.912, 0.004), Vector3(0.223, 0.892, 0.002)],
			[Vector2(0.036 + over, 0.040 + over), Vector2(0.041 + over, 0.045 + over), Vector2(0.040 + over, 0.044 + over), Vector2(0.038, 0.042), Vector2(0.031, 0.037)], side, c * 0.92, s, 1.0), 16, BodySketch.Stuff.KNIT, false, 2)


# ---- trunk ----

## Buttons, lapels and the shirt lie flat: no creases there.
static func _smooth_front(p: Vector3) -> float:
	return maxf(smoothstep(0.045, 0.110, absf(p.x)), smoothstep(-0.02, 0.02, p.z))


func _build_shirt_body() -> void:
	sketch.part = FigureRig.Part.TORSO
	sketch.boxy = 2.35
	sketch.creases = func(p: Vector3, a: float, t: float) -> float: return _trunk_creases(p, a, t) * _smooth_front(p)
	sketch.loft(_trunk(look.second_color, 1.02, THIN, 0.0), 40, BodySketch.Stuff.LINEN, false, 3)
	sketch.creases = Callable()
	sketch.boxy = 2.0
	_build_buttons(1.12, 1.45, 5, THIN)
	_build_waistband()


func _build_waistband() -> void:
	var c: Color = look.main_color if look.woman else look.hose_left
	var narrow: float = 0.87 if look.woman else 1.0
	sketch.part = FigureRig.Part.TORSO
	sketch.boxy = 2.3
	var rings: Array[BodySketch.Ring] = []
	for p: Vector2 in [Vector2(1.035, 0.008), Vector2(1.037, 0.013), Vector2(1.074, 0.012), Vector2(1.077, 0.004)]:
		rings.append(BodySketch.ring(p.x, (0.142 * narrow + p.y) * _w, (0.106 + p.y) * _w, (0.102 + p.y) * _w, c * 0.9))
	sketch.loft(rings, 32, BodySketch.Stuff.CLOTH)
	sketch.boxy = 2.0


## Two straps over the shoulders that cross behind.
func _build_braces() -> void:
	sketch.part = FigureRig.Part.TORSO
	for side: float in [-1.0, 1.0]:
		var path: Array[Vector3] = []
		for p: Vector2 in [Vector2(0.070, 1.065), Vector2(0.076, 1.15), Vector2(0.084, 1.25), Vector2(0.088, 1.34), Vector2(0.088, 1.41)]:
			path.append(Vector3(side * p.x, p.y, on_trunk(p.x, p.y, true, THIN) - 0.003))
		path.append(Vector3(side * 0.084, 1.462, 0.012))
		for p: Vector2 in [Vector2(0.074, 1.41), Vector2(0.046, 1.32), Vector2(0.008, 1.22), Vector2(-0.034, 1.13), Vector2(-0.056, 1.065)]:
			path.append(Vector3(side * p.x, p.y, on_trunk(absf(p.x), p.y, false, THIN) + 0.003))
		var radii: Array[float] = []
		radii.resize(path.size())
		radii.fill(0.014)
		sketch.rope(path, radii, 8, BodySketch.Stuff.LEATHER, look.leather, 0.16, 3)


func _build_waistcoat() -> void:
	sketch.part = FigureRig.Part.TORSO
	sketch.boxy = 2.35
	sketch.creases = func(p: Vector3, a: float, t: float) -> float: return _trunk_creases(p, a, t) * 0.5 * _smooth_front(p)
	var c: Color = look.main_color
	var rings: Array[BodySketch.Ring] = _trunk(c, 1.0, VEST, 0.0)
	rings.push_front(BodySketch.ring(0.985, 0.150 * _w, 0.108 * _w, 0.112 * _w, c * 0.4))
	sketch.loft(rings, 40, BodySketch.Stuff.CLOTH, false, 3)
	sketch.creases = Callable()
	sketch.boxy = 2.0
	_build_opening(1.26, 0.046, VEST, look.second_color, 0.0)
	_build_buttons(1.03, 1.24, 5, VEST)
	if look.fine:  # watch chain
		sketch.rope([Vector3(0.004, 1.135, on_trunk(0.0, 1.135, true, VEST) - 0.006), Vector3(0.035, 1.110, on_trunk(0.035, 1.11, true, VEST) - 0.006), Vector3(0.070, 1.125, on_trunk(0.07, 1.125, true, VEST) - 0.004)], [0.0018, 0.0018, 0.0018], 5, BodySketch.Stuff.METAL, BRASS, 1.0, 3)


func _build_jacket(hem: float, thick: float) -> void:
	var c: Color = look.main_color
	sketch.part = FigureRig.Part.TORSO
	sketch.boxy = 2.35
	sketch.creases = func(p: Vector3, a: float, t: float) -> float: return _trunk_creases(p, a, t) * 0.6 * _smooth_front(p)
	var trunk: Array[BodySketch.Ring] = _trunk(c, 1.02, thick, 0.0)
	for r: BodySketch.Ring in trunk:
		r.wide -= 0.014 * smoothstep(1.28, 1.40, r.at.y) * smoothstep(1.49, 1.45, r.at.y)
	sketch.loft(trunk, 40, BodySketch.Stuff.CLOTH, false, 3)
	sketch.creases = Callable()
	sketch.boxy = 2.0
	sketch.part = FigureRig.Part.SKIRT
	sketch.fold_count = 7
	sketch.fold_start = look.height * 40.0
	var rings: Array[BodySketch.Ring] = [BodySketch.ring(hem + 0.010, 0.0, 0.0, 0.0, c * 0.4)]
	for t: float in [0.0, 0.03, 0.35, 0.7, 1.0]:
		var y: float = lerpf(hem, 1.060, t)
		var out: float = thick + 0.050 * smoothstep(1.06, 0.90, y) + 0.055 * smoothstep(0.90, 0.48, y)
		rings.append(BodySketch.ring(y, 0.146 * _w + out, 0.108 * _w + out * 0.95, 0.104 * _w + out * 1.15, c * (0.85 if t == 0.0 else 1.0), 0.006 * (1.0 - t)))
	rings[0] = BodySketch.ring(hem + 0.012, rings[1].wide - 0.010, rings[1].front - 0.010, rings[1].back - 0.010, c * 0.35, 0.006)
	sketch.loft(rings, 64, BodySketch.Stuff.CLOTH, false, 2)
	var front: float = rings[1].front
	sketch.rope([Vector3(0.006, hem + 0.004, -front), Vector3(0.006, lerpf(hem, 1.06, 0.5), -rings[3].front - 0.001), Vector3(0.004, 1.06, -0.108 * _w - thick)], [0.005, 0.005, 0.004], 6, BodySketch.Stuff.CLOTH, c * 0.45, 0.6, 3)
	var high: bool = hem < 0.6
	var top: float = 1.40 if high else 1.30
	_build_opening(top, 0.026 if high else 0.052, thick, look.second_color, 0.036)
	_build_buttons(1.05, top - 0.03, 5 if high else 4, thick)
	if look.fine:
		for side: float in [-1.0, 1.0]:  # flaps of the pockets
			sketch.part = FigureRig.Part.SKIRT
			var y: float = 0.955
			sketch.rope([Vector3(side * 0.075, y, -0.146 * _w - thick), Vector3(side * 0.115, y - 0.003, -0.118 * _w - thick), Vector3(side * 0.150, y - 0.006, -0.075 * _w - thick)], [0.019, 0.020, 0.019], 8, BodySketch.Stuff.CLOTH, c * 0.86, 0.22, 2)


## V in front with the shirt behind it; lapels of this width beside it.
func _build_opening(low: float, half: float, thick: float, under: Color, lapel: float) -> void:
	sketch.part = FigureRig.Part.TORSO
	const STEPS: int = 7
	var rows: Array[PackedVector3Array] = []
	var tints: Array[PackedColorArray] = []
	for k: int in STEPS + 1:
		var y: float = lerpf(low, 1.478, float(k) / STEPS)
		var wide: float = half * pow(float(k) / STEPS, 0.8) + 0.001
		var row := PackedVector3Array()
		var shades := PackedColorArray()
		for i: int in 7:
			var x: float = wide * (1.0 - i / 3.0)
			row.append(Vector3(x, y, on_trunk(absf(x), y, true, thick) - 0.0035))
			shades.append(under * (0.72 if i == 0 or i == 6 else 1.0))
		rows.append(row)
		tints.append(shades)
	sketch.surface(rows, tints, BodySketch.Stuff.LINEN, false)
	if look.tie:
		var path: Array[Vector3] = []
		for y: float in [maxf(low + 0.01, 1.30), 1.36, 1.42, 1.470]:
			path.append(Vector3(0, y, on_trunk(0.0, y, true, thick) - 0.009))
		sketch.rope(path, [0.018, 0.017, 0.013, 0.010], 8, BodySketch.Stuff.LINEN, look.trim_color, 0.25, 2)
		sketch.ball(Vector3(0, 1.482, on_trunk(0.0, 1.474, true, thick) - 0.007), Vector3(0.013, 0.011, 0.008), 8, BodySketch.Stuff.LINEN, look.trim_color)
	if lapel <= 0.0:
		return
	for side: float in [-1.0, 1.0]:
		rows = []
		tints = []
		for k: int in STEPS + 1:
			var t: float = float(k) / STEPS
			var y: float = lerpf(low, 1.468, t)
			var from: float = half * pow(t, 0.8) + 0.001
			# Widest at the notch below the collar.
			var to: float = from + lapel * smoothstep(0.0, 0.62, t) * (0.72 if t > 0.80 else 1.0)
			var row := PackedVector3Array()
			var shades := PackedColorArray()
			for u: float in [0.0, 0.5, 1.0]:
				var x: float = lerpf(from, to, u if side < 0.0 else 1.0 - u)
				row.append(Vector3(side * x, y, on_trunk(x, y, true, thick) - (0.0075 if u != 0.5 else 0.0100)))
				shades.append(look.main_color * (0.72 if (u == 1.0) == (side < 0.0) else 1.18))
			rows.append(row)
			tints.append(shades)
		sketch.surface(rows, tints, BodySketch.Stuff.CLOTH, false)


## Where the two halves of a jacket meet.
func _build_front_line(low: float, thick: float) -> void:
	sketch.part = FigureRig.Part.TORSO
	var path: Array[Vector3] = []
	for i: int in 6:
		var y: float = lerpf(low, 1.455, i / 5.0)
		path.append(Vector3(0.011, y, on_trunk(0.011, y, true, thick) - 0.0005))
	sketch.rope(path, [0.0022, 0.0022, 0.0022, 0.0022, 0.0022, 0.0022], 5, BodySketch.Stuff.CLOTH, look.top_color * 0.35, 1.0, 2)


func _build_buttons(low: float, high: float, count: int, thick: float) -> void:
	sketch.part = FigureRig.Part.TORSO
	for i: int in (count if look.fine else 0):
		var y: float = lerpf(low, high, float(i) / (count - 1))
		sketch.ball(Vector3(0.002, y, on_trunk(0.0, y, true, thick) - 0.003), Vector3(0.0070, 0.0070, 0.0036), 8, BodySketch.Stuff.METAL, HORN)


## A woman's jacket or coat over blouse and skirt, close at the waist.
func _build_over_hips(c: Color, hem: float, thick: float, stuff: int) -> void:
	sketch.part = FigureRig.Part.TORSO
	sketch.boxy = 2.3
	sketch.creases = func(p: Vector3, a: float, t: float) -> float: return _trunk_creases(p, a, t) * 0.5 * _smooth_front(p)
	sketch.loft(_trunk(c, 1.02, thick, 0.0), 40, stuff, false, 3)
	sketch.creases = Callable()
	sketch.boxy = 2.0
	sketch.part = FigureRig.Part.SKIRT
	sketch.fold_count = 15
	sketch.fold_start = look.height * 40.0
	var waist: float = 0.134 * _w
	var wide_hem: float = 0.300 * lerpf(1.0, _w, 0.6)
	var rings: Array[BodySketch.Ring] = []
	for t: float in [-0.08, 0.0, 0.25, 0.5, 0.75, 1.0]:
		var y: float = lerpf(hem, 1.060, absf(t))
		var s: float = clampf((y - 0.095) / (1.058 - 0.095), 0.0, 1.0)
		var wide: float = lerpf(wide_hem, waist, pow(s, 1.35) if s < 0.76 else lerpf(pow(0.76, 1.35), 1.0, (s - 0.76) / 0.24)) + (thick if t >= 0.0 else thick * 0.4)
		rings.append(BodySketch.ring(y, wide, wide * 0.82, wide * lerpf(1.06, 0.92, smoothstep(0.5, 0.9, s)), c * (0.4 if t < 0.0 else 1.0), 0.034 * lerpf(1.0, 0.10, pow(s, 1.6)) * 0.9))
	sketch.loft(rings, 64, stuff, false, 2)


# ---- neck and shoulders ----

func _build_neck() -> void:
	sketch.part = FigureRig.Part.NECKLINE
	var c: Color = COLLAR if look.tie else look.second_color
	if look.garment == FigureLook.Garment.KNIT_JACKET:
		c = look.top_color
	# A low collar that is turned down.
	sketch.loft([BodySketch.ring(1.470, 0.076, 0.062, 0.080, c * 0.8, 0.0, 0.0, 0.012), BodySketch.ring(1.492, 0.075, 0.069, 0.076, c, 0.0, 0.0, 0.010), BodySketch.ring(1.526, 0.066, 0.063, 0.066, c * 1.05, 0.0, 0.0, 0.007),
			BodySketch.ring(1.524, 0.061, 0.058, 0.061, c * 0.55, 0.0, 0.0, 0.007), BodySketch.ring(1.495, 0.060, 0.056, 0.060, c * 0.3, 0.0, 0.0, 0.010)], 32, BodySketch.Stuff.LINEN, false, 2)


## Knitted scarf, wound once, both ends in front.
func _build_scarf() -> void:
	var c: Color = look.trim_color
	_build_collar_roll(c, 0.026, BodySketch.Stuff.KNIT)
	sketch.part = FigureRig.Part.TORSO
	var thick: float = THICK if look.garment != FigureLook.Garment.GREATCOAT else HEAVY
	for end: Array in [[0.030, 1.16], [-0.012, 1.24]]:
		var path: Array[Vector3] = [Vector3(end[0] * 0.6, 1.476, -0.090)]
		for i: int in 4:
			var y: float = lerpf(1.43, end[1], i / 3.0)
			path.append(Vector3(end[0], y, on_trunk(absf(end[0]), y, true, thick) - 0.010))
		sketch.rope(path, [0.026, 0.034, 0.036, 0.037, 0.037], 10, BodySketch.Stuff.KNIT, c, 0.22, 3)


## Three-cornered wool shawl: long behind, crossed over the breast.
func _build_shawl() -> void:
	var c: Color = look.trim_color
	sketch.part = FigureRig.Part.TORSO
	const ROWS: int = 9
	var columns: int = sketch.sides(56)
	var rows: Array[PackedVector3Array] = []
	var tints: Array[PackedColorArray] = []
	for k: int in ROWS + 1:
		var t: float = float(k) / ROWS  # from the hem to the neck
		var row := PackedVector3Array()
		var shades := PackedColorArray()
		for i: int in columns + 1:
			var a: float = TAU * (i % columns) / columns
			var behind: float = maxf(cos(a), 0.0)
			var low: float = 1.285 - 0.26 * pow(behind, 1.7) - 0.135 * pow(maxf(-cos(a), 0.0), 3.0)
			var y: float = lerpf(low, 1.500, pow(t, 0.85))
			var over: float = smoothstep(1.500, 1.400, y)
			var side: float = lerpf(0.090, 0.252 * lerpf(1.0, _w, 0.7), over)
			var deep: float = lerpf(0.092, (0.172 if cos(a) > 0.0 else 0.186) * lerpf(1.0, _w, 0.5), smoothstep(1.500, 1.330, y))
			var fold: float = sin(a * 9.0 + y * 24.0) * 0.6 + sin(a * 14.0 - y * 31.0) * 0.4
			var out: float = 0.0050 * fold * (1.0 - t)
			row.append(Vector3(sin(a) * (side + out), y, cos(a) * (deep + out) + 0.012))
			shades.append(c * clampf((0.80 if k == 0 else 1.0) + out * 40.0, 0.5, 1.2))
		rows.append(row)
		tints.append(shades)
	sketch.surface(rows, tints, BodySketch.Stuff.KNIT, true)
