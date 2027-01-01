class_name CraftTools
extends RefCounted
## Tools of wood cutters, quarrymen and herders, like Tools: each stands along
## its own y axis with the right hand at the origin. Edges look towards -z.


## Forged iron, darker and duller than the blades of tools.gd, so that it does
## not mirror the blue sky.
const DULL := Color(0.37, 0.33, 0.30)
const EDGE := Color(0.74, 0.73, 0.70)
## Paint of the big heads, times DULL: light enough to see their planes.
const WROUGHT := Color(0.86, 0.87, 0.92)
## Middle of the cutting edge of the axe: along the shaft, and ahead of it.
const AXE_EDGE := Vector2(0.642, 0.282)


static func _forged(iron: MeshSketch, wood: MeshSketch, color: Color = DULL) -> Node3D:
	var tool: Node3D = Tools.assemble(iron, wood)
	(tool.get_child(0) as MeshInstance3D).material_override = PlainPaint.paint(color, 0.75, 0.2)
	return tool


## Felling axe: a big fan of iron with a beard, a heavy poll behind, a straight shaft of ash.
static func axe() -> Node3D:
	var iron := MeshSketch.new()
	var steel := MeshSketch.new()
	var wood := MeshSketch.new()
	wood.stick(Vector3(0, -0.20, 0.004), Vector3(0, 0.20, 0), 0.0165, 0.0155, 8, Tools.ASH, true)
	wood.stick(Vector3(0, 0.20, 0), Vector3(0, 0.76, -0.004), 0.0155, 0.0190, 8, Tools.ASH, true)
	IronShapes.arm(iron, [Vector3(0.085, 0.660, 0.042), Vector3(0.050, 0.660, 0.050), Vector3(-0.045, 0.660, 0.056)], [0.030, 0.036, 0.034], WROUGHT)
	IronShapes.blade(iron, steel,
			[Vector2(0.606, -0.035), Vector2(0.590, -0.090), Vector2(0.535, -0.160), Vector2(0.482, -0.200), Vector2(0.462, -0.232)],
			[Vector2(0.714, -0.035), Vector2(0.722, -0.090), Vector2(0.764, -0.160), Vector2(0.806, -0.200), Vector2(0.822, -0.232)],
			[0.031, 0.021, 0.015, 0.012, 0.0006], [0.0, 0.004, 0.018, 0.036, 0.050], WROUGHT, Color.WHITE)
	var tool: Node3D = _forged(iron, wood)
	tool.add_child(_forged(steel, null, EDGE))
	return tool


## Pole with a beak to draw logs.
static func hook() -> Node3D:
	var iron := MeshSketch.new()
	var wood := MeshSketch.new()
	wood.stick(Vector3(0, -0.25, 0), Vector3(0, 0.86, 0), 0.0185, 0.0165, 8, Tools.ASH, true)
	iron.stick(Vector3(0, 0.82, 0), Vector3(0, 0.90, 0), 0.025, 0.022, 8, Tools.IRON, true)
	iron.stick(Vector3(0, 0.88, 0.01), Vector3(0, 0.90, -0.10), 0.017, 0.012, 6, Tools.IRON)
	iron.stick(Vector3(0, 0.90, -0.10), Vector3(0, 0.855, -0.19), 0.012, 0.002, 6, Tools.IRON)
	return _forged(iron, wood)


## Pickaxe: a heavy bent iron with a point ahead and a broad edge behind.
static func pick() -> Node3D:
	var iron := MeshSketch.new()
	var steel := MeshSketch.new()
	var wood := MeshSketch.new()
	wood.stick(Vector3(0, -0.20, 0), Vector3(0, 0.20, 0), 0.0175, 0.0165, 8, Tools.ASH, true)
	wood.stick(Vector3(0, 0.20, 0), Vector3(0, 0.71, 0), 0.0165, 0.0200, 8, Tools.ASH, true)
	IronShapes.arm(iron, [Vector3(0.055, 0.626, 0.052), Vector3(-0.055, 0.626, 0.052)], [0.040, 0.040], WROUGHT)
	IronShapes.arm(iron, [Vector3(-0.050, 0.628, 0.040), Vector3(-0.150, 0.618, 0.036), Vector3(-0.240, 0.590, 0.029), Vector3(-0.300, 0.561, 0.022)], [0.031, 0.029, 0.024, 0.018], WROUGHT)
	IronShapes.arm(steel, [Vector3(-0.298, 0.562, 0.022), Vector3(-0.380, 0.510, 0.002)], [0.018, 0.0015], Color.WHITE)
	IronShapes.arm(iron, [Vector3(0.050, 0.628, 0.038), Vector3(0.140, 0.617, 0.030), Vector3(0.215, 0.592, 0.021)], [0.031, 0.034, 0.046], WROUGHT)
	IronShapes.arm(steel, [Vector3(0.213, 0.593, 0.021), Vector3(0.285, 0.556, 0.002)], [0.046, 0.058], Color.WHITE)
	var tool: Node3D = _forged(iron, wood)
	tool.add_child(_forged(steel, null, EDGE))
	return tool
