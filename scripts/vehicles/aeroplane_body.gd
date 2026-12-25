class_name AeroplaneBody
extends Node3D
## What one sees of the "Heugümper" (grasshopper), a small aeroplane of about
## 1970 of our own design: high wings on struts, fat tyres, a big cabin of glass.
## Nose towards -z, the wheels stand on y = 0.

const YELLOW := Color(0.97, 0.72, 0.10)
const CREAM := Color(0.93, 0.89, 0.78)
const GREEN := Color(0.06, 0.36, 0.27)
const DARK := Color(0.035, 0.036, 0.04)
const METAL := Color(0.72, 0.73, 0.75)
const LEATHER := Color(0.42, 0.20, 0.09)

## See Hull.
const RIBS: Array[Array] = [
	[-2.62, 1.14, 0.20, 0.20, 2.0], [-2.56, 1.13, 0.36, 0.34, 2.2], [-2.35, 1.12, 0.46, 0.43, 2.4], [-1.95, 1.12, 0.51, 0.48, 2.6], [-1.40, 1.14, 0.55, 0.52, 2.8],
	[-1.12, 1.17, 0.57, 0.56, 3.0], [-0.62, 1.40, 0.60, 0.80, 3.6], [0.0, 1.40, 0.61, 0.81, 3.8], [0.62, 1.39, 0.59, 0.79, 3.6], [1.12, 1.33, 0.52, 0.66, 3.0], [1.7, 1.31, 0.40, 0.48, 2.6],
	[2.6, 1.33, 0.25, 0.31, 2.3], [3.5, 1.38, 0.13, 0.20, 2.1], [4.15, 1.42, 0.05, 0.13, 2.0]]
const WING_Y: float = 2.20
const HALF_SPAN: float = 5.0
const CHORD: float = 1.52
const WHEEL: float = 0.37

static var _paint: StandardMaterial3D

var _shell := Node3D.new()
var _propeller := Node3D.new()
var _disc: MeshInstance3D
var _elevator := Node3D.new()
var _rudder := Node3D.new()
var _flaps: Array[Node3D] = [Node3D.new(), Node3D.new()]
var _stick := Node3D.new()
var _turns: float = 0.0
var _orders := Vector3.ZERO


func _init() -> void:
	add_child(_shell)
	if _paint == null:
		_paint = StandardMaterial3D.new()
		_paint.vertex_color_use_as_albedo = true
		_paint.vertex_color_is_srgb = true
		_paint.roughness = 0.52
		# Not shiny: in the sun the broad wings would burn out to white.
		_paint.metallic_specular = 0.22
		_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	_fuselage()
	_wings()
	_tail()
	_gear()
	_nose()
	_cabin()


# --- For the aeroplane and its driver --------------------------------------------------

## orders: roll, nose, throttle.
func show_state(lies: Transform3D, orders: Vector3, delta: float) -> void:
	_shell.transform = lies
	_orders = _orders.lerp(orders, 1.0 - exp(-10.0 * delta))
	_elevator.rotation.x = _orders.y * 0.42
	_rudder.rotation.y = _orders.x * 0.35
	_flaps[0].rotation.x = _orders.x * 0.38
	_flaps[1].rotation.x = -_orders.x * 0.38
	_stick.rotation = Vector3(-_orders.y * 0.22, 0, -_orders.x * 0.25)
	_turns = lerpf(_turns, 0.0 if orders.z <= 0.0 else 14.0 + 40.0 * orders.z, 1.0 - exp(-1.6 * delta))
	_propeller.rotate_object_local(Vector3.BACK, -_turns * delta)
	_disc.transparency = 1.0 - 0.30 * smoothstep(8.0, 22.0, _turns)


func seat_space() -> Transform3D:
	return _shell.global_transform.orthonormalized()


## Both hands on the stick.
func on_wheel(side: float) -> Vector3:
	return _stick.transform * Vector3(side * 0.05, 0.42 + side * 0.05, 0.0)


## A tip of the wing, in the world.
func tip(side: float) -> Vector3:
	return _shell.global_transform * Vector3(side * HALF_SPAN, WING_Y + 0.12, 0.4)


# --- Skin ------------------------------------------------------------------------------

## One skin, shown twice: painted with holes, and the panes in them.
func _fuselage() -> void:
	var mesh: ArrayMesh = Hull.skin(RIBS)
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/plane_skin.gdshader")
	CarBody._add(_shell, mesh, Vector3.ZERO, paint)
	var pane := ShaderMaterial.new()
	pane.shader = preload("res://shaders/plane_glass.gdshader")
	CarBody._add(_shell, mesh, Vector3.ZERO, pane).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# --- Wings -----------------------------------------------------------------------------

## The cut through a wing: x from the front edge back, y up; both 0 to 1 of the chord.
static func _cut(thick: float) -> PackedVector2Array:
	var made := PackedVector2Array()
	for back: float in [1.0, 0.8, 0.55, 0.3, 0.14, 0.05, 0.0, 0.05, 0.14, 0.3, 0.55, 0.8, 1.0]:
		var high: float = thick * (1.55 * sqrt(back) * (1.0 - back) + 0.02)
		made.append(Vector2(back, high if made.size() < 7 else -high * 0.35))
	return made


## stations: x, y, z of the front edge, chord, height of the cut.
static func _sheet(stations: Array[Array], tones: Callable, upright: bool = false) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(0)
	for i: int in stations.size() - 1:
		var rows: Array[PackedVector3Array] = []
		for s: Array in [stations[i], stations[i + 1]]:
			var row := PackedVector3Array()
			for p: Vector2 in _cut(s[4]):
				var side := Vector3(p.y, 0, 0) if upright else Vector3(0, p.y, 0)
				row.append(Vector3(s[0], s[1], s[2] + p.x * s[3]) + side * s[3])
			rows.append(row)
		tool.set_color(tones.call((float(stations[i][0]) + float(stations[i + 1][0])) * 0.5))
		for k: int in rows[0].size() - 1:
			for corner: Vector3 in [rows[0][k], rows[1][k], rows[1][k + 1], rows[0][k], rows[1][k + 1], rows[0][k + 1]]:
				tool.add_vertex(corner)
	tool.index()
	tool.generate_normals()
	return tool.commit()


func _wings() -> void:
	var stations: Array[Array] = []
	for i: int in 25:
		var x: float = lerpf(-HALF_SPAN, HALF_SPAN, i / 24.0)
		var out: float = absf(x) / HALF_SPAN
		var round_: float = sqrt(maxf(1.0 - pow(smoothstep(0.86, 1.02, out), 2.0), 0.02))
		stations.append([x, WING_Y + 0.13 * out, -0.72 + (1.0 - round_) * 0.55, CHORD * round_, 0.17])
	CarBody._add(_shell, _sheet(stations, func(x: float) -> Color: return GREEN if absf(x) > 3.2 and absf(x) < 4.0 else (YELLOW if absf(x) > 0.62 else CREAM)), Vector3.ZERO, _paint)
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		_flaps[i].position = Vector3(side * 3.1, WING_Y + 0.085, 0.72)
		_flaps[i].rotation.y = 0.0
		_shell.add_child(_flaps[i])
		_plate(_flaps[i], Vector3(0, 0, 0.13), Vector3(2.0, 0.028, 0.26), CREAM)
		_rod(Vector3(side * 0.50, 0.72, -0.18), Vector3(side * 2.75, WING_Y + 0.05, -0.12), 0.035, CREAM)
		_rod(Vector3(side * 0.50, 0.72, -0.10), Vector3(side * 2.75, WING_Y + 0.05, 0.42), 0.028, CREAM)


func _tail() -> void:
	var flat: Array[Array] = []
	for i: int in 13:
		var x: float = lerpf(-1.75, 1.75, i / 12.0)
		var round_: float = sqrt(maxf(1.0 - pow(smoothstep(0.7, 1.04, absf(x) / 1.75), 2.0), 0.03))
		flat.append([x, 1.47, 3.32 + (1.0 - round_) * 0.3 + absf(x) * 0.08, 0.62 * round_, 0.16])
	CarBody._add(_shell, _sheet(flat, func(_x: float) -> Color: return YELLOW), Vector3.ZERO, _paint)
	_elevator.position = Vector3(0, 1.47, 4.0)
	_shell.add_child(_elevator)
	for side: float in [-1.0, 1.0]:
		_plate(_elevator, Vector3(side * 0.92, 0, 0.17), Vector3(1.45, 0.03, 0.34), CREAM)
	var fin: Array[Array] = []
	for i: int in 9:
		var up: float = i / 8.0
		var round_: float = sqrt(maxf(1.0 - pow(smoothstep(0.72, 1.03, up), 2.0), 0.03))
		fin.append([0.0, 1.40 + 1.22 * up, 3.05 + 0.75 * up + (1.0 - round_) * 0.25, lerpf(1.0, 0.42, up) * round_, 0.11])
	var skin := SurfaceTool.new()
	skin.create_from(_sheet(fin, func(_x: float) -> Color: return YELLOW, true), 0)
	CarBody._add(_shell, skin.commit(), Vector3.ZERO, _paint)
	_rudder.position = Vector3(0, 1.42, 4.10)
	_shell.add_child(_rudder)
	_plate(_rudder, Vector3(0, 0.55, 0.20), Vector3(0.035, 1.08, 0.38), GREEN)


func _gear() -> void:
	var rubber: StandardMaterial3D = CarBody._stuff(DARK, 0.9, 0.0)
	var hub: StandardMaterial3D = CarBody._stuff(CREAM, 0.4, 0.0)
	for side: float in [-1.0, 1.0]:
		_rod(Vector3(side * 0.36, 0.74, -0.78), Vector3(side * 1.02, WHEEL, -0.75), 0.05, YELLOW)
		_rod(Vector3(side * 0.36, 0.72, -0.30), Vector3(side * 1.00, WHEEL, -0.72), 0.03, YELLOW)
		_tyre(Vector3(side * 1.10, WHEEL, -0.75), WHEEL, 0.25, rubber, hub)
	_rod(Vector3(0, 1.22, 3.35), Vector3(0, 0.80, 3.72), 0.028, METAL)
	_tyre(Vector3(0, 0.78, 3.74), 0.13, 0.08, rubber, hub)


func _tyre(at: Vector3, radius: float, wide: float, rubber: Material, hub: Material) -> void:
	var mesh := TorusMesh.new()
	mesh.outer_radius = radius
	mesh.inner_radius = radius - wide
	mesh.rings = 28
	mesh.ring_segments = 12
	CarBody._add(_shell, mesh, at, rubber).rotation.z = PI * 0.5
	CarBody._disc(_shell, at, radius * 0.45, wide * 0.8, hub, Vector3(0, 0, PI * 0.5))


func _nose() -> void:
	var dark: StandardMaterial3D = CarBody._stuff(DARK, 0.6, 0.0)
	# Two mouths for the air, and the pipe.
	for side: float in [-1.0, 1.0]:
		var mouth := CarBody._soft_box(Vector3(0.24, 0.17, 0.08), 0.038)
		CarBody._add(_shell, mouth, Vector3(side * 0.23, 1.20, -2.57), dark)
	_rod(Vector3(0.26, 0.72, -1.95), Vector3(0.30, 0.60, -1.62), 0.045, METAL)
	_propeller.position = Vector3(0, 1.14, -2.72)
	_shell.add_child(_propeller)
	var cap := SphereMesh.new()
	cap.radius = 0.19
	cap.height = 0.56
	cap.is_hemisphere = false
	CarBody._add(_propeller, cap, Vector3(0, 0, 0.02), CarBody._stuff(GREEN, 0.3, 0.0)).rotation.x = PI * 0.5
	for side: float in [-1.0, 1.0]:
		var blade := CarBody._soft_box(Vector3(0.15, 0.88, 0.035), 0.017)
		CarBody._add(_propeller, blade, Vector3(0, side * 0.50, 0), dark).rotation.y = 0.35 * side
		CarBody._add(_propeller, CarBody._soft_box(Vector3(0.151, 0.12, 0.037), 0.018), Vector3(0, side * 0.88, 0), CarBody._stuff(CREAM, 0.5, 0.0)).rotation.y = 0.35 * side
	var round_ := CylinderMesh.new()
	round_.top_radius = 0.95
	round_.bottom_radius = 0.95
	round_.height = 0.004
	round_.radial_segments = 40
	var blur := StandardMaterial3D.new()
	blur.albedo_color = Color(0.75, 0.76, 0.74, 1.0)
	blur.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	blur.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	blur.cull_mode = BaseMaterial3D.CULL_DISABLED
	_disc = CarBody._add(_shell, round_, Vector3(0, 1.14, -2.73), blur)
	_disc.rotation.x = PI * 0.5
	_disc.transparency = 1.0
	_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _cabin() -> void:
	var leather: StandardMaterial3D = CarBody._stuff(LEATHER, 0.6, 0.0)
	var dark: StandardMaterial3D = CarBody._stuff(DARK, 0.7, 0.0)
	CarBody._add(_shell, CarBody._soft_box(Vector3(0.56, 0.12, 0.50), 0.05), Vector3(0, 0.94, 0.10), leather)
	CarBody._add(_shell, CarBody._soft_box(Vector3(0.54, 0.66, 0.12), 0.05), Vector3(0, 1.28, 0.42), leather).rotation.x = 0.16
	CarBody._add(_shell, CarBody._soft_box(Vector3(0.98, 0.26, 0.10), 0.04), Vector3(0, 1.34, -0.98), dark)
	for i: int in 3:
		CarBody._disc(_shell, Vector3(-0.24 + 0.24 * i, 1.35, -0.92), 0.075, 0.02, CarBody._stuff(CREAM, 0.5, 0.0), Vector3(PI * 0.5, 0, 0))
	_stick.position = Vector3(0, 0.86, -0.36)
	_shell.add_child(_stick)
	var grip := CylinderMesh.new()
	grip.top_radius = 0.02
	grip.bottom_radius = 0.02
	grip.height = 0.46
	CarBody._add(_stick, grip, Vector3(0, 0.23, 0), dark)
	# Its name on both sides of the nose.
	for side: float in [-1.0, 1.0]:
		var words := Label3D.new()
		words.text = "Heugümper"
		words.font_size = 96
		words.pixel_size = 0.0013
		words.outline_size = 0
		words.modulate = GREEN
		words.shaded = true
		words.double_sided = false
		words.position = Vector3(side * 0.545, 1.36, -1.74)
		words.rotation = Vector3(0, side * (PI * 0.5 + 0.06), 0)
		_shell.add_child(words)


func _plate(to: Node3D, at: Vector3, size: Vector3, tone: Color) -> void:
	CarBody._add(to, CarBody._soft_box(size, minf(minf(size.x, size.y), size.z) * 0.48), at, CarBody._stuff(tone, 0.35, 0.0))


func _rod(from: Vector3, to: Vector3, radius: float, tone: Color) -> void:
	Hull.rod(_shell, from, to, radius, CarBody._stuff(tone, 0.35, 0.0))
