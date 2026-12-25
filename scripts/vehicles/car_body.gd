class_name CarBody
extends Node3D
## What one sees of the car of about 1970: a small open two-seater of our own
## design. Nose towards -z, soles of the tyres at y = 0. The body stands on
## springs, the wheels on the ground.

const RADIUS: float = 0.30
## Front left, front right, rear left, rear right.
const WHEELS: Array[Vector3] = [Vector3(-0.725, RADIUS, -1.22), Vector3(0.725, RADIUS, -1.22), Vector3(-0.725, RADIUS, 1.16), Vector3(0.725, RADIUS, 1.16)]
## z, half width, bottom, shoulder, middle of the bonnet.
const RIBS: Array[Array] = [
	[-1.98, 0.50, 0.40, 0.58, 0.59], [-1.94, 0.64, 0.33, 0.66, 0.68], [-1.82, 0.72, 0.28, 0.72, 0.75], [-1.55, 0.765, 0.25, 0.765, 0.805], [-1.22, 0.785, 0.24, 0.79, 0.84],
	[-0.85, 0.785, 0.23, 0.80, 0.87], [-0.56, 0.785, 0.23, 0.81, 0.90], [-0.44, 0.785, 0.23, 0.815, 0.905],
	[-0.10, 0.79, 0.23, 0.80, 0.80], [0.30, 0.79, 0.23, 0.795, 0.795], [0.62, 0.79, 0.23, 0.81, 0.81], [0.80, 0.79, 0.24, 0.82, 0.86],
	[1.16, 0.78, 0.25, 0.81, 0.85], [1.55, 0.75, 0.28, 0.775, 0.805], [1.82, 0.70, 0.32, 0.73, 0.75], [1.93, 0.63, 0.36, 0.68, 0.69], [1.96, 0.52, 0.42, 0.61, 0.61]]
## Between these two ribs the car is open.
const OPEN_FROM: int = 7
const OPEN_TO: int = 11
const WHEEL_AT := Vector3(-0.34, 0.905, -0.12)
const WHEEL_TILT: float = -0.42
const RIM: float = 0.185

const PAINT := Color(0.03, 0.36, 0.34)
const LEATHER := Color(0.34, 0.15, 0.07)
const DARK := Color(0.035, 0.036, 0.04)
const CHROME := Color(0.80, 0.81, 0.83)
## So far the body sits lower than drawn.
const LOWER: float = 0.045

## Hubs and size of the wheels, for the car.
var wheels: Array[Vector3] = WHEELS
var wheel_radius: float = RADIUS

var _shell := Node3D.new()
var _wheels: Array[Node3D] = []
var _spins: Array[Node3D] = []
var _steering := Node3D.new()
var _spun: float = 0.0
var _turned: float = 0.0
var _smoke := GPUParticles3D.new()


func _init() -> void:
	add_child(_shell)
	_build()


func _build() -> void:
	_shell.position.y = -LOWER
	var paint := _stuff(PAINT, 0.28, 0.15)
	paint.clearcoat_enabled = true
	paint.clearcoat = 0.7
	paint.clearcoat_roughness = 0.08
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	_add(_shell, _hull(), Vector3.ZERO, paint)
	_inside()
	_trim()
	_glass()
	for i: int in 4:
		_wheel(i)


# --- For the car and its driver ------------------------------------------------------

## springs: nod, heave, lean. drops: height of the ground under each wheel.
func show_state(springs: Vector3, steer: float, speed: float, drops: Array[float], delta: float) -> void:
	_shell.position.y = springs.y - LOWER
	_shell.rotation = Vector3(springs.x, 0, springs.z)
	_spun = wrapf(_spun - speed * delta / wheel_radius, -PI, PI)
	_turned = lerpf(_turned, steer, 1.0 - exp(-16.0 * delta))
	for i: int in 4:
		_wheels[i].position.y = lerpf(_wheels[i].position.y, wheels[i].y + drops[i], 1.0 - exp(-24.0 * delta))
		_wheels[i].rotation.y = -_turned if i < 2 else 0.0
		_spins[i].rotation.x = _spun
	_steering.rotation.z = -_turned * 2.4


## Where driver and passengers sit, in the world.
func seat_space() -> Transform3D:
	return _shell.global_transform.orthonormalized()


## A hand on the steering wheel, in the space of the seats.
func on_wheel(side: float) -> Vector3:
	var turned: float = clampf(-_turned * 2.4, -1.0, 1.0)
	var at := Vector3(side * RIM * 0.95, RIM * 0.25, 0.02).rotated(Vector3.BACK, turned)
	return WHEEL_AT + Basis(Vector3.RIGHT, WHEEL_TILT) * at


func puff(_strength: float) -> void:
	_smoke.restart()


# --- Sheet metal ---------------------------------------------------------------------

## Half a rib from the sill up to the middle.
static func _rib(i: int, side: float) -> PackedVector3Array:
	var r: Array = RIBS[i]
	var z: float = r[0]
	var w: float = r[1]
	var low: float = r[2]
	var high: float = r[3]
	var top: float = r[4]
	var made := PackedVector3Array()
	for p: Vector2 in [Vector2(0.93, low), Vector2(0.985, low + 0.04), Vector2(1.0, lerpf(low, high, 0.42)), Vector2(1.0, lerpf(low, high, 0.70)), Vector2(0.975, high - 0.045), Vector2(0.93, high - 0.010),
			Vector2(0.86, high + 0.004), Vector2(0.55, lerpf(high, top, 0.72) + 0.004), Vector2(0.0, top)]:
		made.append(Vector3(p.x * w * side, p.y, z))
	return made


static func _hull() -> ArrayMesh:
	const EDGE: int = 6
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		tool.set_smooth_group(0)
		for i: int in RIBS.size() - 1:
			var a: PackedVector3Array = _rib(i, side)
			var b: PackedVector3Array = _rib(i + 1, side)
			var last: int = EDGE if i >= OPEN_FROM and i < OPEN_TO else a.size() - 1
			for k: int in last:
				_quad(tool, a[k], a[k + 1], b[k + 1], b[k], side > 0.0)
		# Nose and tail: own planes, or they would shine like the lid above them.
		tool.set_smooth_group(1)
		for end: int in [0, RIBS.size() - 1]:
			var rib: PackedVector3Array = _rib(end, side)
			var middle := Vector3(0, rib[0].y, rib[0].z)
			for k: int in rib.size() - 1:
				_three(tool, middle, rib[k], rib[k + 1], (side > 0.0) == (end == 0))
	tool.index()
	tool.generate_normals()
	return tool.commit()


static func _quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, turned: bool) -> void:
	_three(tool, a, b, c, turned)
	_three(tool, a, c, d, turned)


static func _three(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, turned: bool) -> void:
	for p: Vector3 in [a, c, b] if turned else [a, b, c]:
		tool.add_vertex(p)


func _inside() -> void:
	var leather := _stuff(LEATHER, 0.55, 0.0)
	var dark := _stuff(DARK, 0.8, 0.0)
	# Floor, walls and the board with its dials.
	_box(Vector3(0, 0.27, 0.15), Vector3(1.40, 0.04, 1.30), dark)
	for side: float in [-1.0, 1.0]:
		_box(Vector3(side * 0.715, 0.51, 0.17), Vector3(0.03, 0.46, 1.22), leather)
	_box(Vector3(0, 0.55, 0.80), Vector3(1.46, 0.56, 0.04), dark)
	_box(Vector3(0, 0.55, -0.52), Vector3(1.44, 0.60, 0.04), dark)
	_box(Vector3(0, 0.80, -0.40), Vector3(1.44, 0.15, 0.14), leather, 0.05)
	_box(Vector3(0, 0.36, 0.10), Vector3(0.16, 0.16, 0.90), dark, 0.03)
	var chrome := _stuff(CHROME, 0.15, 0.35)
	for x: float in [-0.42, -0.27]:
		_disc(_shell, Vector3(x, 0.81, -0.325), 0.055, 0.02, chrome, Vector3(PI * 0.5, 0, 0))
		_disc(_shell, Vector3(x, 0.81, -0.318), 0.046, 0.02, dark, Vector3(PI * 0.5, 0, 0))
	# The gear stick.
	_disc(_shell, Vector3(0, 0.52, -0.02), 0.010, 0.20, chrome, Vector3(0.2, 0, 0))
	_ball(Vector3(0, 0.63, 0.0), 0.030, dark)
	for side: float in [-1.0, 1.0]:
		var x: float = side * 0.34
		_box(Vector3(x, 0.40, 0.30), Vector3(0.50, 0.16, 0.52), leather, 0.06)
		_box(Vector3(x, 0.66, 0.63), Vector3(0.50, 0.58, 0.13), leather, 0.06, Vector3(0.20, 0, 0))
	# Steering wheel.
	_steering.position = Vector3.ZERO
	var tilted := Node3D.new()
	tilted.position = WHEEL_AT
	tilted.rotation.x = WHEEL_TILT
	_shell.add_child(tilted)
	tilted.add_child(_steering)
	var ring := TorusMesh.new()
	ring.inner_radius = RIM - 0.013
	ring.outer_radius = RIM + 0.013
	var rim: MeshInstance3D = _add(_steering, ring, Vector3.ZERO, _stuff(Color(0.20, 0.09, 0.04), 0.35, 0.0))
	rim.rotation.x = PI * 0.5
	for i: int in 3:
		var spoke := BoxMesh.new()
		spoke.size = Vector3(0.018, RIM, 0.006)
		var made: MeshInstance3D = _add(_steering, spoke, Vector3.ZERO, chrome)
		made.rotation.z = PI + TAU * i / 3.0
		made.position = made.basis.y * RIM * 0.5
	_disc(_steering, Vector3.ZERO, 0.035, 0.02, chrome, Vector3(PI * 0.5, 0, 0))
	_disc(tilted, Vector3(0, 0, -0.17), 0.016, 0.34, dark, Vector3(PI * 0.5, 0, 0))


func _trim() -> void:
	var chrome := _stuff(CHROME, 0.13, 0.35)
	var dark := _stuff(DARK, 0.7, 0.0)
	var warm := _stuff(Color(1.0, 0.93, 0.76), 0.1, 0.0, 0.9)
	var red := _stuff(Color(0.75, 0.03, 0.02), 0.2, 0.0, 0.5)
	var amber := _stuff(Color(0.95, 0.45, 0.05), 0.2, 0.0, 0.3)
	# Bumpers: thin, with rounded ends.
	for end: float in [-1.0, 1.0]:
		var z: float = -2.03 if end < 0.0 else 2.01
		_rod(Vector3(-0.60, 0.43, z), Vector3(0.60, 0.43, z), 0.034, chrome)
		for side: float in [-1.0, 1.0]:
			_rod(Vector3(side * 0.60, 0.43, z), Vector3(side * 0.755, 0.43, z - end * 0.24), 0.034, chrome)
	# The mouth between two round lamps.
	_box(Vector3(0, 0.565, -1.972), Vector3(0.62, 0.13, 0.05), dark, 0.03)
	for i: int in 3:
		_box(Vector3(0, 0.530 + i * 0.035, -1.995), Vector3(0.58, 0.007, 0.02), chrome)
	for side: float in [-1.0, 1.0]:
		var lamp := Vector3(side * 0.50, 0.625, -1.90)
		_disc(_shell, lamp, 0.125, 0.16, chrome, Vector3(PI * 0.5, 0, 0))
		_ball(lamp + Vector3(0, 0, -0.045), 0.112, warm, 0.55)
		_box(Vector3(side * 0.66, 0.50, -1.90), Vector3(0.10, 0.05, 0.05), amber, 0.02)
		_disc(_shell, Vector3(side * 0.53, 0.60, 1.925), 0.066, 0.08, chrome, Vector3(PI * 0.5, 0, 0))
		_ball(Vector3(side * 0.53, 0.60, 1.955), 0.056, red, 0.5)
		# Line along the flank, joints of the door, its handle, a mirror.
		_rod(Vector3(side * 0.788, 0.555, -1.35), Vector3(side * 0.788, 0.555, 1.30), 0.011, chrome)
		for z: float in [-0.42, 0.62]:
			_box(Vector3(side * 0.7885, 0.555, z), Vector3(0.006, 0.44, 0.010), dark)
		_rod(Vector3(side * 0.80, 0.70, 0.42), Vector3(side * 0.80, 0.70, 0.55), 0.011, chrome)
		_rod(Vector3(side * 0.74, 0.80, -0.36), Vector3(side * 0.84, 0.90, -0.38), 0.008, chrome)
		_ball(Vector3(side * 0.85, 0.92, -0.38), 0.058, chrome, 0.35)
		# Dark houses for the wheels.
		for z: float in [WHEELS[0].z, WHEELS[2].z]:
			_arch(side, z, dark)
	_box(Vector3(0, 0.44, 1.975), Vector3(0.40, 0.11, 0.015), _stuff(Color(0.90, 0.90, 0.87), 0.5, 0.0), 0.0)
	_rod(Vector3(0.42, 0.33, 1.60), Vector3(0.42, 0.33, 1.99), 0.026, chrome)
	_set_up_smoke(Vector3(0.42, 0.33, 2.04))


## Upper part of a dark round plate just outside the sheet metal.
func _arch(side: float, z: float, stuff: StandardMaterial3D) -> void:
	const BIG: float = 0.375
	const STEPS: int = 20
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var low: float = asin((0.275 - RADIUS) / BIG)
	var x: float = side * 0.7895
	for i: int in STEPS:
		var a: float = lerpf(low, PI - low, float(i) / STEPS)
		var b: float = lerpf(low, PI - low, float(i + 1) / STEPS)
		tool.set_normal(Vector3(side, 0, 0))
		_three(tool, Vector3(x, RADIUS - 0.025, z), Vector3(x, RADIUS + sin(a) * BIG, z + cos(a) * BIG), Vector3(x, RADIUS + sin(b) * BIG, z + cos(b) * BIG), side < 0.0)
	_add(_shell, tool.commit(), Vector3.ZERO, stuff)


func _glass() -> void:
	var chrome := _stuff(CHROME, 0.13, 0.35)
	var foot := Vector3(0.68, 0.86, -0.50)
	var head := Vector3(0.58, 1.27, -0.27)
	_rod(foot, head, 0.014, chrome)
	_rod(foot * Vector3(-1, 1, 1), head * Vector3(-1, 1, 1), 0.014, chrome)
	_rod(head, head * Vector3(-1, 1, 1), 0.016, chrome)
	_rod(foot, foot * Vector3(-1, 1, 1), 0.012, chrome)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3(0, 0.5, -0.86))
	_quad(tool, foot * Vector3(-1, 1, 1), head * Vector3(-1, 1, 1), head, foot, false)
	var pane := _stuff(Color(0.75, 0.90, 0.93, 0.13), 0.04, 0.0)
	pane.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pane.cull_mode = BaseMaterial3D.CULL_DISABLED
	pane.metallic_specular = 0.8
	var made: MeshInstance3D = _add(_shell, tool.commit(), Vector3.ZERO, pane)
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_box(Vector3(0, 1.20, -0.27), Vector3(0.17, 0.055, 0.02), _stuff(DARK, 0.4, 0.0), 0.01)


func _wheel(i: int) -> void:
	var side: float = signf(WHEELS[i].x)
	var hub := Node3D.new()
	hub.position = WHEELS[i]
	add_child(hub)
	_wheels.append(hub)
	var spin := Node3D.new()
	hub.add_child(spin)
	_spins.append(spin)
	var tyre := TorusMesh.new()
	tyre.inner_radius = RADIUS - 0.115
	tyre.outer_radius = RADIUS
	var made: MeshInstance3D = _add(spin, tyre, Vector3.ZERO, _stuff(DARK, 0.9, 0.0))
	made.rotation.z = PI * 0.5
	made.scale = Vector3(1, 1.55, 1)
	var chrome := _stuff(CHROME, 0.18, 0.35)
	var steel := _stuff(Color(0.90, 0.88, 0.82), 0.35, 0.2)
	var flat := Vector3(0, 0, PI * 0.5)
	_disc(spin, Vector3.ZERO, RADIUS - 0.075, 0.13, _stuff(DARK, 0.8, 0.0), flat)
	_disc(spin, Vector3(side * 0.02, 0, 0), RADIUS - 0.095, 0.11, steel, flat)
	_disc(spin, Vector3(side * 0.04, 0, 0), 0.085, 0.11, chrome, flat)
	for k: int in 8:
		var a: float = TAU * k / 8.0
		_disc(spin, Vector3(side * 0.024, sin(a) * 0.142, cos(a) * 0.142), 0.024, 0.108, _stuff(DARK, 0.8, 0.0), flat)


# --- Small helpers -------------------------------------------------------------------

static func _stuff(tone: Color, rough: float, metal: float, glow: float = 0.0) -> StandardMaterial3D:
	var made := StandardMaterial3D.new()
	made.albedo_color = tone
	made.roughness = rough
	made.metallic = metal
	if glow > 0.0:
		made.emission_enabled = true
		made.emission = tone
		made.emission_energy_multiplier = glow
	return made


static func _add(to: Node3D, mesh: Mesh, at: Vector3, stuff: Material) -> MeshInstance3D:
	var made := MeshInstance3D.new()
	made.mesh = mesh
	made.material_override = stuff
	made.position = at
	to.add_child(made)
	return made


## Box with edges rounded by so much.
func _box(at: Vector3, size: Vector3, stuff: Material, edge: float = 0.0, turn := Vector3.ZERO) -> void:
	var mesh: Mesh
	if edge <= 0.0:
		mesh = BoxMesh.new()
		(mesh as BoxMesh).size = size
	else:
		mesh = _soft_box(size, edge)
	_add(_shell, mesh, at, stuff).rotation = turn


## Measured once, not anew on every core that builds a vehicle.
static var _round: Array = _new_ball()


static func _new_ball() -> Array:
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 24
	ball.rings = 11
	return ball.get_mesh_arrays()


## A ball pulled apart to a box.
static func _soft_box(size: Vector3, edge: float) -> ArrayMesh:
	var parts: Array = _round.duplicate(true)
	var points: PackedVector3Array = parts[Mesh.ARRAY_VERTEX]
	var inner: Vector3 = (size * 0.5 - Vector3.ONE * edge).max(Vector3.ZERO)
	for i: int in points.size():
		var p: Vector3 = points[i]
		points[i] = p * edge + Vector3(signf(p.x) if absf(p.x) > 0.001 else 1.0, signf(p.y) if absf(p.y) > 0.001 else 1.0, signf(p.z) if absf(p.z) > 0.001 else 1.0) * inner
	parts[Mesh.ARRAY_VERTEX] = points
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts)
	return made


static func _disc(to: Node3D, at: Vector3, radius: float, thick: float, stuff: Material, turn: Vector3) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = thick
	mesh.radial_segments = 24
	mesh.rings = 1
	_add(to, mesh, at, stuff).rotation = turn


func _ball(at: Vector3, radius: float, stuff: Material, flat: float = 1.0) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 20
	mesh.rings = 10
	_add(_shell, mesh, at, stuff).scale = Vector3(1, 1, flat)


func _rod(from: Vector3, to: Vector3, radius: float, stuff: Material) -> void:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = from.distance_to(to) + radius * 2.0
	mesh.radial_segments = 12
	mesh.rings = 4
	var made: MeshInstance3D = _add(_shell, mesh, (from + to) * 0.5, stuff)
	made.quaternion = Quaternion(Vector3.UP, (to - from).normalized())


func _set_up_smoke(at: Vector3) -> void:
	var sheet := QuadMesh.new()
	sheet.size = Vector2(0.35, 0.35)
	var paint := StandardMaterial3D.new()
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.albedo_texture = SkiEffects._round()
	paint.albedo_color = Color(0.30, 0.31, 0.34, 0.45)
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sheet.material = paint
	_smoke.draw_pass_1 = sheet
	_smoke.amount = 14
	_smoke.lifetime = 0.7
	_smoke.one_shot = true
	_smoke.explosiveness = 0.85
	_smoke.emitting = false
	_smoke.local_coords = false
	_smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var way := ParticleProcessMaterial.new()
	way.direction = Vector3(0, 0.15, 1)
	way.spread = 14.0
	way.initial_velocity_min = 1.5
	way.initial_velocity_max = 5.0
	way.gravity = Vector3(0, 0.8, 0)
	way.scale_min = 0.5
	way.scale_max = 1.6
	_smoke.process_material = way
	_smoke.position = at
	_shell.add_child(_smoke)
