class_name FigureGear
extends RefCounted
## Things a person carries: sword, dagger, bag, blanket, stick, baskets.

const STEEL := Color(0.20, 0.195, 0.185)
const BRASS := Color(0.50, 0.36, 0.13)
const WOOD := Color(0.250, 0.125, 0.050)
const WICKER := Color(0.420, 0.255, 0.095)

var look: FigureLook
var sketch: BodySketch


func _init(p_look: FigureLook, p_sketch: BodySketch) -> void:
	look = p_look
	sketch = p_sketch


func build() -> void:
	if look.armed:
		_build_sword()
		_build_dagger()
		_build_bag()
	elif look.garment != FigureLook.Garment.HABIT and not look.is_late():
		_build_purse()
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


## Dagger with a broad guard and pommel, as Swiss men wore it, across the belly.
func _build_dagger() -> void:
	sketch.part = FigureRig.HIPS
	var top := Vector3(0.105, 1.045, -0.128)
	var way: Vector3 = Vector3(-0.42, -0.90, -0.10).normalized()
	var side: Vector3 = Vector3(0.90, -0.42, 0.10).normalized()
	sketch.rope([top, top + way * 0.15, top + way * 0.25], [0.020, 0.017, 0.006], 7, BodySketch.Stuff.LEATHER, look.leather * 0.8, 0.6)
	sketch.rope([top - side * 0.036, top + side * 0.036], [0.009, 0.009], 6, BodySketch.Stuff.METAL, STEEL)
	sketch.rope([top, top - way * 0.095], [0.012, 0.011], 7, BodySketch.Stuff.LEATHER, WOOD)
	sketch.rope([top - way * 0.095 - side * 0.028, top - way * 0.095 + side * 0.028], [0.009, 0.009], 6, BodySketch.Stuff.METAL, STEEL)


## Leather bag on the right hip with a rolled blanket on top, strap over the left shoulder.
func _build_bag() -> void:
	var c: Color = look.leather * 1.55
	sketch.part = FigureRig.BAG
	var turn := Basis(Vector3.UP, -0.75)
	var at := Vector3(0.205, 0.0, 0.125)
	var bag: Array[BodySketch.Ring] = []
	for part: Array in [[0.755, 0.085, 0.030], [0.77, 0.112, 0.048], [0.84, 0.122, 0.058], [0.93, 0.114, 0.050], [0.985, 0.098, 0.030]]:
		bag.append(BodySketch.Ring.new(at + Vector3.UP * part[0], part[1], part[2], part[2], c, 0.0, turn))
	sketch.loft(bag, 16, BodySketch.Stuff.LEATHER, true)
	# Flap with buckle.
	var rows: Array[PackedVector3Array] = []
	var tints: Array[PackedColorArray] = []
	for part: Vector3 in [Vector3(0.835, 0.076, 0.066), Vector3(0.865, 0.108, 0.066), Vector3(0.93, 0.114, 0.060), Vector3(0.99, 0.104, 0.040), Vector3(1.0, 0.096, -0.02)]:
		var row := PackedVector3Array()
		var shades := PackedColorArray()
		for i: int in 9:
			var u: float = i / 4.0 - 1.0
			row.append(at + turn * Vector3(u * part.y, part.x, part.z * (1.0 - 0.35 * u * u) + 0.004))
			shades.append(c * 0.72)
		rows.append(row)
		tints.append(shades)
	sketch.surface(rows, tints, BodySketch.Stuff.LEATHER, false)
	sketch.ball(at + turn * Vector3(0, 0.85, 0.070), Vector3(0.013, 0.016, 0.008), 8, BodySketch.Stuff.METAL, BRASS)
	# Undyed blanket with two dark stripes, held by straps.
	var wool := Color(0.330, 0.200, 0.090)
	var across: Vector3 = turn.x
	var mid: Vector3 = at + Vector3(0, 1.060, 0) + turn.z * 0.012
	var rings: Array[BodySketch.Ring] = []
	var lying := Basis(turn.z, across, turn.z.cross(across))
	for part: Array in [[-0.200, 0.045, 0.7], [-0.195, 0.062, 1.0], [-0.150, 0.066, 1.0], [-0.146, 0.066, 0.28], [-0.122, 0.066, 0.28], [-0.118, 0.066, 1.0], [-0.075, 0.058, 0.9], [0.0, 0.068, 1.0], [0.075, 0.058, 0.9],
			[0.118, 0.066, 1.0], [0.122, 0.066, 0.28], [0.146, 0.066, 0.28], [0.150, 0.066, 1.0], [0.195, 0.062, 1.0], [0.200, 0.045, 0.7]]:
		rings.append(BodySketch.Ring.new(mid + across * part[0], part[1], part[1], part[1], wool * part[2], 0.0, lying))
	sketch.loft(rings, 14, BodySketch.Stuff.CLOTH, true)
	for x: float in [-0.075, 0.075]:
		var p: Vector3 = mid + across * x
		sketch.loft([BodySketch.Ring.new(p - across * 0.012, 0.0635, 0.0635, 0.0635, look.leather, 0.0, lying), BodySketch.Ring.new(p + across * 0.012, 0.0635, 0.0635, 0.0635, look.leather, 0.0, lying)], 14, BodySketch.Stuff.LEATHER)
	# Strap: from the bag over chest and back to the left shoulder.
	sketch.part = FigureRig.Part.TORSO
	var c2: Color = look.leather * 1.1
	const OFF: float = 0.009
	var clothes := FigureClothes.new(look, sketch)
	var strap: Array[Vector3] = [Vector3(0.195, 1.0, 0.06)]
	for p: Vector2 in [Vector2(0.140, 1.10), Vector2(0.105, 1.17), Vector2(0.060, 1.24), Vector2(0.015, 1.31), Vector2(-0.035, 1.38), Vector2(-0.080, 1.435)]:
		strap.append(Vector3(p.x, p.y, clothes.on_trunk(p.x, p.y, false) + OFF))
	strap.append(Vector3(-0.112, 1.478, 0.012))
	for p: Vector2 in [Vector2(-0.090, 1.440), Vector2(-0.055, 1.38), Vector2(-0.010, 1.31), Vector2(0.035, 1.24), Vector2(0.080, 1.17), Vector2(0.120, 1.10)]:
		strap.append(Vector3(p.x, p.y, clothes.on_trunk(p.x, p.y, true) - OFF))
	strap.append(Vector3(0.175, 1.03, -0.07))
	var wide: Array[float] = []
	wide.resize(strap.size())
	wide.fill(0.020)
	sketch.rope(strap, wide, 6, BodySketch.Stuff.LEATHER, c2, 0.3, 2)


func _build_purse() -> void:
	sketch.part = FigureRig.HIPS
	var at := Vector3(0.115, 0.0, -0.135 * look.stoutness)
	sketch.loft([BodySketch.Ring.new(at + Vector3.UP * 0.90, 0.020, 0.012, 0.012, look.leather), BodySketch.Ring.new(at + Vector3.UP * 0.925, 0.042, 0.028, 0.02, look.leather * 1.2), BodySketch.Ring.new(at + Vector3.UP * 0.975, 0.034, 0.022, 0.02, look.leather * 1.2),
			BodySketch.Ring.new(at + Vector3.UP * 1.0, 0.016, 0.012, 0.012, look.leather), BodySketch.Ring.new(at + Vector3.UP * 1.04, 0.014, 0.008, 0.012, look.leather)], 8, BodySketch.Stuff.LEATHER, true)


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
