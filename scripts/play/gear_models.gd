class_name GearModels
extends RefCounted
## Shapes of the things in Gear, about 1478. All stand along y, right hand at the origin.

const BRIGHT_IRON := Color(0.50, 0.46, 0.40)
const DARK_IRON := Color(0.33, 0.32, 0.31)


static func make(id: StringName) -> Node3D:
	match id:
		&"sword":
			return Tools.sword(false)
		&"two_hander":
			return two_hander()
		&"halberd":
			return halberd()
		&"spear":
			return spear()
		&"dagger":
			return dagger()
		&"axe":
			return CraftTools.axe()
		&"pickaxe":
			return CraftTools.pick()
		&"cudgel":
			return cudgel()
		&"bow":
			return bow()
		&"crossbow":
			return Tools.crossbow()
		&"hook":
			return grapnel(true)
		&"hoist":
			return hoist_block()
		&"boomerang":
			var bent := Node3D.new()
			var wood: Node3D = Boomerang.model()
			wood.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.UP, Boomerang.BEND), Vector3(0, 0.24, 0))
			bent.add_child(wood)
			return bent
		&"bomb":
			var pot := Node3D.new()
			Bomb.draw(pot)
			return pot
	return Node3D.new()


static func two_hander() -> Node3D:
	var steel := MeshSketch.new()
	var grip := MeshSketch.new()
	_flat(steel, 0.09, 1.02, 0.028, 0.021, 0.0045, Tools.STEEL)
	_flat(steel, 1.02, 1.14, 0.021, 0.001, 0.0045, Tools.STEEL)
	steel.stick(Vector3(0, 0.08, -0.15), Vector3(0, 0.08, 0.15), 0.009, 0.009, 7, Tools.STEEL, true)
	steel.stick(Vector3(0, -0.37, 0), Vector3(0, -0.32, 0), 0.026, 0.030, 9, Tools.STEEL, true)
	grip.stick(Vector3(0, -0.32, 0), Vector3(0, 0.075, 0), 0.0145, 0.0170, 8, Tools.LEATHER)
	return Tools.assemble(steel, grip)


## Broad blade with a hook behind and a spike above, bound to the shaft.
static func halberd() -> Node3D:
	var iron := MeshSketch.new()
	var wood := MeshSketch.new()
	wood.stick(Vector3(0, -0.62, 0), Vector3(0, 1.36, 0), 0.0170, 0.0160, 8, Tools.ASH, true)
	# A tall blade with a slanting edge, a strong beak behind, a long square point.
	var edge := MeshSketch.new()
	IronShapes.blade(iron, edge,
			[Vector2(1.080, -0.012), Vector2(1.060, -0.080), Vector2(0.985, -0.165), Vector2(0.955, -0.200)],
			[Vector2(1.330, -0.012), Vector2(1.345, -0.080), Vector2(1.430, -0.180), Vector2(1.462, -0.222)],
			[0.020, 0.013, 0.010, 0.0006], [0.0, 0.004, 0.022, 0.034], Tools.IRON, Tools.STEEL)
	IronShapes.arm(iron, [Vector3(0.012, 1.215, 0.060), Vector3(0.080, 1.208, 0.040), Vector3(0.150, 1.180, 0.024), Vector3(0.225, 1.120, 0.002)], [0.017, 0.013, 0.010, 0.0015], Tools.STEEL)
	iron.stick(Vector3(0, 1.34, 0), Vector3(0, 1.43, 0), 0.024, 0.026, 4, Tools.STEEL)
	iron.stick(Vector3(0, 1.43, 0), Vector3(0, 1.72, 0), 0.026, 0.002, 4, Tools.STEEL)
	iron.stick(Vector3(0, 1.02, 0), Vector3(0, 1.36, 0), 0.025, 0.025, 8, Tools.IRON, true)
	var tool: Node3D = Tools.assemble(iron, wood, DARK_IRON, 0.45)
	tool.add_child(Tools.assemble(edge, null, CraftTools.EDGE, 0.3))
	return tool


static func spear() -> Node3D:
	var iron := MeshSketch.new()
	var wood := MeshSketch.new()
	wood.stick(Vector3(0, -0.70, 0), Vector3(0, 1.40, 0), 0.0165, 0.0150, 8, Tools.ASH, true)
	iron.stick(Vector3(0, 1.34, 0), Vector3(0, 1.46, 0), 0.020, 0.012, 8, Tools.IRON)
	_flat(iron, 1.46, 1.54, 0.010, 0.030, 0.007, Tools.STEEL)
	_flat(iron, 1.54, 1.72, 0.030, 0.001, 0.007, Tools.STEEL)
	return Tools.assemble(iron, wood, BRIGHT_IRON, 0.4)


static func dagger() -> Node3D:
	var steel := MeshSketch.new()
	var grip := MeshSketch.new()
	_flat(steel, 0.07, 0.36, 0.015, 0.001, 0.0035, Tools.STEEL)
	steel.stick(Vector3(0, 0.068, -0.042), Vector3(0, 0.068, 0.042), 0.009, 0.009, 6, Tools.STEEL, true)
	grip.stick(Vector3(0, -0.055, 0), Vector3(0, 0.062, 0), 0.0135, 0.0145, 8, Tools.LEATHER, true)
	grip.stick(Vector3(0, -0.078, 0), Vector3(0, -0.055, 0), 0.020, 0.022, 8, Tools.ASH, true)
	return Tools.assemble(steel, grip)


static func cudgel() -> Node3D:
	var wood := MeshSketch.new()
	const BARK := Color(0.30, 0.19, 0.10, 0.0)
	wood.stick(Vector3(0, -0.12, 0), Vector3(0, 0.42, 0.01), 0.016, 0.026, 8, BARK, true)
	wood.stick(Vector3(0, 0.42, 0.01), Vector3(0, 0.66, 0), 0.026, 0.038, 8, BARK, true)
	for knob: Vector3 in [Vector3(0.025, 0.50, 0.01), Vector3(-0.022, 0.58, -0.02), Vector3(0.0, 0.62, 0.03)]:
		wood.stick(knob * Vector3(0.4, 1, 0.4), knob * Vector3(1.6, 1, 1.6), 0.018, 0.010, 6, BARK, true)
	return Tools.assemble(null, wood)


## A wooden block with an iron hook below; the rope comes in from above.
static func hoist_block() -> Node3D:
	var wood := MeshSketch.new()
	var iron := MeshSketch.new()
	for side: float in [-1.0, 1.0]:
		wood.box(Vector3(side * 0.045, 0.0, 0), Vector3(0.028, 0.20, 0.13), Color(0.40, 0.25, 0.12, 0.0))
	wood.stick(Vector3(-0.03, 0, 0), Vector3(0.03, 0, 0), 0.055, 0.055, 14, Color(0.52, 0.36, 0.18, 0.0), true)
	iron.stick(Vector3(-0.07, 0, 0), Vector3(0.07, 0, 0), 0.012, 0.012, 8, Color(0.22, 0.22, 0.24, 0.0), true)
	var last := Vector3(0, -0.09, 0)
	for i: int in range(1, 9):
		var turn: float = PI * 0.5 - i * 0.62
		var next := Vector3(0, -0.20 + sin(turn) * 0.065, cos(turn) * 0.065)
		iron.stick(last, next, 0.014, 0.013 if i < 8 else 0.004, 8, Color(0.22, 0.22, 0.24, 0.0), true)
		last = next
	return Tools.assemble(iron, wood)


## Four bent arms on a short shaft; the rope goes through the ring at the origin.
static func grapnel(with_coil: bool = false) -> Node3D:
	var iron := MeshSketch.new()
	iron.stick(Vector3(0, 0.0, 0), Vector3(0, 0.22, 0), 0.012, 0.015, 8, Tools.IRON, true)
	for i: int in 4:
		var out: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + 0.5) / 4.0)
		var bend: Array[Vector3] = [Vector3(0, 0.215, 0), out * 0.065 + Vector3.UP * 0.245, out * 0.115 + Vector3.UP * 0.205, out * 0.135 + Vector3.UP * 0.135]
		for k: int in 3:
			iron.stick(bend[k], bend[k + 1], [0.013, 0.012, 0.010][k], [0.012, 0.010, 0.001][k], 6, Tools.IRON)
	for i: int in 8:
		var from := Vector3(cos(TAU * i / 8.0), sin(TAU * i / 8.0), 0) * 0.026 + Vector3.DOWN * 0.026
		var to := Vector3(cos(TAU * (i + 1) / 8.0), sin(TAU * (i + 1) / 8.0), 0) * 0.026 + Vector3.DOWN * 0.026
		iron.stick(from, to, 0.006, 0.006, 5, Tools.IRON)
	var made: Node3D = Tools.assemble(iron, null, BRIGHT_IRON, 0.45)
	if with_coil:
		var rope: Node3D = coil()
		rope.position = Vector3(0, -0.20, 0)
		made.add_child(rope)
	return made


## Rope in rings, held at the top.
static func coil() -> Node3D:
	var rope := MeshSketch.new()
	const HEMP := Color(0.62, 0.50, 0.31, 0.0)
	for turn: int in 4:
		var wide: float = 0.12 + 0.012 * (turn % 2)
		for i: int in 14:
			var ends: Array[Vector3] = []
			for k: int in 2:
				var a: float = TAU * (i + k) / 14.0
				ends.append(Vector3(sin(a) * wide * 0.75, -0.16 + cos(a) * (wide + 0.03), (turn - 1.5) * 0.022))
			rope.stick(ends[0], ends[1], 0.011, 0.011, 6, HEMP)
	return Tools.assemble(null, rope)


## Only for pictures: in the hand Archery bends its own.
static func bow() -> Node3D:
	var wood := MeshSketch.new()
	var before := Vector3.ZERO
	for i: int in 15:
		var t: float = (i - 7) / 7.0
		var here := Vector3(0, 0.86 * t, 0.17 * t * t)
		if i > 0:
			wood.stick(before, here, lerpf(0.0155, 0.0065, absf((i - 8) / 7.0)), lerpf(0.0155, 0.0065, absf(t)), 7, Color(0.36, 0.20, 0.08, 0.0))
		before = here
	wood.stick(Vector3(0, -0.86, 0.17), Vector3(0, 0.86, 0.17), 0.002, 0.002, 4, Color(0.78, 0.73, 0.60, 0.0))
	return Tools.assemble(null, wood)


## A blade with a ridge: from one height and half width to another.
static func _flat(sketch: MeshSketch, from: float, to: float, wide: float, wide_above: float, thick: float, color: Color) -> void:
	var around: Array[Vector2] = [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]
	for k: int in 4:
		var a: Vector2 = around[k]
		var b: Vector2 = around[(k + 1) % 4]
		sketch.quad(Vector3(a.x * thick, from, a.y * wide), Vector3(a.x * thick * 0.6, to, a.y * wide_above),
				Vector3(b.x * thick * 0.6, to, b.y * wide_above), Vector3(b.x * thick, from, b.y * wide), color)
