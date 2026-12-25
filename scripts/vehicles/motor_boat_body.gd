class_name MotorBoatBody
extends Node3D
## What one sees of the motor boat of the sixties: a small open runabout of
## varnished wood, our own design. Bow towards -z, the still water at y = 0.

## z, half width and height of the deck's edge, half width and height of the
## lower edge, keel, middle of the deck.
const RIBS: Array[Array] = [
	[-2.95, 0.03, 0.80, 0.02, 0.64, 0.57, 0.81], [-2.75, 0.27, 0.785, 0.11, 0.38, 0.24, 0.815], [-2.40, 0.54, 0.76, 0.30, 0.17, -0.05, 0.81], [-1.90, 0.76, 0.725, 0.52, 0.05, -0.21, 0.795],
	[-1.20, 0.91, 0.685, 0.73, -0.03, -0.29, 0.765], [-0.50, 0.96, 0.655, 0.83, -0.06, -0.31, 0.725], [0.30, 0.96, 0.625, 0.86, -0.07, -0.31, 0.685], [1.10, 0.93, 0.605, 0.85, -0.07, -0.30, 0.66],
	[1.90, 0.87, 0.585, 0.80, -0.07, -0.28, 0.635], [2.60, 0.78, 0.565, 0.71, -0.06, -0.25, 0.605]]
const FINER: int = 4
## The deck is open from here to here, except along the edge.
const OPEN := Vector2(-0.62, 1.10)
const EDGE_SHARE: float = 0.84
const FLOOR: float = 0.07
const WHEEL_AT := Vector3(-0.38, 0.775, 0.10)
const WHEEL_TILT: float = -0.50
const RIM: float = 0.185

const LEATHER := Color(0.80, 0.70, 0.52)
const PIPING := Color(0.45, 0.07, 0.05)
const DARK := Color(0.035, 0.036, 0.04)
const CHROME := Color(0.80, 0.81, 0.83)

var _shell := Node3D.new()
var _steering := Node3D.new()
var _turned: float = 0.0


func _init() -> void:
	add_child(_shell)
	var hull := ShaderMaterial.new()
	hull.shader = preload("res://shaders/varnish.gdshader")
	hull.set_shader_parameter(&"plank", 0.15)
	var deck := ShaderMaterial.new()
	deck.shader = hull.shader
	deck.set_shader_parameter(&"deck", true)
	CarBody._add(_shell, _hull(), Vector3.ZERO, hull)
	CarBody._add(_shell, _deck(), Vector3.ZERO, deck)
	_inside(deck)
	_trim()
	_glass()


# --- For the boat and its driver -----------------------------------------------------

## springs: nod, heave, lean.
func show_state(springs: Vector3, steer: float, delta: float) -> void:
	# On its edge it rides higher, or the water would stand in the seats.
	_shell.position.y = springs.y + absf(sin(springs.z)) * 0.34
	_shell.rotation = Vector3(springs.x, 0, springs.z)
	_turned = lerpf(_turned, steer, 1.0 - exp(-14.0 * delta))
	_steering.rotation.z = -_turned * 2.2


func seat_space() -> Transform3D:
	return _shell.global_transform.orthonormalized()


func on_wheel(side: float) -> Vector3:
	var at := Vector3(side * RIM * 0.95, RIM * 0.25, 0.02).rotated(Vector3.BACK, clampf(-_turned * 2.2, -1.0, 1.0))
	return WHEEL_AT + Basis(Vector3.RIGHT, WHEEL_TILT) * at


# --- Wood ----------------------------------------------------------------------------

## The ribs with soft ones between them.
static func _ribs() -> Array[PackedFloat32Array]:
	var made: Array[PackedFloat32Array] = []
	for i: int in RIBS.size() - 1:
		for k: int in FINER:
			var t: float = float(k) / FINER
			var rib := PackedFloat32Array()
			for n: int in 7:
				var a: float = RIBS[i][n]
				var b: float = RIBS[i + 1][n]
				var step: float = RIBS[i + 1][0] - RIBS[i][0]
				var before: float = a - (a - float(RIBS[i - 1][n])) / (RIBS[i][0] - RIBS[i - 1][0]) * step if i > 0 else a * 2.0 - b
				var after: float = b + (float(RIBS[i + 2][n]) - b) / (RIBS[i + 2][0] - RIBS[i + 1][0]) * step if i + 2 < RIBS.size() else b * 2.0 - a
				rib.append(cubic_interpolate(a, b, before, after, t) if n > 0 else lerpf(a, b, t))
			made.append(rib)
	made.append(PackedFloat32Array(RIBS[-1]))
	return made


static func _hull() -> ArrayMesh:
	var ribs: Array[PackedFloat32Array] = _ribs()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		for i: int in ribs.size() - 1:
			var a: PackedFloat32Array = ribs[i]
			var b: PackedFloat32Array = ribs[i + 1]
			tool.set_smooth_group(0)
			CarBody._quad(tool, Vector3(0, a[5], a[0]), Vector3(a[3] * side, a[4], a[0]), Vector3(b[3] * side, b[4], b[0]), Vector3(0, b[5], b[0]), side > 0.0)
			tool.set_smooth_group(1)
			# The side bulges a little.
			var mid_a := Vector3((a[3] * 0.45 + a[1] * 0.55 + 0.035 * smoothstep(-2.9, -1.0, a[0])) * side, lerpf(a[4], a[2], 0.5), a[0])
			var mid_b := Vector3((b[3] * 0.45 + b[1] * 0.55 + 0.035 * smoothstep(-2.9, -1.0, b[0])) * side, lerpf(b[4], b[2], 0.5), b[0])
			CarBody._quad(tool, Vector3(a[3] * side, a[4], a[0]), mid_a, mid_b, Vector3(b[3] * side, b[4], b[0]), side > 0.0)
			CarBody._quad(tool, mid_a, Vector3(a[1] * side, a[2], a[0]), Vector3(b[1] * side, b[2], b[0]), mid_b, side > 0.0)
		# The stern.
		tool.set_smooth_group(2)
		var r: PackedFloat32Array = ribs[-1]
		var low := Vector3(0, r[5], r[0])
		CarBody._quad(tool, low, Vector3(r[3] * side, r[4], r[0]), Vector3(r[1] * side, r[2], r[0]), Vector3(0, r[6], r[0]), side < 0.0)
	tool.index()
	tool.generate_normals()
	return tool.commit()


static func _deck() -> ArrayMesh:
	var ribs: Array[PackedFloat32Array] = _ribs()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(0)
	for side: float in [-1.0, 1.0]:
		for i: int in ribs.size() - 1:
			var a: PackedFloat32Array = ribs[i]
			var b: PackedFloat32Array = ribs[i + 1]
			var middle: float = (a[0] + b[0]) * 0.5
			var shares: Array = [1.0, EDGE_SHARE] if middle > OPEN.x and middle < OPEN.y else [1.0, EDGE_SHARE, 0.45, 0.0]
			for k: int in shares.size() - 1:
				CarBody._quad(tool, _on_deck(a, shares[k], side), _on_deck(a, shares[k + 1], side), _on_deck(b, shares[k + 1], side), _on_deck(b, shares[k], side), side > 0.0)
	tool.index()
	tool.generate_normals()
	return tool.commit()


static func _on_deck(rib: PackedFloat32Array, share: float, side: float) -> Vector3:
	return Vector3(rib[1] * share * side, lerpf(rib[6], rib[2], share * share) + 0.002, rib[0])


# --- Inside and metal ----------------------------------------------------------------

func _inside(wood: Material) -> void:
	var leather := CarBody._stuff(LEATHER, 0.55, 0.0)
	var red := CarBody._stuff(PIPING, 0.5, 0.0)
	var dark := CarBody._stuff(DARK, 0.8, 0.0)
	var long: float = OPEN.y - OPEN.x
	var middle: float = (OPEN.x + OPEN.y) * 0.5
	_box(Vector3(0, FLOOR - 0.02, middle), Vector3(1.60, 0.04, long + 0.1), wood)
	for side: float in [-1.0, 1.0]:
		_box(Vector3(side * 0.785, 0.34, middle), Vector3(0.03, 0.56, long), leather)
	_box(Vector3(0, 0.36, OPEN.y + 0.01), Vector3(1.55, 0.58, 0.04), leather)
	# The board with its dials.
	_box(Vector3(0, 0.40, OPEN.x), Vector3(1.55, 0.62, 0.04), dark)
	_box(Vector3(0, 0.655, OPEN.x + 0.06), Vector3(1.56, 0.13, 0.10), wood)
	var chrome := CarBody._stuff(CHROME, 0.15, 0.35)
	for x: float in [-0.52, -0.38, -0.24]:
		_disc(Vector3(x, 0.655, OPEN.x + 0.112), 0.050, 0.02, chrome, Vector3(PI * 0.5, 0, 0))
		_disc(Vector3(x, 0.655, OPEN.x + 0.119), 0.042, 0.02, dark, Vector3(PI * 0.5, 0, 0))
	# One broad bench with piping.
	_box(Vector3(0, 0.24, 0.62), Vector3(1.46, 0.30, 0.54), leather, 0.06)
	_box(Vector3(0, 0.52, 0.93), Vector3(1.46, 0.44, 0.13), leather, 0.06, Vector3(0.18, 0, 0))
	for x: float in [-0.70, 0.0, 0.70]:
		_box(Vector3(x, 0.396, 0.62), Vector3(0.012, 0.012, 0.50), red)
	_box(Vector3(0, 0.735, 0.968), Vector3(1.40, 0.016, 0.016), red)
	var tilted := Node3D.new()
	tilted.position = WHEEL_AT
	tilted.rotation.x = WHEEL_TILT
	_shell.add_child(tilted)
	tilted.add_child(_steering)
	var ring := TorusMesh.new()
	ring.inner_radius = RIM - 0.012
	ring.outer_radius = RIM + 0.012
	CarBody._add(_steering, ring, Vector3.ZERO, CarBody._stuff(Color(0.90, 0.86, 0.75), 0.3, 0.0)).rotation.x = PI * 0.5
	for i: int in 3:
		var spoke := BoxMesh.new()
		spoke.size = Vector3(0.020, RIM, 0.006)
		var made: MeshInstance3D = CarBody._add(_steering, spoke, Vector3.ZERO, chrome)
		made.rotation.z = PI + TAU * i / 3.0
		made.position = made.basis.y * RIM * 0.5
	var column := CylinderMesh.new()
	column.top_radius = 0.018
	column.bottom_radius = 0.018
	column.height = 0.62
	var shaft: MeshInstance3D = CarBody._add(tilted, column, Vector3(0, 0, -0.31), dark)
	shaft.rotation.x = PI * 0.5


func _trim() -> void:
	var chrome := CarBody._stuff(CHROME, 0.13, 0.35)
	var ribs: Array[PackedFloat32Array] = _ribs()
	for side: float in [-1.0, 1.0]:
		# A rail of metal along the edge.
		for i: int in ribs.size() - 1:
			_rod(Vector3(ribs[i][1] * side * 1.006, ribs[i][2] - 0.02, ribs[i][0]), Vector3(ribs[i + 1][1] * side * 1.006, ribs[i + 1][2] - 0.02, ribs[i + 1][0]), 0.011, chrome)
		for z: float in [-1.75, 2.25]:
			_rod(Vector3(side * 0.55, 0.80 if z < 0.0 else 0.65, z - 0.08), Vector3(side * 0.55, 0.80 if z < 0.0 else 0.65, z + 0.08), 0.014, chrome)
	# Cutwater, bow light, lid over the engine, pipes at the stern.
	_rod(Vector3(0, 0.80, -2.97), Vector3(0, 0.24, -2.77), 0.016, chrome)
	_box(Vector3(0, 0.845, -2.45), Vector3(0.06, 0.05, 0.16), chrome, 0.024)
	for side: float in [-1.0, 1.0]:
		_rod(Vector3(side * 0.42, 0.668, 1.32), Vector3(side * 0.40, 0.640, 2.30), 0.007, chrome)
		_disc(Vector3(side * 0.36, 0.10, 2.62), 0.045, 0.10, chrome, Vector3(PI * 0.5, 0, 0))
	_rod(Vector3(-0.42, 0.668, 1.32), Vector3(0.42, 0.668, 1.32), 0.007, chrome)
	_rod(Vector3(-0.40, 0.640, 2.30), Vector3(0.40, 0.640, 2.30), 0.007, chrome)
	for i: int in 5:
		_box(Vector3(0, 0.662 - i * 0.002, 1.44 + i * 0.05), Vector3(0.44, 0.012, 0.016), chrome)


## A low screen in one bend.
func _glass() -> void:
	var chrome := CarBody._stuff(CHROME, 0.13, 0.35)
	var pane := CarBody._stuff(Color(0.75, 0.90, 0.93, 0.15), 0.04, 0.0)
	pane.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pane.cull_mode = BaseMaterial3D.CULL_DISABLED
	pane.metallic_specular = 0.8
	const PIECES: int = 10
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var feet := PackedVector3Array()
	var heads := PackedVector3Array()
	for i: int in PIECES + 1:
		var a: float = lerpf(-1.0, 1.0, float(i) / PIECES)
		var foot := Vector3(a * 0.80, 0.735 - 0.055 * a * a, -0.92 + 0.34 * a * a)
		feet.append(foot)
		heads.append(foot + Vector3(-a * 0.05, 0.27 - 0.07 * a * a, 0.17))
	tool.set_smooth_group(0)
	for i: int in PIECES:
		CarBody._quad(tool, feet[i], heads[i], heads[i + 1], feet[i + 1], false)
		_rod(feet[i], feet[i + 1], 0.010, chrome)
		_rod(heads[i], heads[i + 1], 0.009, chrome)
	tool.generate_normals()
	for i: int in [0, PIECES >> 1, PIECES]:
		_rod(feet[i], heads[i], 0.010, chrome)
	CarBody._add(_shell, tool.commit(), Vector3.ZERO, pane).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# --- Small helpers -------------------------------------------------------------------

func _box(at: Vector3, size: Vector3, stuff: Material, edge: float = 0.0, turn := Vector3.ZERO) -> void:
	var mesh: Mesh
	if edge > 0.0:
		mesh = CarBody._soft_box(size, edge)
	else:
		mesh = BoxMesh.new()
		(mesh as BoxMesh).size = size
	CarBody._add(_shell, mesh, at, stuff).rotation = turn


func _disc(at: Vector3, wide: float, thick: float, stuff: Material, turn: Vector3) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = wide
	mesh.bottom_radius = wide
	mesh.height = thick
	CarBody._add(_shell, mesh, at, stuff).rotation = turn


func _rod(from: Vector3, to: Vector3, thick: float, stuff: Material) -> void:
	var mesh := CapsuleMesh.new()
	mesh.radius = thick
	mesh.height = from.distance_to(to) + thick * 2.0
	mesh.radial_segments = 10
	mesh.rings = 3
	var made: MeshInstance3D = CarBody._add(_shell, mesh, (from + to) * 0.5, stuff)
	made.basis = Basis(Quaternion(Vector3.UP, (to - from).normalized()))
