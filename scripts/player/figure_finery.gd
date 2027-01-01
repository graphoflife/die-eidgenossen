class_name FigureFinery
extends RefCounted
## What goes over the clothes of 1478 for special people: a breastplate, puffed
## feast-day sleeves, the fur and broad belt of a rich lady. Drawn after FigureClothes.

const STEEL := Color(0.150, 0.155, 0.165)
const GOLD := Color(0.560, 0.380, 0.110)
## Breastplate over the doublet, metres of thickness, and where it ends at the neck.
const PLATE: float = 0.027
const PLATE_TOP: float = 1.418
## Heights of the lower edges of the steel hoops over the hips.
const HOOPS: Array[float] = [0.990, 0.930, 0.866]
## The feast sleeve swells to this half width above the elbow.
const PUFF: float = 0.086

var look: FigureLook
var sketch: BodySketch
var clothes: FigureClothes


func _init(of: FigureClothes) -> void:
	clothes = of
	look = of.look
	sketch = of.sketch


func build() -> void:
	sketch.melt = null
	if look.breastplate:
		_build_plate()
		_build_hoops()
		for side: float in [-1.0, 1.0]:
			_build_shoulder_plates(side)
	if look.festive:
		for side: float in [-1.0, 1.0]:
			_build_puff(side)
	if look.rich:
		_build_fur_neck()
		_build_broad_belt()


# ---- armour ----

func _build_plate() -> void:
	sketch.part = FigureRig.Part.TORSO
	var rings: Array[BodySketch.Ring] = clothes._trunk(STEEL, 1.02, PLATE, 0.0).filter(func(r: BodySketch.Ring) -> bool: return r.at.y > 1.03 and r.at.y < PLATE_TOP)
	for r: BodySketch.Ring in rings:
		r.color = STEEL
	# The edges are rolled over; at the arms they stay clear of the shoulders.
	var top: BodySketch.Ring = rings[-1]
	rings[-2].wide *= 0.95
	top.wide *= 0.82
	rings.append(BodySketch.Ring.new(top.at + Vector3.UP * 0.010, top.wide + 0.003, top.front + 0.004, top.back + 0.003, STEEL * 1.25))
	rings.append(BodySketch.Ring.new(top.at + Vector3.UP * 0.014, top.wide - 0.008, top.front - 0.008, top.back - 0.008, STEEL * 0.4))
	sketch.boxy = 2.2
	# A keel down the middle of the chest.
	sketch.creases = func(p: Vector3, a: float, _t: float) -> float: return 0.013 * exp(-pow(angle_difference(a, PI) / 0.16, 2.0)) * smoothstep(1.02, 1.16, p.y) * smoothstep(1.43, 1.36, p.y)
	sketch.loft(rings, 44, BodySketch.Stuff.METAL, false, 3)
	sketch.creases = Callable()
	sketch.boxy = 2.0
	for side: float in [-1.0, 1.0]:  # straps over the shoulders
		var strap: Array[Vector3] = []
		for y: float in [1.400, 1.440]:
			strap.append(Vector3(side * 0.088, y, clothes.on_trunk(0.088, y, true, 0.030) - 0.002))
		strap.append(Vector3(side * 0.094, 1.482, 0.012))
		for y: float in [1.440, 1.400]:
			strap.append(Vector3(side * 0.088, y, clothes.on_trunk(0.088, y, false, 0.030) + 0.002))
		clothes.lay_strap(strap, PLATE, 0.022, 0.005, BodySketch.Stuff.LEATHER, look.leather)


## Three hoops that lap over each other like tiles.
func _build_hoops() -> void:
	sketch.part = FigureRig.Part.SKIRT
	var w: float = look.stoutness
	var above: float = 1.045
	for i: int in HOOPS.size():
		var low: float = HOOPS[i]
		var wide: float = (0.168 + 0.022 * i) * w
		sketch.loft([
			BodySketch.ring(low + 0.004, wide - 0.010, wide * 0.80 - 0.010, wide * 0.90 - 0.010, STEEL * 0.35),
			BodySketch.ring(low, wide, wide * 0.80, wide * 0.90, STEEL * 1.7),
			BodySketch.ring(low + 0.008, wide + 0.001, wide * 0.80 + 0.001, wide * 0.90 + 0.001, STEEL * 1.4),
			BodySketch.ring(low + 0.020, wide - 0.004, wide * 0.80 - 0.004, wide * 0.90 - 0.004, STEEL),
			BodySketch.ring(above, wide - 0.020, wide * 0.80 - 0.018, wide * 0.90 - 0.020, STEEL * 0.45)], 48, BodySketch.Stuff.METAL)
		above = low + 0.012


func _build_shoulder_plates(side: float) -> void:
	sketch.part = FigureRig.Part.ARM
	var slim: float = 0.84 if look.woman else 1.0
	var from: Vector3 = Vector3(0.120, 1.418, 0.010)
	for i: int in 3:
		var way: Array[Vector3] = [from, from + Vector3(0.026, -0.030, 0.0), from + Vector3(0.040, -0.062, 0.001), from + Vector3(0.041, -0.066, 0.001)]
		var out: float = 0.0800 - i * 0.0055
		var size: Array[Vector2] = [Vector2(out - 0.012, out - 0.006), Vector2(out, out + 0.004), Vector2(out + 0.002, out + 0.006), Vector2(out - 0.010, out - 0.006)]
		var rings: Array[BodySketch.Ring] = clothes._sleeve(way, size, side, STEEL, slim, 1.0)
		rings[-1].color = STEEL * 0.35
		rings[-2].color = STEEL * 1.7
		sketch.loft(rings, 24, BodySketch.Stuff.METAL, false, 2)
		from += Vector3(0.026 - i * 0.008, -0.046, 0.001)


# ---- feast days ----

## A ball of cloth in strips between shoulder and elbow.
func _build_puff(side: float) -> void:
	sketch.part = FigureRig.Part.ARM
	var slim: float = 0.86 if look.woman else 1.0
	var way: Array[Vector3] = [Vector3(0.158, 1.362, 0.010), Vector3(0.166, 1.350, 0.010), Vector3(0.178, 1.310, 0.011), Vector3(0.188, 1.265, 0.013), Vector3(0.196, 1.222, 0.015), Vector3(0.2005, 1.190, 0.016), Vector3(0.2015, 1.184, 0.016)]
	var size: Array[Vector2] = [Vector2(0.060, 0.066), Vector2(0.070, 0.076), Vector2(PUFF, PUFF), Vector2(PUFF + 0.003, PUFF + 0.003), Vector2(0.076, 0.078), Vector2(0.058, 0.062), Vector2(0.040, 0.044)]
	var rings: Array[BodySketch.Ring] = clothes._sleeve(way, size, side, look.second_color, slim, 1.0)
	sketch.loft(rings, 30, BodySketch.Stuff.LINEN, false, 2)
	const STRIPS: int = 6
	for s: int in STRIPS:
		var a: float = TAU * s / STRIPS
		var path: Array[Vector3] = []
		for r: BodySketch.Ring in rings:
			path.append(r.at + r.turn * Vector3(sin(a) * (r.wide + 0.001), 0.0, cos(a) * (r.front + 0.001)))
		var c: Color = look.main_color if s % 2 == 0 else look.trim_color
		sketch.rope(path, [0.014, 0.021, 0.025, 0.025, 0.022, 0.017, 0.013], 8, BodySketch.Stuff.CLOTH, c, 0.55, 2)


# ---- a rich lady ----

## Broad fur from the shoulders down to the belt in a V, a gold cloth between, one large jewel.
func _build_fur_neck() -> void:
	sketch.part = FigureRig.Part.TORSO
	var middle: Array[Vector3] = []
	var wide: Array[float] = []
	for p: Vector2 in [Vector2(1.115, 0.012), Vector2(1.150, 0.018), Vector2(1.230, 0.030), Vector2(1.310, 0.050), Vector2(1.385, 0.062), Vector2(1.440, 0.060)]:
		middle.append(Vector3(0, p.x, clothes.on_trunk(0.0, p.x, true, 0.008) - 0.001))
		wide.append(p.y)
	sketch.rope(middle, wide, 12, BodySketch.Stuff.CLOTH, look.trim_color, 0.16, 2)
	for side: float in [-1.0, 1.0]:
		var edge: Array[Vector3] = []
		for p: Vector2 in [Vector2(0.010, 1.140), Vector2(0.034, 1.220), Vector2(0.060, 1.310), Vector2(0.082, 1.390), Vector2(0.094, 1.440)]:
			edge.append(Vector3(side * p.x, p.y, clothes.on_trunk(p.x, p.y, true, 0.010) - 0.004))
		edge.append(Vector3(side * 0.098, 1.476, 0.012))
		edge.append(Vector3(side * 0.066, 1.470, clothes.on_trunk(0.066, 1.455, false, 0.010) + 0.002))
		edge.append(Vector3(0.0, 1.462, clothes.on_trunk(0.0, 1.450, false, 0.010) + 0.004))
		sketch.rope(edge, [0.018, 0.024, 0.029, 0.032, 0.032, 0.030, 0.028, 0.028], 12, BodySketch.Stuff.FUR, look.second_color, 0.55, 3)
	sketch.ball(Vector3(0, 1.375, clothes.on_trunk(0.0, 1.375, true, 0.010) - 0.012), Vector3(0.020, 0.024, 0.010), 12, BodySketch.Stuff.METAL, GOLD)


func _build_broad_belt() -> void:
	sketch.part = FigureRig.Part.TORSO
	var rings: Array[BodySketch.Ring] = []
	for p: Vector2 in [Vector2(1.070, 0.004), Vector2(1.072, 0.018), Vector2(1.100, 0.020), Vector2(1.128, 0.018), Vector2(1.130, 0.004)]:
		var waist: float = clothes._waist()
		rings.append(BodySketch.ring(p.x, waist + p.y, waist * 0.84 + p.y, waist * 0.78 + p.y, look.trim_color * (0.8 if p.y < 0.01 else 1.0)))
	sketch.boxy = 2.2
	sketch.loft(rings, 36, BodySketch.Stuff.CLOTH)
	sketch.boxy = 2.0
	sketch.ball(Vector3(0, 1.100, -(clothes._waist() * 0.84 + 0.020)), Vector3(0.020, 0.022, 0.006), 12, BodySketch.Stuff.METAL, GOLD)
