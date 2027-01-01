class_name Tools
extends RefCounted
## Shapes of what the hands hold. Every tool stands along its own y axis, with
## the right hand at the origin.

const STEEL := Color(0.76, 0.69, 0.58)
const IRON := Color(0.20, 0.19, 0.185)
const LEATHER := Color(0.16, 0.075, 0.035, 0.0)
const ASH := Color(0.48, 0.33, 0.17, 0.0)

static var _metals: Dictionary = {}
## Parts of a place may be built on several cores at once.
static var _lock := Mutex.new()


static func metal(color: Color, roughness: float) -> StandardMaterial3D:
	_lock.lock()
	var key: String = "%s %.2f" % [color, roughness]
	if not _metals.has(key):
		var paint := StandardMaterial3D.new()
		paint.albedo_color = color
		# More than this and a blade is as blue as the sky it mirrors.
		paint.metallic = 0.12
		paint.metallic_specular = 0.75
		paint.roughness = roughness
		_metals[key] = paint
	var found: StandardMaterial3D = _metals[key]
	_lock.unlock()
	return found


static func forget() -> void:
	_metals.clear()


## Blade and wooden parts have different surfaces.
static func assemble(steel: MeshSketch, wood: MeshSketch, color: Color = STEEL, roughness: float = 0.28) -> Node3D:
	var tool := Node3D.new()
	if steel != null and not steel.is_empty():
		var part := MeshInstance3D.new()
		part.mesh = steel.commit()
		part.material_override = metal(color, roughness)
		tool.add_child(part)
	if wood != null and not wood.is_empty():
		BuildingParts.add_mesh(tool, wood)
	return tool


## Long sword of the time, for one and a half hands. wooden = for practice.
static func sword(wooden: bool) -> Node3D:
	var grip := MeshSketch.new()
	var blade: MeshSketch = grip if wooden else MeshSketch.new()
	var color := Color(0.42, 0.28, 0.14, 0.0) if wooden else STEEL
	# Flat diamond: wide across the edge (local z), thin along x.
	const LENGTH: float = 0.92
	var root: float = 0.075
	for part: Array in [[root, root + LENGTH * 0.86, 0.032, 0.023], [root + LENGTH * 0.86, root + LENGTH, 0.023, 0.002]]:
		var a: Array[Vector3] = []
		var b: Array[Vector3] = []
		for k: Vector2 in [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]:
			var thick: float = 0.011 if wooden else 0.0048
			a.append(Vector3(k.x * thick, part[0], k.y * part[2]))
			b.append(Vector3(k.x * thick * 0.7, part[1], k.y * part[3]))
		for k: int in 4:
			var l: int = (k + 1) % 4
			blade.quad(a[k], b[k], b[l], a[l], color)
	blade.stick(Vector3(0, 0.068, -0.105), Vector3(0, 0.068, 0.105), 0.008, 0.008, 6, color)
	blade.stick(Vector3(0, -0.235, 0), Vector3(0, -0.205, 0), 0.024, 0.026, 8, color)
	grip.stick(Vector3(0, -0.205, 0), Vector3(0, 0.062, 0), 0.0145, 0.0165, 8, LEATHER)
	return assemble(null if wooden else blade, grip)


## From the middle of its shaft to the face of the smith's hammer, and half the thickness of the hot iron.
const HAMMER_FACE: float = 0.092
const HOT_IRON: float = 0.012


static func hammer() -> Node3D:
	var head := MeshSketch.new()
	# A thick block, a little wider at the face, the back drawn out to a blunt wedge.
	IronShapes.arm(head, [Vector3(-HAMMER_FACE, 0.270, 0.036), Vector3(-0.070, 0.270, 0.040), Vector3(-0.058, 0.270, 0.032), Vector3(0.036, 0.270, 0.034), Vector3(0.100, 0.270, 0.012)], [0.036, 0.040, 0.030, 0.032, 0.036], IRON)
	var shaft := MeshSketch.new()
	shaft.stick(Vector3(0, -0.10, 0), Vector3(0, 0.325, 0), 0.014, 0.014, 7, ASH, true)
	return assemble(head, shaft, IRON, 0.5)


static func tongs() -> Node3D:
	var iron := MeshSketch.new()
	for side: float in [-1.0, 1.0]:
		iron.stick(Vector3(side * 0.020, -0.12, 0), Vector3(-side * 0.006, 0.26, 0), 0.006, 0.007, 5, IRON)
		iron.stick(Vector3(-side * 0.006, 0.26, 0), Vector3(-side * 0.012, 0.36, 0), 0.008, 0.006, 5, IRON)
	return assemble(iron, null, IRON, 0.55)


static func arrow(short: bool) -> Node3D:
	var iron := MeshSketch.new()
	var wood := MeshSketch.new()
	var long: float = 0.40 if short else 0.80
	wood.stick(Vector3(0, 0, 0), Vector3(0, long, 0), 0.0065 if short else 0.0050, 0.0055, 5, ASH)
	iron.stick(Vector3(0, long - 0.01, 0), Vector3(0, long + 0.055, 0), 0.009, 0.001, 4, IRON)
	for k: int in 3:
		var a: float = TAU * k / 3.0
		var aside := Vector3(cos(a), 0, sin(a)) * 0.026
		for turn: int in 2:
			var points: Array[Vector3] = [Vector3(0, 0.03, 0), Vector3(0, 0.03, 0) + aside, Vector3(0, 0.12, 0) + aside * 0.8, Vector3(0, 0.17, 0)]
			if turn == 1:
				points.reverse()
			wood.quad(points[0], points[1], points[2], points[3], Color(0.70, 0.64, 0.52, 0.35))
	return assemble(iron, wood, IRON, 0.5)


## Stock along y (the bow end up), bow across x, string on the +z side... seen from above.
static func crossbow() -> Node3D:
	var iron := MeshSketch.new()
	var wood := MeshSketch.new()
	wood.box(Vector3(0, 0.12, 0), Vector3(0.044, 0.78, 0.055), Color(0.30, 0.16, 0.07, 0.0))
	wood.box(Vector3(0, -0.24, -0.012), Vector3(0.048, 0.10, 0.085), Color(0.30, 0.16, 0.07, 0.0))
	# The long trigger hangs below; the bolt lies on the side of -z.
	iron.stick(Vector3(0, 0.12, 0.028), Vector3(0, -0.12, 0.066), 0.006, 0.006, 5, IRON)
	# Foot stirrup.
	for side: float in [-1.0, 1.0]:
		iron.stick(Vector3(side * 0.020, 0.50, 0), Vector3(side * 0.055, 0.62, 0), 0.006, 0.006, 5, IRON)
	iron.stick(Vector3(-0.055, 0.62, 0), Vector3(0.055, 0.62, 0), 0.006, 0.006, 5, IRON)
	return assemble(iron, wood, IRON, 0.45)


static func cup() -> Node3D:
	var wood := MeshSketch.new()
	wood.stick(Vector3(0, -0.045, 0), Vector3(0, 0.045, 0), 0.030, 0.040, 10, Color(0.40, 0.25, 0.12, 0.0))
	return assemble(null, wood)


static func knife() -> Node3D:
	var steel := MeshSketch.new()
	var wood := MeshSketch.new()
	steel.box(Vector3(0, 0.12, 0), Vector3(0.003, 0.13, 0.020), STEEL)
	wood.stick(Vector3(0, -0.05, 0), Vector3(0, 0.055, 0), 0.011, 0.012, 6, ASH)
	return assemble(steel, wood)
