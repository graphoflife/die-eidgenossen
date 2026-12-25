class_name MurmeliBody
extends CarBody
## What one sees of the "Murmeli" (marmot), a small electric car of about 2020:
## round and friendly, short bonnet, wheels far out in the corners. Own design,
## no real type and no mark. Nose towards -z, soles of the tyres at y = 0.

const SIZE: float = 0.33
const HUBS: Array[Vector3] = [Vector3(-0.745, SIZE, -1.24), Vector3(0.745, SIZE, -1.24), Vector3(-0.745, SIZE, 1.22), Vector3(0.745, SIZE, 1.22)]
## See Hull.
const SHAPE: Array[Array] = [
	[-1.92, 0.58, 0.56, 0.24, 3.0], [-1.86, 0.59, 0.70, 0.32, 3.4], [-1.68, 0.60, 0.80, 0.375, 3.8], [-1.30, 0.625, 0.855, 0.415, 4.0], [-0.98, 0.65, 0.87, 0.445, 4.0],
	[-0.60, 0.785, 0.875, 0.585, 3.7], [-0.20, 0.895, 0.88, 0.695, 3.4], [0.20, 0.92, 0.88, 0.72, 3.3], [0.70, 0.915, 0.875, 0.715, 3.3], [1.15, 0.885, 0.865, 0.675, 3.4],
	[1.48, 0.815, 0.835, 0.585, 3.6], [1.72, 0.725, 0.77, 0.455, 3.6], [1.84, 0.68, 0.66, 0.36, 3.2]]
const STEERING_AT := Vector3(-0.36, 0.955, -0.36)
const STEERING_TILT: float = -0.36
const WHEEL_RIM: float = 0.175
const CLOTH := Color(0.80, 0.77, 0.70)

var _skin := ShaderMaterial.new()
var _awake: float = 0.0
var _brakes: float = 0.0


func _build() -> void:
	wheels = HUBS
	wheel_radius = SIZE
	_shell.position.y = 0.0
	var mesh: ArrayMesh = Hull.skin(SHAPE)
	_skin.shader = preload("res://shaders/murmeli_skin.gdshader")
	_add(_shell, mesh, Vector3.ZERO, _skin)
	var pane := ShaderMaterial.new()
	pane.shader = preload("res://shaders/murmeli_glass.gdshader")
	_add(_shell, mesh, Vector3.ZERO, pane).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_seats()
	_details()
	_wheel_houses()
	for i: int in 4:
		_new_wheel(i)


## The body has no share that sits lower than drawn.
func show_state(springs: Vector3, steer: float, speed: float, drops: Array[float], delta: float) -> void:
	super(springs + Vector3(0, LOWER, 0), steer, speed, drops, delta)


## awake: somebody drives; brakes: 0-1.
func shine(awake: bool, brakes: float, delta: float) -> void:
	_awake = move_toward(_awake, 1.0 if awake else 0.0, delta * 3.0)
	_brakes = move_toward(_brakes, brakes, delta * 10.0)
	_skin.set_shader_parameter(&"awake", _awake)
	_skin.set_shader_parameter(&"brakes", _brakes)


func on_wheel(side: float) -> Vector3:
	var turned: float = clampf(-_turned * 2.0, -1.0, 1.0)
	var at := Vector3(side * WHEEL_RIM * 0.95, WHEEL_RIM * 0.2, 0.02).rotated(Vector3.BACK, turned)
	return STEERING_AT + Basis(Vector3.RIGHT, STEERING_TILT) * at


## No smoke comes out of this one.
func puff(_strength: float) -> void:
	pass


func _seats() -> void:
	var cloth := _stuff(CLOTH, 0.85, 0.0)
	var dark := _stuff(DARK, 0.8, 0.0)
	_box(Vector3(0, 0.27, 0.0), Vector3(1.46, 0.05, 1.5), dark)
	for spot: Vector2 in [Vector2(-0.36, 0.16), Vector2(0.36, 0.16), Vector2(-0.265, 0.98), Vector2(0.265, 0.98)]:
		_box(Vector3(spot.x, 0.41, spot.y), Vector3(0.50, 0.18, 0.50), cloth, 0.07)
		_box(Vector3(spot.x, 0.70, spot.y + 0.30), Vector3(0.48, 0.60, 0.13), cloth, 0.06, Vector3(0.20, 0, 0))
	# A plain board, and one wide pane that glows.
	_box(Vector3(0, 0.86, -0.74), Vector3(1.44, 0.16, 0.34), cloth, 0.07)
	_box(Vector3(-0.12, 0.985, -0.60), Vector3(0.62, 0.13, 0.018), dark, 0.008, Vector3(-0.2, 0, 0))
	_box(Vector3(-0.12, 0.985, -0.589), Vector3(0.58, 0.10, 0.010), _stuff(Color(0.25, 0.62, 0.60), 0.3, 0.0, 0.7), 0.004, Vector3(-0.2, 0, 0))
	var tilted := Node3D.new()
	tilted.position = STEERING_AT
	tilted.rotation.x = STEERING_TILT
	_shell.add_child(tilted)
	tilted.add_child(_steering)
	var ring := TorusMesh.new()
	ring.inner_radius = WHEEL_RIM - 0.016
	ring.outer_radius = WHEEL_RIM + 0.016
	_add(_steering, ring, Vector3.ZERO, dark).rotation.x = PI * 0.5
	_add(_steering, _soft_box(Vector3(WHEEL_RIM * 1.9, 0.07, 0.03), 0.014), Vector3.ZERO, dark)
	_disc(tilted, Vector3(0, 0, -0.14), 0.022, 0.26, dark, Vector3(PI * 0.5, 0, 0))


func _details() -> void:
	var dark := _stuff(DARK, 0.5, 0.0)
	for side: float in [-1.0, 1.0]:
		# Mirrors on thin arms.
		_rod(Vector3(side * 0.80, 1.02, -0.66), Vector3(side * 0.95, 1.06, -0.66), 0.014, dark)
		_box(Vector3(side * 1.00, 1.09, -0.66), Vector3(0.18, 0.12, 0.09), dark, 0.04)
	_box(Vector3(0, 0.55, 1.835), Vector3(0.40, 0.10, 0.03), _stuff(Color(0.90, 0.90, 0.87), 0.5, 0.0), 0.008)
	# Two short teeth of light paint in front, as the animal has them.
	for side: float in [-1.0, 1.0]:
		_box(Vector3(side * 0.045, 0.50, -1.915), Vector3(0.075, 0.12, 0.03), _stuff(Color(0.93, 0.92, 0.88), 0.4, 0.0), 0.012)
	for side: float in [-1.0, 1.0]:
		var words := Label3D.new()
		words.text = "Murmeli"
		words.font_size = 96
		words.pixel_size = 0.0008
		words.outline_size = 0
		words.modulate = Color(0.95, 0.93, 0.88)
		words.shaded = true
		words.double_sided = false
		words.position = Vector3(side * 0.884, 0.56, -0.20)
		words.rotation.y = side * PI * 0.5
		_shell.add_child(words)


## Dark inside around every wheel: one does not look into the car from below.
func _wheel_houses() -> void:
	var dark := _stuff(Color(0.02, 0.02, 0.022), 1.0, 0.0)
	dark.cull_mode = BaseMaterial3D.CULL_DISABLED
	for hub: Vector3 in HUBS:
		_add(_shell, _half_drum(signf(hub.x)), Vector3(0, SIZE, hub.z), dark)


## Half a drum, closed towards the middle of the car, open below.
static func _half_drum(side: float) -> ArrayMesh:
	const PARTS: int = 18
	const WIDE: float = 0.412
	const INSIDE: float = 0.54
	const OUTSIDE: float = 0.845
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in PARTS:
		var one: Vector2 = Vector2.from_angle(lerpf(-0.12, PI + 0.12, float(i) / PARTS)) * WIDE
		var two: Vector2 = Vector2.from_angle(lerpf(-0.12, PI + 0.12, float(i + 1) / PARTS)) * WIDE
		var a := Vector3(side * INSIDE, one.y, one.x)
		var b := Vector3(side * INSIDE, two.y, two.x)
		var c := Vector3(side * OUTSIDE, one.y, one.x)
		var d := Vector3(side * OUTSIDE, two.y, two.x)
		for at: Vector3 in [a, b, d, a, d, c, a, Vector3(side * INSIDE, -0.05, 0), b]:
			tool.add_vertex(at)
	tool.generate_normals()
	return tool.commit()


func _new_wheel(i: int) -> void:
	var side: float = signf(HUBS[i].x)
	var hub := Node3D.new()
	hub.position = HUBS[i]
	add_child(hub)
	_wheels.append(hub)
	var spin := Node3D.new()
	hub.add_child(spin)
	_spins.append(spin)
	var tyre := TorusMesh.new()
	tyre.inner_radius = SIZE - 0.10
	tyre.outer_radius = SIZE
	var made: MeshInstance3D = _add(spin, tyre, Vector3.ZERO, _stuff(DARK, 0.9, 0.0))
	made.rotation.z = PI * 0.5
	made.scale = Vector3(1, 2.0, 1)
	var flat := Vector3(0, 0, PI * 0.5)
	var light := _stuff(Color(0.86, 0.87, 0.88), 0.35, 0.1)
	_disc(spin, Vector3.ZERO, SIZE - 0.055, 0.15, _stuff(DARK, 0.8, 0.0), flat)
	_disc(spin, Vector3(side * 0.03, 0, 0), 0.055, 0.13, light, flat)
	for k: int in 5:
		var a: float = TAU * k / 5.0
		var spoke: MeshInstance3D = _add(spin, _soft_box(Vector3(0.025, 0.19, 0.085), 0.012), Vector3(side * 0.088, cos(a) * 0.145, sin(a) * 0.145), light)
		spoke.rotation.x = a
