class_name FigureGear
extends RefCounted
## Things a person carries: sword, bag, horn, stick, baskets.

const STEEL := Color(0.20, 0.195, 0.185)
const BRASS := Color(0.50, 0.36, 0.13)
const WOOD := Color(0.250, 0.125, 0.050)
const WICKER := Color(0.420, 0.255, 0.095)
## Thickness of the clothes under a strap, metres.
const CLOTH: float = 0.012

var look: FigureLook
var sketch: BodySketch


func _init(p_look: FigureLook, p_sketch: BodySketch) -> void:
	look = p_look
	sketch = p_sketch


func build() -> void:
	if look.armed:
		_build_sword()
		_build_bag()
	if look.horn:
		_build_horn()
	match look.carries:
		FigureLook.Carries.STICK:
			_build_pole(1.15, 0.0)
		FigureLook.Carries.BOAT_HOOK:
			_build_pole(2.5, 0.06)
		FigureLook.Carries.BACK_BASKET:
			_build_back_basket()
		FigureLook.Carries.HAND_BASKET:
			_build_hand_basket()


## Plain sword on the left hip, point down and back.
func _build_sword() -> void:
	sketch.part = FigureRig.SWORD
	var top := Vector3(-0.215, 1.03, -0.055)
	var way: Vector3 = Vector3(-0.10, -0.76, 0.56).normalized()
	var side: Vector3 = Vector3(0.0, 0.56, 0.76).normalized()
	var sheath: Color = look.leather * 0.75
	sketch.rope([top + way * 0.02, top + way * 0.35, top + way * 0.72, top + way * 0.79], [0.027, 0.024, 0.019, 0.006], 8, BodySketch.Stuff.LEATHER, sheath, 0.45)
	sketch.rope([top + way * 0.71, top + way * 0.77, top + way * 0.80], [0.021, 0.017, 0.007], 8, BodySketch.Stuff.METAL, BRASS, 0.55)
	sketch.rope([top + way * 0.015, top + way * 0.05], [0.030, 0.029], 8, BodySketch.Stuff.METAL, BRASS, 0.55)
	sketch.part = FigureRig.HILT
	# Bent cross-guard, wound grip, round pommel.
	sketch.rope([top + side * 0.105 + way * 0.030, top + side * 0.06, top, top - side * 0.06, top - side * 0.105 - way * 0.030], [0.010, 0.0085, 0.0095, 0.0085, 0.010], 7, BodySketch.Stuff.METAL, STEEL)
	sketch.rope([top, top - way * 0.06, top - way * 0.135], [0.0135, 0.0165, 0.012], 8, BodySketch.Stuff.LEATHER, look.leather * 1.3)
	sketch.ball(top - way * 0.158, Vector3(0.026, 0.026, 0.026), 10, BodySketch.Stuff.METAL, STEEL)


## One large leather bag with a dark flap on the right hip, strap over the left shoulder.
func _build_bag() -> void:
	var c: Color = look.leather * 1.8
	sketch.part = FigureRig.BAG
	var turn := Basis(Vector3.UP, -0.75)
	var at := Vector3(0.205, 0.0, 0.125)
	sketch.boxy = 3.0
	# Height, half width, half depth.
	for piece: Array in [[c, Vector3(0.755, 0.090, 0.036), Vector3(0.780, 0.114, 0.054), Vector3(0.950, 0.114, 0.054), Vector3(0.985, 0.098, 0.036)],
			[c * 0.62, Vector3(0.872, 0.112, 0.052), Vector3(0.870, 0.120, 0.061), Vector3(0.955, 0.120, 0.060), Vector3(0.995, 0.100, 0.038)]]:
		var rings: Array[BodySketch.Ring] = []
		for p: Vector3 in piece.slice(1):
			rings.append(BodySketch.Ring.new(at + Vector3.UP * p.x, p.y, p.z, p.z, piece[0], 0.0, turn))
		sketch.loft(rings, 16, BodySketch.Stuff.LEATHER, true)
	sketch.boxy = 2.0
	_build_strap()


func _build_strap() -> void:
	const OFF: float = 0.010
	sketch.part = FigureRig.Part.TORSO
	var clothes := FigureClothes.new(look, sketch)
	var strap: Array[Vector3] = [Vector3(0.195, 1.0, 0.06)]
	for p: Vector2 in [Vector2(0.140, 1.10), Vector2(0.105, 1.17), Vector2(0.060, 1.24), Vector2(0.015, 1.31), Vector2(-0.035, 1.38), Vector2(-0.080, 1.435)]:
		strap.append(Vector3(p.x, p.y, clothes.on_trunk(p.x, p.y, false) + OFF))
	strap.append(Vector3(-0.108, 1.467, 0.012))
	for p: Vector2 in [Vector2(-0.090, 1.440), Vector2(-0.055, 1.38), Vector2(-0.010, 1.31), Vector2(0.035, 1.24), Vector2(0.080, 1.17), Vector2(0.120, 1.10)]:
		strap.append(Vector3(p.x, p.y, clothes.on_trunk(p.x, p.y, true) - OFF))
	strap.append(Vector3(0.175, 1.03, -0.07))
	clothes.lay_strap(strap, CLOTH, 0.030, OFF, BodySketch.Stuff.LEATHER, look.leather * 1.5)


## A cow's horn on the right hip, on a green cord over the left shoulder.
func _build_horn() -> void:
	sketch.part = FigureRig.BAG
	var path: Array[Vector3] = [Vector3(0.232, 0.965, 0.115), Vector3(0.236, 0.900, 0.085), Vector3(0.236, 0.858, 0.020), Vector3(0.232, 0.862, -0.055), Vector3(0.224, 0.905, -0.110)]
	sketch.rope(path, [0.010, 0.017, 0.026, 0.034, 0.040], 14, BodySketch.Stuff.LEATHER, Color(0.420, 0.300, 0.160), 1.0, 3)
	sketch.ball(path[4] + Vector3(0.0, 0.004, -0.005), Vector3(0.036, 0.034, 0.012), 12, BodySketch.Stuff.LEATHER, Color(0.050, 0.030, 0.018))
	for i: int in [0, 3]:
		sketch.ball(path[i], Vector3.ONE * (0.016 if i == 0 else 0.038), 12, BodySketch.Stuff.METAL, BRASS)
	sketch.part = FigureRig.Part.TORSO
	var clothes := FigureClothes.new(look, sketch)
	var cord: Array[Vector3] = [Vector3(0.232, 0.965, 0.115), Vector3(0.205, 1.020, 0.095)]
	for p: Vector2 in [Vector2(0.140, 1.10), Vector2(0.080, 1.205), Vector2(0.015, 1.31), Vector2(-0.060, 1.41)]:
		cord.append(Vector3(p.x, p.y, clothes.on_trunk(p.x, p.y, false) + 0.006))
	cord.append(Vector3(-0.108, 1.465, 0.012))
	for p: Vector2 in [Vector2(-0.070, 1.405), Vector2(-0.010, 1.31), Vector2(0.056, 1.205), Vector2(0.120, 1.10)]:
		cord.append(Vector3(p.x, p.y, clothes.on_trunk(p.x, p.y, true) - 0.006))
	cord.append(Vector3(0.190, 1.000, -0.075))
	cord.append(Vector3(0.230, 0.885, -0.055))
	var thick: Array[float] = []
	thick.resize(cord.size())
	thick.fill(0.0100)
	sketch.rope(cord, thick, 7, BodySketch.Stuff.CLOTH, look.trim_color, 1.0, 2)


## Stands upright in the right hand while the forearm points forward, so it
## is drawn along the hand's own forward axis.
func _build_pole(long: float, hook: float) -> void:
	sketch.part = FigureRig.HAND_R
	var grip := Vector3(0.205, 0.805, 0.0)
	var up: Vector3 = Vector3.FORWARD
	var below: float = FigureMotion.STICK_GRIP
	sketch.rope([grip - up * below, grip - up * below * 0.4, grip + up * (long - below) * 0.5, grip + up * (long - below)], [0.014, 0.016, 0.017, 0.015], 7, BodySketch.Stuff.LEATHER, WOOD)
	if hook > 0.0:
		var tip: Vector3 = grip + up * (long - below)
		sketch.rope([tip - up * 0.12, tip, tip + up * 0.10], [0.021, 0.019, 0.004], 6, BodySketch.Stuff.METAL, STEEL * 0.6)
		sketch.rope([tip, tip + up * 0.03 + Vector3.UP * hook, tip - up * 0.05 + Vector3.UP * hook * 1.5], [0.010, 0.009, 0.004], 5, BodySketch.Stuff.METAL, STEEL * 0.6)


## Tall carrying basket with straps, full of firewood.
func _build_back_basket() -> void:
	sketch.part = FigureRig.CHEST
	var c: Color = WICKER
	sketch.loft([BodySketch.ring(0.90, 0.125, 0.09, 0.09, c * 0.7, 0.0, 0.0, 0.25), BodySketch.ring(1.15, 0.165, 0.10, 0.125, c, 0.0, 0.0, 0.265), BodySketch.ring(1.50, 0.205, 0.12, 0.165, c, 0.0, 0.0, 0.285),
			BodySketch.ring(1.525, 0.216, 0.13, 0.175, c * 1.2, 0.0, 0.0, 0.285), BodySketch.ring(1.535, 0.195, 0.11, 0.155, c * 0.8, 0.0, 0.0, 0.285), BodySketch.ring(1.40, 0.17, 0.09, 0.13, c * 0.3, 0.0, 0.0, 0.285)], 16, BodySketch.Stuff.WICKER)
	for i: int in 9:
		var a: float = i * 2.4
		var at := Vector3(sin(a) * 0.05 * sqrt(i), 1.42, 0.285 + cos(a) * 0.032 * sqrt(i))
		sketch.rope([at, at + Vector3(sin(a * 1.7) * 0.05, 0.26 + 0.07 * sin(a * 3.1), cos(a * 1.3) * 0.04)], [0.030, 0.026], 6, BodySketch.Stuff.LEATHER, WOOD * (1.0 + 0.5 * sin(a)))
	for side: float in [-1.0, 1.0]:
		sketch.rope([Vector3(side * 0.10, 1.42, 0.18), Vector3(side * 0.125, 1.475, 0.03), Vector3(side * 0.140, 1.38, -0.128), Vector3(side * 0.165, 1.22, -0.115), Vector3(side * 0.18, 1.06, 0.03), Vector3(side * 0.12, 1.0, 0.17)],
				[0.022, 0.022, 0.022, 0.020, 0.018, 0.018], 6, BodySketch.Stuff.LEATHER, look.leather * 1.2, 0.35)


func _build_hand_basket() -> void:
	sketch.part = FigureRig.HAND_L
	var c: Color = WICKER
	var x: float = -0.225
	sketch.loft([BodySketch.ring(0.50, 0.075, 0.11, 0.11, c * 0.6, 0.0, x), BodySketch.ring(0.51, 0.095, 0.135, 0.135, c * 0.8, 0.0, x), BodySketch.ring(0.63, 0.115, 0.165, 0.165, c, 0.0, x), BodySketch.ring(0.645, 0.118, 0.170, 0.170, c * 1.2, 0.0, x),
			BodySketch.ring(0.64, 0.105, 0.155, 0.155, c * 0.6, 0.0, x), BodySketch.ring(0.60, 0.09, 0.13, 0.13, c * 0.4, 0.0, x)], 14, BodySketch.Stuff.WICKER)
	sketch.rope([Vector3(x, 0.63, -0.155), Vector3(x, 0.735, -0.10), Vector3(x, 0.768, 0.0), Vector3(x, 0.735, 0.10), Vector3(x, 0.63, 0.155)], [0.011, 0.011, 0.012, 0.011, 0.011], 6, BodySketch.Stuff.WICKER, c)
	for i: int in 6:
		sketch.ball(Vector3(x + 0.045 * sin(i * 2.1), 0.645, -0.09 + 0.036 * i), Vector3(0.036, 0.032, 0.036), 7, BodySketch.Stuff.SKIN, [Color(0.36, 0.07, 0.03), Color(0.46, 0.33, 0.10), Color(0.30, 0.34, 0.07)][i % 3])
