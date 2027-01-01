class_name FigureClothesOutdoor
extends FigureClothesToday
## More clothes of our own time, for the street, the mountains, the lake and the farm: down
## jacket, tracksuit, dungarees, striped jumper, raincoat, city coat, jumper with a skirt.
## Colours as in FigureClothesToday; dungarees: main_color = shirt, hose_left = the dungarees.

## Height of one roll of the down jacket and how deep the seams between them lie, metres.
const ROLL: float = 0.088
const SEAM: float = 0.011
const DOWN: float = 0.040
## Height of one stripe, metres; the stripes begin over this height.
const STRIPE: float = 0.075
const STRIPES_FROM: float = 0.955
## Hem of raincoat and city coat over the ground, half width there.
const RAINCOAT := Vector2(0.500, 0.268)
const CITY_COAT := Vector2(0.470, 0.246)
## Half width of a coat at the waist without its cloth; its depth in front and behind as a share of that.
const COAT_WAIST: float = 0.142
const COAT_DEEP := Vector2(0.82, 0.86)
## The skirt under the jumper: hem and half width there.
const KNEE_SKIRT := Vector2(0.500, 0.250)
## Upper edge of the dungarees round the body and of the bib, half width of the bib above and below.
const WAISTBAND: float = 1.105
const BIB: float = 1.315
const BIB_WIDE := Vector2(0.074, 0.104)
const CORDUROY: float = 0.018


func build() -> void:
	gathered = 0.0
	for side: float in [-1.0, 1.0]:
		var first: int = sketch.points().size()
		_build_leg_outdoors(side)
		match look.garment:
			FigureLook.Garment.JUMPER_SKIRT:
				sketch.slim_leg(first, side, KNEE_SKIRT.x)
			FigureLook.Garment.RAINCOAT:
				sketch.slim_leg(first, side, RAINCOAT.x)
			FigureLook.Garment.CITY_COAT:
				sketch.slim_leg(first, side, CITY_COAT.x)
		_build_shoe(side)
		_build_hand(side)
	var c: Color = look.main_color
	match look.garment:
		FigureLook.Garment.DOWN_JACKET:
			sketch.creases = _rolls
			_build_top(DOWN, 0.880, BodySketch.Stuff.LEATHER, look.second_color)
			_build_arms(0.024, 0.0, BodySketch.Stuff.LEATHER, look.second_color)
			sketch.creases = Callable()
			_build_high_collar(DOWN)
			_build_zip(0.895, 1.50, DOWN + 0.002)
		FigureLook.Garment.TRACKSUIT:
			_build_top(0.016, 0.900, BodySketch.Stuff.CLOTH, look.second_color)
			_build_arms(0.012, 0.0, BodySketch.Stuff.CLOTH, look.second_color)
			_build_bands(0.016, 0.900)
			_build_high_collar(0.016)
			_build_zip(0.962, 1.50, 0.016)
		FigureLook.Garment.DUNGAREES:
			_build_close_shirt(c)
			_build_arms(0.009, 0.0, BodySketch.Stuff.CLOTH)
			_build_round_neck(c * 0.82)
			_build_dungarees(look.hose_left)
		FigureLook.Garment.STRIPED_JUMPER:
			bands = _stripes()
			_build_top(0.014, 0.905, BodySketch.Stuff.CLOTH, c, true)
			_build_arms(0.010, 0.0, BodySketch.Stuff.CLOTH)
			_build_round_neck(look.second_color)
		FigureLook.Garment.RAINCOAT:
			_build_coat(RAINCOAT, 0.022, BodySketch.Stuff.LEATHER)
			_build_arms(0.015, 0.0, BodySketch.Stuff.LEATHER)
			_build_hood_down(c, look.second_color)
			_build_large_buttons(0.022, RAINCOAT)
		FigureLook.Garment.CITY_COAT:
			_build_coat(CITY_COAT, 0.022, BodySketch.Stuff.CLOTH)
			_build_arms(0.013, 0.0, BodySketch.Stuff.CLOTH)
			_build_opening(1.250, 0.052, 0.022, look.second_color, 0.050)
			_build_large_buttons(0.022, CITY_COAT, 1.200)
			if look.scarf:
				_build_scarf()
			else:
				_build_collar_roll(look.second_color, 0.021, BodySketch.Stuff.KNIT)
		FigureLook.Garment.JUMPER_SKIRT:
			_build_knee_skirt()
			_build_top(0.018, 0.970, BodySketch.Stuff.KNIT)
			_build_arms(0.012, 0.0, BodySketch.Stuff.KNIT)
			_build_bands(0.018, 0.970)
			_build_collar_roll(c, 0.021, BodySketch.Stuff.KNIT)


# ---- legs ----

func _seat(side: float, c: Color, over: float) -> Array[BodySketch.Ring]:
	var rings: Array[BodySketch.Ring] = super(side, c, over)
	if look.garment in [FigureLook.Garment.RAINCOAT, FigureLook.Garment.CITY_COAT, FigureLook.Garment.JUMPER_SKIRT]:
		slim_under(rings)
	return rings


func _build_leg_outdoors(side: float) -> void:
	var c: Color = look.hose_left
	if look.shoes == FigureLook.Shoes.RUBBER_BOOTS:
		_build_tucked_leg(side, c)
		return
	match look.garment:
		FigureLook.Garment.JUMPER_SKIRT:  # tights
			_build_long_leg(side, c, -0.002, 0.040, 0.076)
		FigureLook.Garment.TRACKSUIT:
			_build_long_leg(side, c, 0.012, 0.054, 0.098)
			_build_side_stripe(side)
		FigureLook.Garment.DUNGAREES:
			_build_long_leg(side, c, CORDUROY, 0.052, 0.108)
			_build_turn_up(side, c)
		_:
			_build_leg_of_today(side)


## Trousers that go into high boots.
func _build_tucked_leg(side: float, c: Color) -> void:
	sketch.part = FigureRig.Part.LEG
	var slim: float = 0.94 if look.woman else 1.0
	var o: float = 0.008
	var rings: Array[BodySketch.Ring] = [
		BodySketch.ring(0.310, 0.050, 0.044, 0.060, c, 0.0, side * 0.098, 0.007),
		BodySketch.ring(0.410, 0.053 * slim + o, 0.051 + o, 0.056 + o, c, 0.0, side * 0.098, 0.002),
		BodySketch.ring(0.495, 0.052 * slim + o, 0.056 + o, 0.048 + o, c, 0.0, side * 0.096, -0.002),
		BodySketch.ring(0.570, 0.058 * slim + o, 0.064 + o, 0.055 + o, c, 0.0, side * 0.096, -0.002)]
	rings.append_array(_seat(side, c, o))
	sketch.loft(rings, 22, BodySketch.Stuff.CLOTH, false, 3)


## A light stripe down the outside of the trousers.
func _build_side_stripe(side: float) -> void:
	sketch.part = FigureRig.Part.LEG
	var path: Array[Vector3] = []
	var radii: Array[float] = []
	for p: Vector2 in [Vector2(0.110, 0.152), Vector2(0.200, 0.153), Vector2(0.320, 0.167), Vector2(0.410, 0.164), Vector2(0.495, 0.161), Vector2(0.570, 0.167), Vector2(0.660, 0.178), Vector2(0.760, 0.184 + 0.081 * (_w - 1.0)), Vector2(0.850, 0.184 + 0.085 * (_w - 1.0))]:
		path.append(Vector3(side * p.y, p.x, 0.003))
		radii.append(0.004)
	sketch.rope(path, radii, 8, BodySketch.Stuff.FELT, look.second_color, 3.4, 2)


## Smooth and wide, a thick sole, a light edge at the top.
func _build_shoe(side: float) -> void:
	if look.shoes != FigureLook.Shoes.RUBBER_BOOTS:
		super(side)
		return
	var c: Color = look.leather
	var x: float = side * 0.098
	_build_foot(side, c, c * 0.45)
	sketch.part = FigureRig.Part.LEG
	sketch.loft([BodySketch.ring(0.060, 0.045, 0.054, 0.049, c, 0.0, x, 0.008), BodySketch.ring(0.120, 0.045, 0.048, 0.050, c, 0.0, x, 0.012), BodySketch.ring(0.200, 0.054, 0.052, 0.063, c, 0.0, x, 0.012), BodySketch.ring(0.320, 0.069, 0.059, 0.080, c, 0.0, x, 0.007),
			BodySketch.ring(0.352, 0.071, 0.061, 0.081, c, 0.0, x, 0.006)] as Array[BodySketch.Ring], 20, BodySketch.Stuff.LEATHER, false, 3)
	sketch.loft([BodySketch.ring(0.350, 0.068, 0.058, 0.078, look.second_color, 0.0, x, 0.006), BodySketch.ring(0.350, 0.076, 0.066, 0.086, look.second_color, 0.0, x, 0.006), BodySketch.ring(0.382, 0.077, 0.067, 0.086, look.second_color, 0.0, x, 0.005),
			BodySketch.ring(0.380, 0.058, 0.050, 0.066, c * 0.35, 0.0, x, 0.005)] as Array[BodySketch.Ring], 20, BodySketch.Stuff.LEATHER)


# ---- trunk ----

## Down lies in thick rolls round body and arms.
static func _rolls(p: Vector3, _around: float, _share: float) -> float:
	return SEAM * (pow(absf(sin(PI * p.y / ROLL)), 0.55) - 1.0)


## Heights where the colour changes, from below to above.
static func _stripes() -> Array[float]:
	var found: Array[float] = []
	var y: float = STRIPES_FROM
	while y < YOKE + 0.05:
		found.append(y)
		y += STRIPE
	return found


## Trunk and skirts of a coat in one colour, a darker inside.
func _build_coat(form: Vector2, thick: float, stuff: int) -> void:
	var c: Color = look.main_color
	sketch.part = FigureRig.Part.TORSO
	sketch.boxy = 2.3
	sketch.melt = FigureMelt.new(_trunk(c, 1.020, thick, 0.0), _shoulder_of(1.0, thick), 2.3)
	var trunk: Array[BodySketch.Ring] = _trunk(c, 1.020, thick, 0.0)
	var chest: BodySketch.Ring = trunk[4]
	var waist: float = COAT_WAIST * _w + thick
	for r: BodySketch.Ring in trunk.slice(0, 4):  # it hangs from the chest and does not follow the waist
		var down: float = inverse_lerp(chest.at.y, 1.055, r.at.y)
		r.wide = maxf(r.wide, lerpf(chest.wide, waist, down))
		r.front = maxf(r.front, lerpf(chest.front, waist * COAT_DEEP.x, down))
		r.back = maxf(r.back, lerpf(chest.back, waist * COAT_DEEP.y, down))
	trunk[0].wide -= 0.012
	trunk[0].front -= 0.012
	trunk[0].back -= 0.012
	sketch.loft(trunk, 48, stuff, false, 3)
	sketch.part = FigureRig.Part.SKIRT
	var rings: Array[BodySketch.Ring] = []
	for t: float in [0.02, 0.0, 0.12, 0.30, 0.50, 0.68, 0.82, 0.92, 1.0]:
		var size: float = _coat_wide(lerpf(form.x, 1.060, t), form, thick)
		var inside: bool = rings.is_empty()
		if inside:
			size -= 0.012
		rings.append(BodySketch.ring(lerpf(form.x, 1.060, t), size, size * COAT_DEEP.x, size * lerpf(0.94, COAT_DEEP.y, t), c * 0.4 if inside else c))
	sketch.loft(rings, 48, stuff)  # as square as the trunk: no step at the waist
	sketch.boxy = 2.0


func _coat_wide(y: float, form: Vector2, thick: float) -> float:
	return maxf(_skirt_wide(y, form.x, form.y * lerpf(1.0, _w, 0.6)), COAT_WAIST * _w) + thick


## Front of the coat at this height.
func _coat_front(y: float, form: Vector2, thick: float) -> float:
	if y < 1.060:
		return -_coat_wide(y, form, thick) * COAT_DEEP.x
	var low: float = (COAT_WAIST * _w + thick) * COAT_DEEP.x
	return minf(on_trunk(0.0, y, true, thick), -lerpf(low, (0.116 if look.woman else 0.108) + thick, inverse_lerp(1.055, 1.255, minf(y, 1.255))) if y < 1.255 else 0.0)


## Few and large, down to the lap. high: the uppermost.
func _build_large_buttons(thick: float, form: Vector2, high: float = 1.380) -> void:
	for i: int in 4:
		var y: float = lerpf(high, 0.800, i / 3.0)
		var z: float = _coat_front(y, form, thick)
		sketch.part = FigureRig.Part.TORSO if y > 1.06 else FigureRig.Part.SKIRT
		sketch.ball(Vector3(0.0, y, z - 0.003), Vector3(BUTTON.x, BUTTON.x, BUTTON.y) * 1.25, 10, BodySketch.Stuff.METAL, look.trim_color)


## A thin shirt that ends inside of the dungarees.
func _build_close_shirt(c: Color) -> void:
	var trunk: Array[BodySketch.Ring] = _trunk(c, 1.020, TEE, 0.0)
	sketch.boxy = 2.3
	sketch.melt = FigureMelt.new(trunk, _shoulder_of(1.0, TEE), 2.3)
	sketch.part = FigureRig.Part.TORSO
	sketch.loft(trunk.filter(func(r: BodySketch.Ring) -> bool: return r.at.y < NECK), 40, BodySketch.Stuff.CLOTH, false, 3)
	sketch.boxy = 2.0


## Over the shirt: a body up to the waist, a bib in front, two broad straps.
func _build_dungarees(c: Color) -> void:
	var out: float = CORDUROY + 0.006
	var hips: float = HIP_MAN * _w + 0.006
	var trunk: Array[BodySketch.Ring] = _trunk(c, 1.020, out, 0.0)
	var waist: BodySketch.Ring = trunk[1]
	var rings: Array[BodySketch.Ring] = [
		BodySketch.ring(0.905, hips - 0.014, 0.108 * _w, 0.128 * _w, c * 0.5),
		BodySketch.ring(0.900, hips, 0.118 * _w + 0.004, 0.140 * _w + 0.004, c),
		BodySketch.ring(0.960, hips * 0.97, 0.119 * _w + 0.004, 0.134 * _w + 0.004, c),
		BodySketch.ring(1.030, lerpf(hips, waist.wide, 0.55), waist.front + 0.010, waist.back + 0.012, c),
		BodySketch.ring(WAISTBAND, waist.wide + 0.010, waist.front + 0.010, waist.back + 0.010, c),
		BodySketch.ring(WAISTBAND + 0.002, waist.wide - 0.004, waist.front - 0.004, waist.back - 0.004, c * 0.5)]
	sketch.part = FigureRig.Part.TORSO
	sketch.boxy = 2.3
	sketch.loft(rings, 40, BodySketch.Stuff.CLOTH, false, 2)
	sketch.boxy = 2.0
	_build_bib(c, out)
	for side: float in [-1.0, 1.0]:
		var path: Array[Vector3] = []
		for p: Vector2 in [Vector2(0.060, BIB - 0.030), Vector2(0.066, 1.360), Vector2(0.074, 1.420)]:
			path.append(Vector3(side * p.x, p.y, on_trunk(p.x, p.y, true, TEE) - 0.010))
		path.append(Vector3(side * 0.080, 1.476, 0.012))
		for p: Vector2 in [Vector2(0.074, 1.420), Vector2(0.056, 1.320), Vector2(0.034, 1.210), Vector2(0.020, WAISTBAND)]:
			path.append(Vector3(side * p.x, p.y, on_trunk(p.x, p.y, false, TEE) + 0.009))
		lay_strap(path, TEE, 0.021, 0.006, BodySketch.Stuff.CLOTH, c * 0.86)
		sketch.ball(Vector3(side * 0.060, BIB - 0.026, on_trunk(0.060, BIB - 0.026, true, out) - 0.012), Vector3(0.014, 0.014, 0.007), 10, BodySketch.Stuff.METAL, BRASS)


func _build_bib(c: Color, out: float) -> void:
	const STEPS: int = 8
	var rows: Array[PackedVector3Array] = []
	var tints: Array[PackedColorArray] = []
	for k: int in STEPS + 1:
		var t: float = float(k) / STEPS
		var y: float = lerpf(WAISTBAND - 0.030, BIB, t)
		var half: float = lerpf(BIB_WIDE.y, BIB_WIDE.x, t)
		var row := PackedVector3Array()
		var shades := PackedColorArray()
		for i: int in 11:
			var u: float = 1.0 - i / 5.0
			var edge: bool = absf(u) > 0.99 or k == STEPS
			row.append(Vector3(u * half, y, on_trunk(u * half, y, true, out) - (0.0 if edge else 0.006)))
			shades.append(c * (0.80 if edge else 1.0))
		rows.append(row)
		tints.append(shades)
	sketch.part = FigureRig.Part.TORSO
	sketch.surface(rows, tints, BodySketch.Stuff.CLOTH, false)
	# One large pocket.
	var pocket: Array[Vector3] = []
	for x: float in [-0.044, 0.0, 0.044]:
		pocket.append(Vector3(x, 1.262, on_trunk(absf(x), 1.262, true, out) - 0.008))
	sketch.rope(pocket, [0.006, 0.006, 0.006], 6, BodySketch.Stuff.CLOTH, c * 0.62, 0.7, 2)


func _build_knee_skirt() -> void:
	var c: Color = look.second_color
	var out: float = KNEE_SKIRT.y * lerpf(1.0, _w, 0.6)
	var rings: Array[BodySketch.Ring] = [BodySketch.ring(KNEE_SKIRT.x + 0.020, out * 0.92, out * 0.89, out * 0.88, c * 0.35)]
	for y: float in [KNEE_SKIRT.x, KNEE_SKIRT.x + HEM_BAND, KNEE_SKIRT.x + HEM_BAND + 0.001, 0.680, 0.780, 0.880, 0.960, 1.000]:
		var band: bool = y <= KNEE_SKIRT.x + HEM_BAND
		var size: float = _skirt_wide(y, KNEE_SKIRT.x, out) + (HEM_OUT if band else 0.0)
		var under: float = 0.955 if y > 0.95 else 1.0  # flat under the jumper
		# Room in front for the bent knee.
		var front: float = lerpf(0.96, 0.80, smoothstep(0.62, 0.90, y))
		rings.append(BodySketch.ring(y, size * under, size * front * under, size * 0.94 * under, look.trim_color if band else c))
	sketch.part = FigureRig.Part.SKIRT
	sketch.loft(rings, 48, BodySketch.Stuff.CLOTH)
