class_name FightTools
extends RefCounted
## Shapes of the practice weapons. Like all tools they stand along their own y
## axis with the right hand at the origin.

const WOOD := Color(0.42, 0.28, 0.14, 0.0)
## Old iron, more grey than shine.
const DULL := Color(0.36, 0.355, 0.345)
const PALE := Color(0.50, 0.37, 0.21, 0.0)


## Ash shaft with a head cut from a board, wrapped in leather where it hits.
static func halberd() -> Node3D:
	var wood := MeshSketch.new()
	wood.stick(Vector3(0, -0.52, 0), Vector3(0, 1.30, 0), 0.0165, 0.0155, 8, Tools.ASH)
	wood.stick(Vector3(0, 1.29, 0), Vector3(0, 1.58, 0), 0.016, 0.004, 6, PALE)
	# Axe blade towards -z, a hook behind it.
	for side: float in [-1.0, 1.0]:
		var x: float = side * 0.011
		var blade: Array[Vector3] = [Vector3(x, 1.04, -0.015), Vector3(x, 1.27, -0.015), Vector3(x * 0.4, 1.31, -0.185), Vector3(x * 0.4, 1.00, -0.170)]
		var hook: Array[Vector3] = [Vector3(x, 1.12, 0.015), Vector3(x, 1.22, 0.015), Vector3(x * 0.3, 1.145, 0.135), Vector3(x * 0.3, 1.125, 0.130)]
		if side > 0.0:
			hook.reverse()
		else:
			blade.reverse()
		wood.quad(blade[0], blade[1], blade[2], blade[3], PALE)
		wood.quad(hook[0], hook[1], hook[2], hook[3], PALE)
	wood.stick(Vector3(0, 1.00, -0.170), Vector3(0, 1.31, -0.186), 0.009, 0.009, 6, Tools.LEATHER)
	for up: float in [1.02, 1.24]:
		wood.stick(Vector3(0, up, 0), Vector3(0, up + 0.05, 0), 0.021, 0.021, 8, Tools.LEATHER)
	return Tools.assemble(null, wood)


static func dagger() -> Node3D:
	var wood := MeshSketch.new()
	wood.box(Vector3(0, 0.21, 0), Vector3(0.009, 0.27, 0.026), WOOD)
	wood.stick(Vector3(0, 0.34, 0), Vector3(0, 0.40, 0), 0.010, 0.002, 5, WOOD)
	wood.stick(Vector3(0, 0.068, -0.040), Vector3(0, 0.068, 0.040), 0.009, 0.009, 6, WOOD)
	wood.stick(Vector3(0, -0.055, 0), Vector3(0, 0.062, 0), 0.0135, 0.0145, 8, Tools.LEATHER)
	wood.stick(Vector3(0, -0.075, 0), Vector3(0, -0.055, 0), 0.020, 0.022, 8, WOOD)
	return Tools.assemble(null, wood)


## Round, a good foot wide, with an iron boss over the fist. Faces -z; the
## handle lies across, along y.
static func buckler() -> Node3D:
	const WIDE: float = 0.165
	var wood := MeshSketch.new()
	var iron := MeshSketch.new()
	const RED := Color(0.33, 0.055, 0.035, 0.0)
	wood.stick(Vector3(0, 0, -0.036), Vector3(0, 0, -0.050), WIDE, WIDE * 0.97, 22, RED)
	wood.disc(Vector3(0, 0, -0.050), Vector3.FORWARD, WIDE * 0.97, 22, RED)
	wood.disc(Vector3(0, 0, -0.036), Vector3.BACK, WIDE, 22, WOOD)
	wood.stick(Vector3(0, -0.075, 0), Vector3(0, 0.075, 0), 0.013, 0.013, 7, Tools.LEATHER)
	for end: float in [-0.075, 0.075]:
		wood.stick(Vector3(0, end, 0), Vector3(0, end * 1.12, -0.040), 0.011, 0.011, 5, Tools.LEATHER)
	# Boss: two rings and a cap.
	iron.stick(Vector3(0, 0, -0.050), Vector3(0, 0, -0.078), 0.066, 0.052, 14, DULL)
	iron.stick(Vector3(0, 0, -0.078), Vector3(0, 0, -0.098), 0.052, 0.020, 14, DULL)
	iron.disc(Vector3(0, 0, -0.098), Vector3.FORWARD, 0.020, 14, DULL)
	for k: int in 22:
		var a: float = TAU * k / 22.0
		var b: float = TAU * (k + 1) / 22.0
		iron.stick(Vector3(cos(a), sin(a), 0) * WIDE + Vector3(0, 0, -0.044), Vector3(cos(b), sin(b), 0) * WIDE + Vector3(0, 0, -0.044), 0.009, 0.009, 5, DULL)
		if k % 4 == 0:
			iron.stick(Vector3(cos(a), sin(a), 0) * 0.115 + Vector3(0, 0, -0.048), Vector3(cos(a), sin(a), 0) * 0.115 + Vector3(0, 0, -0.058), 0.009, 0.005, 6, DULL)
	return Tools.assemble(iron, wood, DULL, 0.62)
