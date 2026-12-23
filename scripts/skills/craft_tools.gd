class_name CraftTools
extends RefCounted
## Tools of wood cutters, quarrymen and herders, like Tools: each stands along
## its own y axis with the right hand at the origin. Edges look towards -z.


## Forged iron, darker and duller than the blades of tools.gd, so that it does
## not mirror the blue sky.
const DULL := Color(0.37, 0.33, 0.30)
const EDGE := Color(0.74, 0.73, 0.70)


static func _forged(iron: MeshSketch, wood: MeshSketch, color: Color = DULL) -> Node3D:
	var tool: Node3D = Tools.assemble(iron, wood)
	(tool.get_child(0) as MeshInstance3D).material_override = PlainPaint.paint(color, 0.75, 0.2)
	return tool


## Felling axe: narrow blade with a socket, straight shaft of ash.
static func axe() -> Node3D:
	var iron := MeshSketch.new()
	var steel := MeshSketch.new()
	var wood := MeshSketch.new()
	wood.stick(Vector3(0, -0.20, 0.004), Vector3(0, 0.20, 0), 0.0165, 0.0155, 8, Tools.ASH, true)
	wood.stick(Vector3(0, 0.20, 0), Vector3(0, 0.71, -0.004), 0.0155, 0.0150, 8, Tools.ASH, true)
	# Socket behind, then a blade that grows wider towards the edge.
	iron.stick(Vector3(0, 0.625, 0), Vector3(0, 0.690, 0), 0.028, 0.028, 9, Tools.IRON, true)
	iron.box(Vector3(0, 0.658, 0.030), Vector3(0.034, 0.052, 0.022), Tools.IRON)
	_blade(iron, [Vector3(0.020, 0.630, 0.687), Vector3(0.011, 0.615, 0.702), Vector3(0.0065, 0.588, 0.722)], [-0.018, -0.085, -0.150], Tools.IRON)
	_blade(steel, [Vector3(0.0065, 0.588, 0.722), Vector3(0.0006, 0.576, 0.732)], [-0.150, -0.183], Tools.STEEL)
	var tool: Node3D = _forged(iron, wood)
	tool.add_child(_forged(steel, null, EDGE))
	return tool


## sections: x = half thickness, y and z = lower and upper end; depths: along z.
static func _blade(sketch: MeshSketch, sections: Array[Vector3], depths: Array[float], color: Color) -> void:
	for i: int in sections.size() - 1:
		var a: Vector3 = sections[i]
		var b: Vector3 = sections[i + 1]
		var za: float = depths[i]
		var zb: float = depths[i + 1]
		sketch.quad(Vector3(a.x, a.y, za), Vector3(a.x, a.z, za), Vector3(b.x, b.z, zb), Vector3(b.x, b.y, zb), color)
		sketch.quad(Vector3(-b.x, b.y, zb), Vector3(-b.x, b.z, zb), Vector3(-a.x, a.z, za), Vector3(-a.x, a.y, za), color)
		sketch.quad(Vector3(-a.x, a.z, za), Vector3(-b.x, b.z, zb), Vector3(b.x, b.z, zb), Vector3(a.x, a.z, za), color)
		sketch.quad(Vector3(a.x, a.y, za), Vector3(b.x, b.y, zb), Vector3(-b.x, b.y, zb), Vector3(-a.x, a.y, za), color)


## Pole with a beak to draw logs.
static func hook() -> Node3D:
	var iron := MeshSketch.new()
	var wood := MeshSketch.new()
	wood.stick(Vector3(0, -0.25, 0), Vector3(0, 0.86, 0), 0.0185, 0.0165, 8, Tools.ASH, true)
	iron.stick(Vector3(0, 0.82, 0), Vector3(0, 0.90, 0), 0.025, 0.022, 8, Tools.IRON, true)
	iron.stick(Vector3(0, 0.88, 0.01), Vector3(0, 0.90, -0.10), 0.017, 0.012, 6, Tools.IRON)
	iron.stick(Vector3(0, 0.90, -0.10), Vector3(0, 0.855, -0.19), 0.012, 0.002, 6, Tools.IRON)
	return _forged(iron, wood)


## Pickaxe: a slightly bent iron with a point ahead and a narrow edge behind.
static func pick() -> Node3D:
	var iron := MeshSketch.new()
	var wood := MeshSketch.new()
	wood.stick(Vector3(0, -0.20, 0), Vector3(0, 0.62, 0), 0.0175, 0.0165, 8, Tools.ASH, true)
	iron.box(Vector3(0, 0.600, 0), Vector3(0.044, 0.060, 0.070), Tools.IRON)
	iron.stick(Vector3(0, 0.604, -0.02), Vector3(0, 0.594, -0.16), 0.022, 0.017, 6, Tools.IRON)
	iron.stick(Vector3(0, 0.594, -0.16), Vector3(0, 0.560, -0.30), 0.017, 0.002, 6, Tools.IRON)
	iron.stick(Vector3(0, 0.604, 0.02), Vector3(0, 0.588, 0.17), 0.021, 0.015, 6, Tools.IRON)
	iron.box(Vector3(0, 0.580, 0.20), Vector3(0.038, 0.012, 0.07), Tools.IRON)
	return _forged(iron, wood)


static func sledge() -> Node3D:
	var iron := MeshSketch.new()
	var wood := MeshSketch.new()
	wood.stick(Vector3(0, -0.20, 0), Vector3(0, 0.60, 0), 0.0170, 0.0165, 8, Tools.ASH, true)
	iron.hewn(Vector3(0, 0.575, 0), Vector3(0.066, 0.070, 0.165), Tools.IRON, Basis.IDENTITY, MeshSketch.ALL_FACES, RandomNumberGenerator.new(), 0.003)
	return _forged(iron, wood)


## Iron wedge, standing on its edge at the origin, head up.
static func wedge() -> Node3D:
	var iron := MeshSketch.new()
	_blade(iron, [Vector3(0.020, -0.024, 0.024), Vector3(0.001, -0.020, 0.020)], [0.0, -0.17], Tools.IRON)
	iron.box(Vector3(0, 0, 0.004), Vector3(0.048, 0.054, 0.012), Tools.STEEL)
	var tool: Node3D = _forged(iron, null)
	# Built along z: turn it, so that the head looks up.
	var holder := Node3D.new()
	tool.rotation.x = -PI * 0.5
	holder.add_child(tool)
	return holder
