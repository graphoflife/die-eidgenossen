class_name FigureClothesToday
extends FigureClothes1890
## Clothes of our own time: T-shirt, hoodie, rain jacket, summer shirt and dress, suit, ski
## suit and overall, with jeans, walking trousers or shorts and the shoes that go with them.
## Few large shapes: shoulders and hood in a second colour, broad hems, no seams or cords.
## main_color = the garment, second_color = shoulders, shirt or hood, hose_left = trousers,
## trim_color = tie and zip, leather = shoes.

const RUBBER := Color(0.62, 0.60, 0.56)
const DARK_RUBBER := Color(0.030, 0.029, 0.028)
## Thickness over the body, metres.
const TEE: float = 0.010
const FLEECE: float = 0.024
const SHELL: float = 0.028
## Where another colour of the shoulders begins, and where a bare neck does, metres.
const YOKE: float = 1.322
const NECK: float = 1.468
## Down to here the short trousers under the dress reach, metres.
const UNDER: float = 0.560
## Hem of the summer dress and half its width there.
const DRESS := Vector2(0.520, 0.262)

## Half width, front and back of the cloth at the waist, for a belt.
var _belt := Vector3.ZERO
## Heights where stripes of main_color and second_color meet, from below to above; empty = none.
var bands: Array[float] = []
## How far the sleeves stand off the arm, for the cuffs on them.
var _arms_over: float = 0.0


func build() -> void:
	gathered = 0.0
	if look.garment == FigureLook.Garment.SKI_SUIT:
		SkiOutfit.draw_suit(sketch, look)
		return
	for side: float in [-1.0, 1.0]:
		var first: int = sketch.points().size()
		_build_leg_of_today(side)
		if look.garment == FigureLook.Garment.SUMMER_DRESS:
			sketch.slim_leg(first, side, DRESS.x)
		_build_shoe(side)
	match look.garment:
		FigureLook.Garment.T_SHIRT:
			_build_top(TEE, 0.905, BodySketch.Stuff.CLOTH, look.second_color, true)
			_build_arms(TEE, 1.222, BodySketch.Stuff.CLOTH, look.second_color)
			_build_round_neck(look.main_color * 0.82)
		FigureLook.Garment.HOODIE:
			_build_top(FLEECE, 0.900, BodySketch.Stuff.CLOTH, look.second_color)
			_build_arms(0.017, 0.0, BodySketch.Stuff.CLOTH, look.second_color)
			_build_bands(FLEECE, 0.900)
			_build_hood_down(look.second_color, look.main_color)
		FigureLook.Garment.RAIN_JACKET:
			_build_top(SHELL, 0.880, BodySketch.Stuff.LEATHER, look.second_color)
			_build_arms(0.015, 0.0, BodySketch.Stuff.LEATHER, look.second_color)
			_build_high_collar(SHELL)
			_build_hood_down(look.second_color, look.main_color * 0.6)
			_build_zip(0.895, 1.50, SHELL)
		FigureLook.Garment.SUMMER_SHIRT:
			_build_top(0.019, 0.890, BodySketch.Stuff.LINEN, look.main_color, true)
			_build_arms(0.010, 1.205, BodySketch.Stuff.LINEN)
			_build_open_collar(0.019)
			_build_front_buttons(0.019)
		FigureLook.Garment.SUMMER_DRESS:
			_build_dress()
		FigureLook.Garment.SUIT:
			_build_suit()
		FigureLook.Garment.OVERALL:
			_build_top(0.020, 0.940, BodySketch.Stuff.CLOTH, look.main_color, true)
			_build_arms(0.012, 0.0, BodySketch.Stuff.CLOTH)
			_build_open_collar(0.020)
			_build_zip(0.95, 1.44, 0.020)
			_build_belt(1.050, _belt.x, _belt.y, _belt.z)
	for side: float in [-1.0, 1.0]:
		_build_hand(side)


# ---- legs ----

func _build_leg_of_today(side: float) -> void:
	if look.garment == FigureLook.Garment.SUMMER_DRESS:
		_build_bare_leg(side, true)
		return
	var c: Color = look.main_color if look.garment == FigureLook.Garment.OVERALL else look.hose_left
	match look.legs:
		FigureLook.Legs.SHORTS:
			_build_bare_leg(side, false)
			_build_shorts(side, c)
		FigureLook.Legs.JEANS:
			_build_long_leg(side, c, 0.007, 0.052, 0.108)
			_build_turn_up(side, c)
		FigureLook.Legs.WALKING:
			_build_long_leg(side, c, 0.014, 0.060, 0.100, 0.45)
		_:
			var loose: bool = look.garment == FigureLook.Garment.OVERALL
			_build_long_leg(side, c, 0.017 if loose else 0.011, 0.066 if loose else 0.061, 0.080)


## Calf, knee and thigh of the body itself, a little wider. over: metres of cloth;
## hem: half width at the ankle; low: height of the hem; knees: how much darker they are.
func _build_long_leg(side: float, c: Color, over: float, hem: float, low: float, knees: float = 0.0) -> void:
	sketch.part = FigureRig.Part.LEG
	var x: float = side * 0.098
	var slim: float = 0.94 if look.woman else 1.0
	var dark: Color = c * (1.0 - knees)
	var o: float = over
	var rings: Array[BodySketch.Ring] = [
		BodySketch.ring(low + 0.010, hem - 0.008, hem, hem, c * 0.35, 0.0, x, 0.006),
		BodySketch.ring(low, hem, hem + 0.010, hem + 0.004, c * 0.85, 0.0, x, 0.006),
		BodySketch.ring(low + 0.090, hem - 0.002, hem + 0.002, hem + 0.004, c, 0.0, x, 0.008),
		BodySketch.ring(0.320, maxf(0.056 * slim + o, hem - 0.004), 0.048 + o, 0.064 + o, c, 0.0, x, 0.007),
		BodySketch.ring(0.410, 0.053 * slim + o, 0.051 + o, 0.056 + o, dark, 0.0, x, 0.002),
		BodySketch.ring(0.495, 0.052 * slim + o, 0.056 + o, 0.048 + o, dark, 0.0, side * 0.096, -0.002),
		BodySketch.ring(0.570, 0.058 * slim + o, 0.064 + o, 0.055 + o, dark.lerp(c, 0.6), 0.0, side * 0.096, -0.002)]
	rings.append_array(_seat(side, c, o))
	sketch.loft(rings, 22, BodySketch.Stuff.CLOTH, false, 3)


## From the middle of the thigh to the waist: the same for every pair of trousers.
func _seat(side: float, c: Color, over: float) -> Array[BodySketch.Ring]:
	var o: float = over * 0.6
	return [
		BodySketch.ring(0.660, 0.069 + over, 0.077 + over, 0.065 + over, c, 0.0, side * 0.096, -0.001),
		BodySketch.ring(0.760, 0.081 * _w + o, 0.091 * _w + o, 0.081 + o, c, 0.0, side * 0.094, 0.000),
		BodySketch.ring(0.850, 0.085 * _w + o, 0.092 * _w + o, 0.098 * _w + o, c, 0.0, side * 0.090, 0.006),
		BodySketch.ring(0.920, 0.082 * _w + o, 0.087 * _w + o, 0.110 * _w + o, c, 0.0, side * 0.080, 0.010),
		BodySketch.ring(0.985, 0.069 * _w + o, 0.081 * _w + o, 0.093 * _w + o, c, 0.0, side * 0.070, 0.008)] as Array[BodySketch.Ring]


## The hem of the jeans turned up once: the light inside of the cloth shows.
func _build_turn_up(side: float, c: Color) -> void:
	sketch.part = FigureRig.Part.LEG
	var x: float = side * 0.098
	var light: Color = c.lerp(Color(0.34, 0.40, 0.46), 0.62)
	sketch.loft([BodySketch.ring(0.104, 0.053, 0.062, 0.056, light * 0.5, 0.0, x, 0.006), BodySketch.ring(0.103, 0.061, 0.072, 0.065, light, 0.0, x, 0.006),
			BodySketch.ring(0.172, 0.061, 0.066, 0.068, light, 0.0, x, 0.007), BodySketch.ring(0.174, 0.050, 0.055, 0.055, light * 0.6, 0.0, x, 0.007)], 20, BodySketch.Stuff.CLOTH, false, 2)


func _build_shorts(side: float, c: Color) -> void:
	sketch.part = FigureRig.Part.LEG
	var x: float = side * 0.097
	var rings: Array[BodySketch.Ring] = [
		BodySketch.ring(0.556, 0.066, 0.072, 0.066, c * 0.35, 0.0, x, -0.002),
		BodySketch.ring(0.544, 0.080, 0.088, 0.080, c * 0.9, 0.0, x, -0.002),
		BodySketch.ring(0.580, 0.081, 0.089, 0.081, c, 0.0, x, -0.002),
		BodySketch.ring(0.620, 0.081, 0.089, 0.081, c, 0.0, side * 0.096, -0.002)]
	rings.append_array(_seat(side, c, 0.010))
	sketch.loft(rings, 22, BodySketch.Stuff.CLOTH, false, 3)


## hidden: under a skirt it goes up to the hips but closes there, in short trousers of the same cloth.
func _build_bare_leg(side: float, hidden: bool) -> void:
	sketch.part = FigureRig.Part.LEG
	var skin := Color(look.skin, 0.42)
	var slim: float = 0.90 if look.woman else 1.0
	var x: float = side * 0.098
	var rings: Array[BodySketch.Ring] = [
		BodySketch.ring(0.062, 0.029 * slim, 0.034, 0.034, skin, 0.0, x, 0.012),
		BodySketch.ring(0.090, 0.033 * slim, 0.034, 0.035, skin, 0.0, x, 0.013),
		BodySketch.ring(0.135, 0.029 * slim, 0.031, 0.034, skin, 0.0, x, 0.013),
		BodySketch.ring(0.225, 0.040 * slim, 0.036, 0.050, skin, 0.0, x, 0.012),
		BodySketch.ring(0.330, 0.054 * slim, 0.043, 0.066, skin, 0.0, x, 0.008),
		BodySketch.ring(0.400, 0.050 * slim, 0.045, 0.056, skin, 0.0, x, 0.003),
		BodySketch.ring(0.450, 0.046 * slim, 0.050, 0.045, skin, 0.0, side * 0.097, -0.002),
		BodySketch.ring(0.485, 0.047 * slim, 0.055, 0.044, skin, 0.0, side * 0.096, -0.002),
		BodySketch.ring(0.540, 0.051 * slim, 0.055, 0.048, skin, 0.0, side * 0.096, -0.002),
		BodySketch.ring(0.640, 0.064, 0.072, 0.062, skin, 0.0, side * 0.096, -0.002)]
	if hidden:
		rings.append(BodySketch.ring(0.760, 0.070, 0.078, 0.076, skin, 0.0, side * 0.088, 0.0))
		rings.append(BodySketch.ring(0.880, 0.060, 0.070, 0.076, skin, 0.0, side * 0.076, 0.004))
		split(rings, UNDER, skin, look.main_color)
	sketch.loft(rings, 20, BodySketch.Stuff.SKIN, false, 3)


# ---- shoes ----

func _build_shoe(side: float) -> void:
	var c: Color = look.leather
	match look.shoes:
		FigureLook.Shoes.HIKING:
			_build_shaft(side)
			_build_foot(side, c, DARK_RUBBER)
			_build_welt(side, Color(0.05, 0.05, 0.05))
			_build_sock(side, look.trim_color, 0.185, 0.225)
		FigureLook.Shoes.POLISHED:
			_build_foot(side, c, c * 0.3)
			_build_low_edge(side, c, 0.088)
			_build_sock(side, look.hose_left * 0.7, 0.080, 0.150)
		FigureLook.Shoes.SANDALS:
			_build_sandal(side)
		_:
			_build_foot(side, c, RUBBER)
			_build_welt(side, RUBBER)
			_build_low_edge(side, c, 0.094)
			_build_sock(side, Color(0.60, 0.59, 0.56), 0.085, 0.150)


## The soft edge of a low shoe round the ankle.
func _build_low_edge(side: float, c: Color, high: float) -> void:
	sketch.part = FigureRig.Part.SHOE
	var x: float = side * 0.098
	sketch.loft([BodySketch.ring(0.046, 0.038, 0.050, 0.043, c, 0.0, x, 0.010), BodySketch.ring(high - 0.014, 0.039, 0.048, 0.044, c, 0.0, x, 0.012), BodySketch.ring(high, 0.039, 0.045, 0.044, c * 1.1, 0.0, x, 0.013),
			BodySketch.ring(high - 0.002, 0.034, 0.038, 0.039, c * 0.4, 0.0, x, 0.013)], 18, BodySketch.Stuff.LEATHER, false, 2)


func _build_sock(side: float, c: Color, low: float, high: float) -> void:
	sketch.part = FigureRig.Part.SHOE
	var x: float = side * 0.098
	sketch.loft([BodySketch.ring(low, 0.036, 0.040, 0.040, c, 0.0, x, 0.013), BodySketch.ring((low + high) * 0.5, 0.036, 0.038, 0.041, c, 0.0, x, 0.013), BodySketch.ring(high, 0.039, 0.039, 0.046, c, 0.0, x, 0.012),
			BodySketch.ring(high, 0.030, 0.030, 0.036, c * 0.5, 0.0, x, 0.012)], 16, BodySketch.Stuff.KNIT)


## A thick band of rubber round the foot, over the sole.
func _build_welt(side: float, c: Color) -> void:
	sketch.part = FigureRig.Part.SHOE
	var x: float = side * 0.098
	var turn := Basis(Vector3.RIGHT, -PI * 0.5)
	var rings: Array[BodySketch.Ring] = []
	for p: Vector2 in [Vector2(0.062, 0.022), Vector2(0.050, 0.039), Vector2(0.0, 0.043), Vector2(-0.05, 0.048), Vector2(-0.098, 0.055), Vector2(-0.134, 0.049), Vector2(-0.157, 0.029)]:
		rings.append(BodySketch.Ring.new(Vector3(x + side * 0.004, 0.024, p.x), p.y, 0.013, 0.013, c, 0.0, turn))
	sketch.boxy = 3.0
	sketch.loft(rings, 16, BodySketch.Stuff.LEATHER, true)
	sketch.boxy = 2.0


## The bare foot on a flat sole, held by two straps.
func _build_sandal(side: float) -> void:
	var x: float = side * 0.102
	_build_foot(side, Color(look.skin, 1.0) * 0.96, look.leather)
	sketch.part = FigureRig.Part.SHOE
	for p: Vector3 in [Vector3(-0.088, 0.054, 0.088), Vector3(-0.020, 0.046, 0.112)]:
		sketch.rope([Vector3(x - p.y, 0.022, p.x), Vector3(x - p.y * 0.78, p.z * 0.78, p.x), Vector3(x, p.z, p.x), Vector3(x + p.y * 0.78, p.z * 0.78, p.x), Vector3(x + p.y, 0.022, p.x)], [0.010, 0.011, 0.011, 0.011, 0.010], 8, BodySketch.Stuff.LEATHER, look.leather, 0.35, 2)


# ---- trunk ----

## A loose body down to the hips. yoke: colour of the shoulders, if it is another one.
## bare_neck: it ends below the throat, and skin shows.
func _build_top(over: float, hem: float, stuff: int, yoke: Color = look.main_color, bare_neck: bool = false) -> void:
	var c: Color = look.main_color
	var trunk: Array[BodySketch.Ring] = _trunk(c, 1.020, over, 0.0)
	var chest: BodySketch.Ring = trunk[4]
	var hips := BodySketch.ring(hem, (HIP_WOMAN if look.woman else HIP_MAN) * _w + over * 0.7, 0.112 * _w + over, 0.134 * _w + over, c)
	# Cloth does not follow the waist: it hangs from the chest down to the hips.
	var loose: float = clampf(0.55 + over * 14.0, 0.0, 1.0) * (0.72 if look.woman else 1.0)
	for r: BodySketch.Ring in trunk:
		if r.at.y < chest.at.y:
			var down: float = inverse_lerp(chest.at.y, hem, r.at.y)
			r.wide = lerpf(r.wide, maxf(r.wide, lerpf(chest.wide, hips.wide, down)), loose)
			r.front = lerpf(r.front, maxf(r.front, lerpf(chest.front, hips.front, down)), loose)
			r.back = lerpf(r.back, maxf(r.back, lerpf(chest.back, hips.back, down)), loose)
			r.color = c
	var first: BodySketch.Ring = trunk[0]
	_belt = Vector3(trunk[1].wide, trunk[1].front, trunk[1].back) / _w + Vector3.ONE * 0.003
	if look.garment == FigureLook.Garment.OVERALL:  # one piece with the trousers
		hips.wide -= 0.012
		hips.front -= 0.008
		hips.back -= 0.012
	var low: Array[BodySketch.Ring] = [
		BodySketch.ring(hem + 0.008, hips.wide - 0.012, hips.front - 0.012, hips.back - 0.012, c * 0.35),
		BodySketch.ring(hem, hips.wide - 0.002, hips.front, hips.back, c * 0.92),
		BodySketch.ring(hem + 0.030, hips.wide, hips.front, hips.back, c),
		BodySketch.ring(lerpf(hem, 1.02, 0.6), lerpf(hips.wide, first.wide, 0.45), lerpf(hips.front, first.front, 0.45), lerpf(hips.back, first.back, 0.45), c)]
	trunk = low + trunk
	if yoke != c:
		split(trunk, YOKE, c, yoke)
	_paint_bands(trunk)
	if bare_neck:
		var above: BodySketch.Ring = trunk.filter(func(r: BodySketch.Ring) -> bool: return r.at.y >= NECK)[0]
		trunk = trunk.filter(func(r: BodySketch.Ring) -> bool: return r.at.y < NECK)
		if look.garment in [FigureLook.Garment.SUMMER_SHIRT, FigureLook.Garment.OVERALL]:  # up to the fold of the collar
			var last: BodySketch.Ring = trunk[-1]
			trunk.append(BodySketch.Ring.new(last.at.lerp(above.at, 0.7), lerpf(last.wide, above.wide, 0.7), lerpf(last.front, above.front, 0.7), lerpf(last.back, above.back, 0.7), last.color))
	else:
		trunk.append(BodySketch.ring(1.488, 0.060, 0.048, 0.062, yoke * 0.4, 0.0, 0.0, 0.012))
	sketch.boxy = 2.3
	sketch.melt = FigureMelt.new(_trunk(c, 1.020, over, 0.0), _shoulder_of(1.0, over), 2.3)
	sketch.part = FigureRig.Part.TORSO
	sketch.loft(trunk, 44, stuff, false, 3)
	sketch.boxy = 2.0


func _paint_bands(rings: Array[BodySketch.Ring]) -> void:
	for i: int in bands.size():
		var odd: bool = i % 2 == 1
		split(rings, bands[i], look.second_color if odd else look.main_color, look.main_color if odd else look.second_color)


## Two colours meet in a clean line at this height.
static func split(rings: Array[BodySketch.Ring], at: float, below: Color, above: Color) -> void:
	for i: int in rings.size() - 1:
		var a: BodySketch.Ring = rings[i]
		var b: BodySketch.Ring = rings[i + 1]
		if (a.at.y - at) * (b.at.y - at) >= 0.0:
			continue
		var up: bool = b.at.y > a.at.y
		for k: int in 2:
			var t: float = inverse_lerp(a.at.y, b.at.y, at) + (0.02 if k == 1 else -0.02)
			rings.insert(i + 1 + k, BodySketch.Ring.new(a.at.lerp(b.at, t), lerpf(a.wide, b.wide, t), lerpf(a.front, b.front, t), lerpf(a.back, b.back, t), above if (k == 1) == up else below, 0.0, a.turn if t < 0.5 else b.turn))
		break
	for r: BodySketch.Ring in rings:
		if r.at.y > at + 0.002:
			r.color = above


func _shoulder_of(side: float, over: float) -> Array[BodySketch.Ring]:
	return _wider(_upper_sleeve(side, look.main_color), over * 0.6)


func _wider(rings: Array[BodySketch.Ring], by: float) -> Array[BodySketch.Ring]:
	for r: BodySketch.Ring in rings:
		var out: float = by * smoothstep(1.41, 1.34, r.at.y)
		r.wide += out
		r.front += out
		r.back += out
	return rings


## Both sleeves. short: height where they end, 0 = down to the wrist.
func _build_arms(over: float, short: float, stuff: int, yoke: Color = look.main_color) -> void:
	_arms_over = over
	for side: float in [-1.0, 1.0]:
		sketch.part = FigureRig.Part.ARM
		var rings: Array[BodySketch.Ring] = _wider(_upper_sleeve(side, look.main_color), over)
		if short > 0.0:
			while rings[-1].at.y < short + 0.02:
				rings.pop_back()
			var last: BodySketch.Ring = rings[-1]
			var way: Vector3 = Vector3(side * 0.012, -0.07, 0.003).normalized() * (last.at.y - short)
			rings.append(BodySketch.Ring.new(last.at + way * 0.75, last.wide + 0.003, last.front + 0.003, last.back + 0.003, last.color, 0.0, last.turn))
			rings.append(BodySketch.Ring.new(last.at + way, last.wide + 0.004, last.front + 0.004, last.back + 0.004, last.color * 0.9, 0.0, last.turn))
			_build_arm_skin(side, short)
			sketch.part = FigureRig.Part.ARM
		else:
			rings.append_array(_wider(_lower_sleeve(side, look.main_color), over))
		if yoke != look.main_color:
			split(rings, YOKE, look.main_color, yoke)
		_paint_bands(rings)
		_close_cuff(rings)
		sketch.loft(rings, 24, stuff, false, 3)


func _build_arm_skin(side: float, from: float) -> void:
	sketch.part = FigureRig.Part.ARM
	sketch.loft(_sleeve([Vector3(0.196, from + 0.035, 0.014), Vector3(0.199, from - 0.010, 0.015), Vector3(0.204, 1.147, 0.018), Vector3(0.208, 1.090, 0.016), Vector3(0.213, 1.030, 0.012), Vector3(0.219, 0.960, 0.007), Vector3(0.2215, 0.915, 0.004), Vector3(0.222, 0.890, 0.002), Vector3(0.222, 0.876, 0.002)],
			[Vector2(0.041, 0.046), Vector2(0.041, 0.046), Vector2(0.037, 0.042), Vector2(0.040, 0.045), Vector2(0.036, 0.041), Vector2(0.026, 0.031), Vector2(0.022, 0.027), Vector2(0.0205, 0.0255), Vector2(0.0130, 0.0190)], side, Color(look.skin, 0.42), 0.86 if look.woman else 1.0, 1.0), 18, BodySketch.Stuff.SKIN, false, 3)


## Bare skin from the shoulders up to the neck.
func _build_throat() -> void:
	sketch.part = FigureRig.Part.TORSO
	var skin := Color(look.skin, 0.42)
	sketch.loft([BodySketch.ring(1.440, 0.100, 0.058, 0.080, skin, 0.0, 0.0, 0.012), BodySketch.ring(1.462, 0.086, 0.057, 0.078, skin, 0.0, 0.0, 0.012), BodySketch.ring(1.482, 0.070, 0.054, 0.070, skin, 0.0, 0.0, 0.012), BodySketch.ring(1.505, 0.056, 0.048, 0.060, skin, 0.0, 0.0, 0.012), BodySketch.ring(1.525, 0.040, 0.032, 0.044, skin, 0.0, 0.0, 0.012)], 30, BodySketch.Stuff.SKIN, false, 2)
	sketch.soften_neck()


## The knitted edge at the neck of a T-shirt, lower in front, and the skin above it.
func _build_round_neck(c: Color) -> void:
	sketch.part = FigureRig.Part.TORSO
	var tilt := Basis(Vector3.RIGHT, -0.05)
	_build_throat()
	var rings: Array[BodySketch.Ring] = []
	var slim: float = 0.93 if look.woman else 1.0
	for p: Vector3 in [Vector3(-0.022, 0.104, 0.80), Vector3(-0.006, 0.107, 1.0), Vector3(0.012, 0.094, 1.0), Vector3(0.014, 0.086, 0.6)]:
		rings.append(BodySketch.Ring.new(Vector3(0, 1.459 + p.x, 0.012), p.y * slim, p.y * 0.70, p.y * 0.90, c * p.z, 0.0, tilt))
	sketch.loft(rings, 34, BodySketch.Stuff.KNIT, false, 2)


## Ribbed hem and cuffs.
func _build_bands(over: float, hem: float) -> void:
	var c: Color = look.main_color * 0.72
	var hips: float = (HIP_WOMAN if look.woman else HIP_MAN) * _w + over
	sketch.part = FigureRig.Part.TORSO
	sketch.boxy = 2.3
	var rings: Array[BodySketch.Ring] = []
	for p: Vector2 in [Vector2(-0.016, -0.018), Vector2(-0.022, -0.006), Vector2(0.010, 0.003), Vector2(0.050, 0.005), Vector2(0.056, -0.006)]:
		rings.append(BodySketch.ring(hem + p.x, hips + p.y, 0.119 * _w + over + p.y, 0.139 * _w + over + p.y, c))
	sketch.loft(rings, 40, BodySketch.Stuff.KNIT)
	sketch.boxy = 2.0
	for side: float in [-1.0, 1.0]:
		sketch.part = FigureRig.Part.ARM
		# Laid on the sleeve itself, so the two never cut through each other.
		sketch.loft(_cuff_over(_wider(_lower_sleeve(side, c), _arms_over), 0.968, 0.006, c), 20, BodySketch.Stuff.KNIT)


## The hood lies round the neck and hangs on the back.
func _build_hood_down(c: Color, lining: Color) -> void:
	sketch.part = FigureRig.CHEST
	sketch.loft([BodySketch.Ring.new(Vector3(0, 1.345, 0.158), 0.030, 0.012, 0.016, c * 0.9), BodySketch.Ring.new(Vector3(0, 1.375, 0.156), 0.088, 0.022, 0.034, c), BodySketch.Ring.new(Vector3(0, 1.430, 0.138), 0.116, 0.032, 0.050, c), BodySketch.Ring.new(Vector3(0, 1.490, 0.112), 0.116, 0.034, 0.054, c), BodySketch.Ring.new(Vector3(0, 1.528, 0.098), 0.098, 0.026, 0.046, c),
			BodySketch.Ring.new(Vector3(0, 1.534, 0.096), 0.080, 0.016, 0.030, lining * 0.8), BodySketch.Ring.new(Vector3(0, 1.505, 0.096), 0.060, 0.008, 0.014, lining * 0.4)], 26, BodySketch.Stuff.CLOTH, true, 3)
	var rim: Array[Vector3] = []
	var thick: Array[float] = []
	for i: int in 13:
		var a: float = lerpf(-2.62, 2.62, i / 12.0)
		var back: float = 0.5 + 0.5 * cos(a)
		rim.append(Vector3(sin(a) * lerpf(0.090, 0.094, back), lerpf(1.452, 1.520, pow(back, 0.7)), cos(a) * lerpf(0.098, 0.088, back) + 0.012))
		thick.append(lerpf(0.004, 0.026, pow(back, 0.4)))
	sketch.rope(rim, thick, 10, BodySketch.Stuff.CLOTH, c, 0.9, 2)


## Front of a loose top at this height, below the chest.
func _belly(y: float, over: float) -> float:
	var chest: float = (0.116 if look.woman else 0.108) + over
	return lerpf(0.113 * _w + over, chest, smoothstep(0.93, 1.12, y)) + 0.004


func _build_front_buttons(over: float) -> void:
	sketch.part = FigureRig.Part.TORSO
	for y: float in [0.980, 1.130, 1.280]:
		var z: float = -_belly(y, over) if y < 1.20 else on_trunk(0.0, y, true, over)
		sketch.ball(Vector3(0.0, y, z - 0.002), Vector3(BUTTON.x, BUTTON.x, BUTTON.y), 10, BodySketch.Stuff.METAL, HORN)


func _build_zip(low: float, high: float, over: float) -> void:
	sketch.part = FigureRig.Part.TORSO
	var path: Array[Vector3] = []
	var wide: Array[float] = []
	for i: int in 9:
		var y: float = lerpf(low, high, i / 8.0)
		path.append(Vector3(0, y, minf(-_belly(y, over), on_trunk(0.0, maxf(y, 1.02), true, over) - 0.003) if y < 1.26 else on_trunk(0.0, y, true, over) - 0.003))
		wide.append(0.0120)
	sketch.rope(path, wide, 6, BodySketch.Stuff.FELT, look.trim_color, 0.35, 2)


## Stands up round the chin, open in front.
func _build_high_collar(over: float) -> void:
	sketch.part = FigureRig.Part.NECKLINE
	var c: Color = look.second_color
	var o: float = over * 0.45
	sketch.loft([BodySketch.ring(1.462, 0.086 + o, 0.068 + o, 0.090 + o, c, 0.0, 0.0, 0.012), BodySketch.ring(1.500, 0.076 + o, 0.068 + o, 0.078 + o, c, 0.0, 0.0, 0.010), BodySketch.ring(1.548, 0.074 + o, 0.076 + o, 0.074 + o, c, 0.0, 0.0, 0.002),
			BodySketch.ring(1.552, 0.069 + o, 0.071 + o, 0.069 + o, look.main_color * 0.6, 0.0, 0.0, 0.002), BodySketch.ring(1.500, 0.060, 0.056, 0.062, look.main_color * 0.3, 0.0, 0.0, 0.010)], 30, BodySketch.Stuff.LEATHER, false, 2)


## A soft collar that is turned down and lies open, with skin or a shirt in the V.
func _build_open_collar(over: float) -> void:
	_build_throat()
	var bare: bool = look.garment != FigureLook.Garment.OVERALL
	_build_opening(1.36, 0.040, over, Color(look.skin, 0.42) if bare else look.second_color, 0.0, BodySketch.Stuff.SKIN if bare else BodySketch.Stuff.LINEN)
	sketch.part = FigureRig.Part.TORSO
	const OPEN: float = 2.72
	var columns: int = sketch.sides(40)
	var rows: Array[PackedVector3Array] = []
	var tints: Array[PackedColorArray] = []
	# Distance from the middle, height behind, height in front, shade: from the tips up over the fold and in again.
	# The outer part lies over the inner one.
	var off: float = 0.012
	for p: Vector4 in [Vector4(0.104, 1.474, 1.418, 0.85), Vector4(0.103, 1.480, 1.428, 1.05), Vector4(0.090, 1.508, 1.468, 1.08), Vector4(0.078, 1.522, 1.486, 1.10), Vector4(0.070, 1.518, 1.480, 0.80), Vector4(0.066, 1.490, 1.462, 0.45)]:
		var row := PackedVector3Array()
		var shades := PackedColorArray()
		for i: int in columns + 1:
			var angle: float = lerpf(-OPEN, OPEN, float(i) / columns)
			var ahead: float = pow(absf(angle) / OPEN, 3.0)
			var at := Vector3(sin(angle) * p.x, lerpf(p.y, p.z, ahead), cos(angle) * p.x * 0.90 + 0.012)
			if at.z < 0.0:
				at.z = minf(at.z, on_trunk(absf(at.x), at.y, true, over) - off)
			row.append(at)
			shades.append(look.main_color * p.w)
		off -= 0.0022
		rows.append(row)
		tints.append(shades)
	sketch.surface(rows, tints, BodySketch.Stuff.CLOTH, false)


## Fitted above, a wide swinging skirt to the knee below, two straps over bare shoulders.
func _build_dress() -> void:
	var c: Color = look.main_color
	var skin := Color(look.skin, 0.42)
	# Shoulders and arms.
	var body: Array[BodySketch.Ring] = _trunk(skin, 1.20, 0.001, 0.0)
	body = body.slice(4)
	# It dives steeply into the neck: two surfaces that nearly touch show a ragged edge.
	for i: int in [1, 2]:
		body[-i].wide *= 0.80 if i == 1 else 0.90
		body[-i].front *= 0.62 if i == 1 else 0.84
		body[-i].back *= 0.80 if i == 1 else 0.92
	sketch.boxy = 2.2
	sketch.melt = FigureMelt.new(_trunk(skin, 1.02, 0.001, 0.0), _wider(_upper_sleeve(1.0, skin), -0.004), 2.2)
	sketch.part = FigureRig.Part.TORSO
	sketch.loft(body, 40, BodySketch.Stuff.SKIN, false, 3)
	sketch.soften_neck()
	for side: float in [-1.0, 1.0]:
		sketch.part = FigureRig.Part.ARM
		var arm: Array[BodySketch.Ring] = _wider(_upper_sleeve(side, skin), -0.004)
		arm.append_array(_wider(_lower_sleeve(side, skin), -0.005))
		sketch.loft(arm, 22, BodySketch.Stuff.SKIN, false, 3)
	sketch.melt = null
	# The upper part ends straight over the breast.
	sketch.part = FigureRig.Part.TORSO
	var top: Array[BodySketch.Ring] = _trunk(c, 1.02, 0.007, 0.0).slice(0, 7)
	top[-1] = BodySketch.ring(1.362, top[-1].wide - 0.004, top[-1].front, top[-1].back, c, 0.0, 0.0, 0.006)
	top.append(BodySketch.ring(1.364, top[-1].wide - 0.010, top[-1].front - 0.010, top[-1].back - 0.010, c * 0.5, 0.0, 0.0, 0.006))
	sketch.loft(top, 40, BodySketch.Stuff.LINEN, false, 3)
	sketch.boxy = 2.0
	for side: float in [-1.0, 1.0]:
		var path: Array[Vector3] = []
		# Arm and trunk swell where they melt together: there the strap lies higher.
		for y: float in [1.355, 1.390, 1.425, 1.455]:
			path.append(Vector3(side * 0.076, y, on_trunk(0.076, y, true, 0.003) - lerpf(0.007, 0.013, smoothstep(1.36, 1.42, y))))
		path.append(Vector3(side * 0.078, 1.499, 0.012))
		for y: float in [1.450, 1.420, 1.390, 1.350]:
			path.append(Vector3(side * 0.072, y, on_trunk(0.072, y, false, 0.003) + lerpf(0.007, 0.012, smoothstep(1.36, 1.42, y))))
		lay_strap(path, 0.001, 0.014, 0.000, BodySketch.Stuff.LINEN, c)
	# Skirt with a broad band at the hem.
	sketch.part = FigureRig.Part.SKIRT
	var rings: Array[BodySketch.Ring] = [BodySketch.ring(DRESS.x + 0.020, DRESS.y * 0.93, DRESS.y * 0.80, DRESS.y * 0.90, c * 0.35)]
	for t: float in [0.0, 0.125, 0.127, 0.25, 0.45, 0.65, 0.80, 0.92, 1.0]:
		var y: float = lerpf(DRESS.x, 1.058, t)
		var wide: float = lerpf(DRESS.y, _waist() + 0.004, pow(t, 0.80))
		rings.append(BodySketch.ring(y, wide, wide * 0.86, wide * lerpf(0.96, 0.84, t), look.second_color if t < 0.126 else c))
	sketch.loft(rings, 48, BodySketch.Stuff.LINEN)
	_build_sash(look.second_color)


func _build_sash(c: Color) -> void:
	sketch.part = FigureRig.Part.TORSO
	var waist: float = _waist()
	var band: Array[BodySketch.Ring] = []
	for p: Vector2 in [Vector2(1.036, 0.004), Vector2(1.038, 0.017), Vector2(1.084, 0.017), Vector2(1.086, 0.004)]:
		band.append(BodySketch.ring(p.x, waist + p.y, waist * 0.84 + p.y, waist * 0.80 + p.y, c))
	sketch.loft(band, 30, BodySketch.Stuff.LINEN)


func _build_suit() -> void:
	for side: float in [-1.0, 1.0]:
		_build_sleeve(side)
	_build_jacket(0.850, 0.017, 0.35, 1.205, 0.0)
	_build_neck()


## The white shirt looks out of the sleeve of the suit.
func _build_cuff(_sleeve_rings: Array[BodySketch.Ring], side: float) -> void:
	sketch.loft(_sleeve([Vector3(0.222, 0.912, 0.004), Vector3(0.222, 0.890, 0.003), Vector3(0.222, 0.886, 0.003)], [Vector2(0.033, 0.036), Vector2(0.033, 0.036), Vector2(0.027, 0.030)], side, COLLAR, 1.0, 1.0), 16, BodySketch.Stuff.LINEN)


func _over() -> float:
	return 0.008


func _sleeve_color() -> Color:
	return look.main_color
