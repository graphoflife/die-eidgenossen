class_name HelicopterBody
extends Node3D
## The look of the "Bergdohle": a glass bubble, a cabin, a covered tail rotor and
## skids. Own design, no real type and no mark of any service. Nose towards -z,
## the skids stand at y = 0.

const BLUE := Color(0.09, 0.17, 0.33)
const BEAK := Color(0.98, 0.74, 0.12)
const CORAL := Color(0.90, 0.30, 0.16)
const LIGHT := Color(0.93, 0.92, 0.88)
const DARK := Color(0.05, 0.052, 0.058)
## See Hull.
const RIBS: Array[Array] = [
	[-2.72, 1.02, 0.16, 0.14, 2.0], [-2.62, 1.03, 0.38, 0.32, 2.1], [-2.25, 1.12, 0.64, 0.54, 2.3], [-1.65, 1.30, 0.80, 0.78, 2.6], [-0.90, 1.44, 0.87, 0.94, 3.0],
	[0.0, 1.49, 0.88, 0.98, 3.2], [0.85, 1.50, 0.82, 0.94, 3.0], [1.45, 1.60, 0.60, 0.72, 2.6], [2.05, 1.74, 0.35, 0.44, 2.3], [3.0, 1.84, 0.23, 0.28, 2.1], [4.4, 1.94, 0.16, 0.20, 2.0], [5.3, 2.00, 0.09, 0.14, 2.0]]
const HUB := Vector3(0, 3.02, 0.05)
const BLADES: int = 5
const REACH: float = 4.7
const FAN := Vector3(0, 2.12, 5.05)
const FAN_RADIUS: float = 0.62
## Where the rope leaves the arm, on the right side over the door.
const ARM := Vector3(1.42, 2.30, 0.45)
## Radians per second at full speed; slower than in truth, one should see it turn.
const SPINS: float = 34.0

var _shell := Node3D.new()
var _rotor := Node3D.new()
var _fan := Node3D.new()
var _stick := Node3D.new()
var _blades: Array[MeshInstance3D] = []
var _blur: MeshInstance3D
var _orders := Vector3.ZERO
var _light: OmniLight3D
var _clock: float = 0.0


func _init() -> void:
	add_child(_shell)
	var mesh: ArrayMesh = Hull.skin(RIBS)
	var skin := ShaderMaterial.new()
	skin.shader = preload("res://shaders/heli_skin.gdshader")
	CarBody._add(_shell, mesh, Vector3.ZERO, skin)
	var pane := ShaderMaterial.new()
	pane.shader = preload("res://shaders/heli_glass.gdshader")
	CarBody._add(_shell, mesh, Vector3.ZERO, pane).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_engine()
	_main_rotor()
	_tail()
	_skids()
	_cabin()
	_winch_arm()


# --- For the helicopter and its driver ---------------------------------------------------

## orders: steer, nose, up; turning: 0-1.
func show_state(lies: Transform3D, orders: Vector3, turning: float, delta: float) -> void:
	_clock += delta
	_shell.transform = lies
	_orders = _orders.lerp(orders, 1.0 - exp(-9.0 * delta))
	_stick.rotation = Vector3(-_orders.y * 0.22, 0, -_orders.x * 0.22)
	# The disc leans before the hull does.
	_rotor.rotation = Vector3(-_orders.y * 0.07, _rotor.rotation.y, -_orders.x * 0.05)
	_rotor.rotate_object_local(Vector3.UP, SPINS * turning * turning * delta)
	_fan.rotate_object_local(Vector3.RIGHT, 47.0 * turning * delta)
	# Standing, the blades hang; turning, they carry.
	for blade: MeshInstance3D in _blades:
		blade.rotation.z = lerpf(-0.045, 0.05 + 0.03 * _orders.z, turning)
		blade.transparency = 0.55 * smoothstep(0.5, 1.0, turning)
	_blur.transparency = 1.0 - 0.16 * smoothstep(0.4, 1.0, turning)
	_light.light_energy = 1.6 if turning > 0.2 and fmod(_clock, 1.1) < 0.09 else 0.0


func seat_space() -> Transform3D:
	return _shell.global_transform.orthonormalized()


## Right hand on the stick, left hand on the lever beside the seat.
func on_wheel(side: float) -> Vector3:
	return _stick.transform * Vector3(0, 0.40, 0) if side > 0.0 else Vector3(0.10, 1.08 + 0.05 * _orders.z, -0.92)


## The end of the arm, in the world.
func arm() -> Vector3:
	return _shell.global_transform * ARM


## Whoever was fetched sits behind the crew. In the beat of the screen, too.
func bench() -> Transform3D:
	return Smooth.seen(_shell).orthonormalized() * Transform3D(Basis.IDENTITY, Vector3(0.36, 0.0, 0.62))


# --- Parts -------------------------------------------------------------------------------

func _engine() -> void:
	var blue: StandardMaterial3D = _paint(BLUE)
	var dark: StandardMaterial3D = CarBody._stuff(DARK, 0.7, 0.0)
	var cowl: Array[Array] = [[-0.95, 2.36, 0.10, 0.06, 2.2], [-0.75, 2.42, 0.34, 0.20, 2.4], [-0.1, 2.48, 0.46, 0.33, 2.8], [0.7, 2.44, 0.46, 0.34, 2.8], [1.5, 2.28, 0.34, 0.28, 2.4], [2.1, 2.10, 0.12, 0.12, 2.0]]
	CarBody._add(_shell, Hull.skin(cowl), Vector3.ZERO, blue)
	for side: float in [-1.0, 1.0]:
		CarBody._add(_shell, CarBody._soft_box(Vector3(0.10, 0.22, 0.46), 0.045), Vector3(side * 0.44, 2.52, -0.15), dark)
		Hull.rod(_shell, Vector3(side * 0.22, 2.46, 1.35), Vector3(side * 0.40, 2.62, 1.86), 0.115, CarBody._stuff(Color(0.35, 0.33, 0.31), 0.45, 0.8))
		Hull.rod(_shell, Vector3(side * 0.38, 2.60, 1.80), Vector3(side * 0.405, 2.622, 1.865), 0.095, dark)
	Hull.rod(_shell, Vector3(0, 2.7, 0.05), HUB, 0.075, CarBody._stuff(Color(0.45, 0.46, 0.48), 0.4, 0.7))


func _main_rotor() -> void:
	var dark: StandardMaterial3D = CarBody._stuff(DARK, 0.6, 0.0)
	_rotor.position = HUB
	_shell.add_child(_rotor)
	var cap := SphereMesh.new()
	cap.radius = 0.20
	cap.height = 0.22
	CarBody._add(_rotor, cap, Vector3(0, 0.05, 0), _paint(BEAK))
	for i: int in BLADES:
		var arm_ := Node3D.new()
		arm_.rotation.y = TAU * i / BLADES
		_rotor.add_child(arm_)
		var blade := CarBody._soft_box(Vector3(REACH - 0.3, 0.035, 0.26), 0.016)
		var made: MeshInstance3D = CarBody._add(arm_, blade, Vector3(0.3 + (REACH - 0.3) * 0.5, 0, 0), dark)
		_blades.append(made)
		CarBody._add(made, CarBody._soft_box(Vector3(0.34, 0.038, 0.264), 0.017), Vector3((REACH - 0.3) * 0.5 - 0.36, 0, 0), CarBody._stuff(BEAK, 0.5, 0.0))
	var disc := CylinderMesh.new()
	disc.top_radius = REACH
	disc.bottom_radius = REACH
	disc.height = 0.004
	disc.radial_segments = 56
	var blur := StandardMaterial3D.new()
	blur.albedo_color = Color(0.30, 0.31, 0.33)
	blur.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	blur.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	blur.cull_mode = BaseMaterial3D.CULL_DISABLED
	_blur = CarBody._add(_rotor, disc, Vector3(0, 0.03, 0), blur)
	_blur.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_blur.transparency = 1.0


func _tail() -> void:
	var blue: StandardMaterial3D = _paint(BLUE)
	var beak: StandardMaterial3D = _paint(BEAK)
	# A ring around the small rotor: nobody runs into it.
	var ring := TorusMesh.new()
	ring.inner_radius = FAN_RADIUS
	ring.outer_radius = FAN_RADIUS + 0.17
	ring.rings = 40
	ring.ring_segments = 14
	CarBody._add(_shell, ring, FAN, blue).basis = Basis(Vector3.BACK, PI * 0.5) * Basis.from_scale(Vector3(1, 1.25, 1))
	_fan.position = FAN
	_shell.add_child(_fan)
	var dark: StandardMaterial3D = CarBody._stuff(DARK, 0.6, 0.0)
	for i: int in 8:
		var blade: MeshInstance3D = CarBody._add(_fan, CarBody._soft_box(Vector3(0.03, FAN_RADIUS * 0.92, 0.11), 0.014), Vector3.ZERO, dark)
		blade.basis = Basis(Vector3.RIGHT, TAU * i / 8.0) * Basis(Vector3.UP, 0.5)
		blade.position = blade.basis.y * FAN_RADIUS * 0.5
	CarBody._disc(_fan, Vector3.ZERO, 0.13, 0.16, beak, Vector3(0, 0, PI * 0.5))
	for i: int in 3:
		var way: Vector3 = Basis(Vector3.RIGHT, TAU * i / 3.0 + 0.5) * Vector3.UP
		Hull.rod(_shell, FAN + Vector3(-0.10, 0, 0) + way * 0.1, FAN + Vector3(-0.10, 0, 0) + way * (FAN_RADIUS + 0.05), 0.022, blue)
	# The fin above, leaning back, and the small wings.
	var fin: Array[Array] = [[-0.95, 0.0, 0.05, 0.16, 2.0], [-0.55, 0.0, 0.075, 0.30, 2.2], [0.1, 0.0, 0.07, 0.26, 2.2], [0.75, 0.0, 0.02, 0.16, 2.0]]
	var up: MeshInstance3D = CarBody._add(_shell, Hull.skin(fin), FAN + Vector3(0, 1.10, 0.30), beak)
	up.rotation.x = -1.15
	var wing: MeshInstance3D = CarBody._add(_shell, CarBody._soft_box(Vector3(2.1, 0.06, 0.42), 0.028), Vector3(0, 1.95, 3.85), blue)
	wing.rotation.x = 0.04
	for side: float in [-1.0, 1.0]:
		CarBody._add(_shell, CarBody._soft_box(Vector3(0.05, 0.46, 0.52), 0.024), Vector3(side * 1.05, 2.0, 3.90), beak)
	_light = OmniLight3D.new()
	_light.position = FAN + Vector3(0, 1.75, 0.6)
	_light.light_color = Color(1.0, 0.25, 0.12)
	_light.omni_range = 9.0
	_light.light_energy = 0.0
	_shell.add_child(_light)


func _skids() -> void:
	var coral: StandardMaterial3D = _paint(CORAL)
	for side: float in [-1.0, 1.0]:
		Hull.rod(_shell, Vector3(side * 1.08, 0.06, -1.75), Vector3(side * 1.08, 0.06, 1.15), 0.055, coral)
		Hull.rod(_shell, Vector3(side * 1.08, 0.06, -1.74), Vector3(side * 1.08, 0.20, -2.08), 0.055, coral)
		for z: float in [-1.15, 0.65]:
			Hull.rod(_shell, Vector3(side * 0.40, 0.62, z), Vector3(side * 1.08, 0.08, z), 0.05, coral)
		CarBody._add(_shell, CarBody._soft_box(Vector3(0.20, 0.035, 1.1), 0.016), Vector3(side * 1.02, 0.34, -0.25), CarBody._stuff(DARK, 0.9, 0.0))


func _cabin() -> void:
	var dark: StandardMaterial3D = CarBody._stuff(DARK, 0.75, 0.0)
	var cloth: StandardMaterial3D = CarBody._stuff(CORAL.darkened(0.25), 0.9, 0.0)
	CarBody._add(_shell, CarBody._soft_box(Vector3(1.45, 0.05, 2.9), 0.02), Vector3(0, 0.74, -0.35), dark)
	for spot: Vector3 in [Vector3(0.36, 0, -0.55), Vector3(-0.36, 0, -0.55), Vector3(0.36, 0, 0.62), Vector3(-0.36, 0, 0.62)]:
		CarBody._add(_shell, CarBody._soft_box(Vector3(0.48, 0.14, 0.48), 0.06), spot + Vector3(0, 0.94, 0), cloth)
		CarBody._add(_shell, CarBody._soft_box(Vector3(0.46, 0.68, 0.12), 0.055), spot + Vector3(0, 1.30, 0.28), cloth).rotation.x = 0.14
	CarBody._add(_shell, CarBody._soft_box(Vector3(1.0, 0.26, 0.16), 0.06), Vector3(0, 1.12, -1.86), dark)
	CarBody._add(_shell, CarBody._soft_box(Vector3(0.24, 0.34, 0.8), 0.06), Vector3(0, 0.94, -1.45), dark)
	for i: int in 3:
		CarBody._disc(_shell, Vector3(-0.28 + 0.28 * i, 1.15, -1.775), 0.085, 0.02, CarBody._stuff(Color(0.35, 0.75, 0.85), 0.4, 0.0, 0.6), Vector3(PI * 0.5, 0, 0))
	_stick.position = Vector3(0.36, 0.80, -1.06)
	_shell.add_child(_stick)
	Hull.rod(_stick, Vector3.ZERO, Vector3(0, 0.46, 0), 0.02, dark)
	Hull.rod(_shell, Vector3(0.10, 0.88, -0.55), Vector3(0.10, 1.10, -0.95), 0.02, dark)
	for side: float in [-1.0, 1.0]:
		var words := Label3D.new()
		words.text = "Bergdohle"
		words.font_size = 96
		words.pixel_size = 0.0021
		words.outline_size = 0
		words.modulate = LIGHT
		words.shaded = true
		words.double_sided = false
		words.position = Vector3(side * 0.34, 1.90, 2.35)
		words.rotation.y = side * (PI * 0.5 - 0.14)
		_shell.add_child(words)


func _winch_arm() -> void:
	var beak: StandardMaterial3D = _paint(BEAK)
	Hull.rod(_shell, Vector3(0.55, 2.36, 0.45), ARM + Vector3(0, 0.10, 0), 0.06, beak)
	CarBody._disc(_shell, ARM + Vector3(-0.02, 0.06, 0), 0.13, 0.16, CarBody._stuff(DARK, 0.5, 0.0), Vector3(PI * 0.5, 0, 0))


static func _paint(tone: Color) -> StandardMaterial3D:
	var made: StandardMaterial3D = CarBody._stuff(tone, 0.30, 0.0)
	made.clearcoat_enabled = true
	made.clearcoat = 0.6
	made.clearcoat_roughness = 0.1
	return made
