class_name LabParts
extends RefCounted
## White shapes for the lab. Everything artificial is made of these, so that only
## the things of the game have colours of their own.

const WHITE := Color(0.94, 0.945, 0.95)
const GREY := Color(0.70, 0.73, 0.76)
const FLOOR := Color(0.84, 0.855, 0.87)
const WAY := Color(0.89, 0.90, 0.91)
const INK := Color(0.20, 0.24, 0.28)
## For signs: without lines, so that words stay easy to read.
const PLAIN := Color(0.97, 0.975, 0.98)
## The one colour that says: here you can do something.
const ACCENT := Color(0.93, 0.36, 0.10)

const SHADER: Shader = preload("res://shaders/lab.gdshader")

static var _materials: Dictionary[Color, ShaderMaterial] = {}
static var _lock := Mutex.new()
## See air().
static var _open: float = 0.0
static var _dark: float = 0.0
static var _font: FontFile


## The font of the game, with smaller copies of each letter for the distance.
static func font() -> Font:
	_lock.lock()
	if _font == null:
		_font = (ThemeDB.fallback_font as FontFile).duplicate()
		_font.generate_mipmaps = true
	_lock.unlock()
	return _font


static func material(tone: Color) -> ShaderMaterial:
	_lock.lock()
	if not _materials.has(tone):
		var made := ShaderMaterial.new()
		made.shader = SHADER
		made.set_shader_parameter(&"tone", tone)
		if tone in [ACCENT, PLAIN]:
			made.set_shader_parameter(&"lines", Vector2.ZERO)
		if tone == ACCENT:
			made.set_shader_parameter(&"glow", 0.25)
		if tone in [ACCENT, PLAIN]:
			made.set_shader_parameter(&"is_sign", 1.0)
		made.set_shader_parameter(&"open_air", _open)
		made.set_shader_parameter(&"dark", _dark)
		_materials[tone] = made
	var found: ShaderMaterial = _materials[tone]
	_lock.unlock()
	return found


## open: under the real sky, where rain and snow reach the shapes. dark: 0 to 1, how
## much lines and signs shine by themselves.
static func air(open: bool, dark: float) -> void:
	if _open == float(open) and is_equal_approx(_dark, dark):
		return
	_lock.lock()
	_open = float(open)
	_dark = dark
	for one: ShaderMaterial in _materials.values():
		one.set_shader_parameter(&"open_air", _open)
		one.set_shader_parameter(&"dark", _dark)
	_lock.unlock()


## A solid box. foot: middle of its lower side. turn: around its foot, radians.
static func box(to: Node3D, foot: Vector3, size: Vector3, tone: Color = WHITE, turn := Vector3.ZERO) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.basis = Basis.from_euler(turn)
	body.position = foot + body.basis.y * size.y * 0.5
	var form := BoxShape3D.new()
	form.size = size
	var shape := CollisionShape3D.new()
	shape.shape = form
	body.add_child(shape)
	body.add_child(slab(Vector3.ZERO, size, tone))
	to.add_child(body)
	return body


## A solid piece from the floor up to a sloping top, across from left to right.
## near and far: z of its ends with the heights there.
static func wedge(to: Node3D, left: float, right: float, near: float, near_high: float, far: float, far_high: float, seen: bool = true, tone: Color = WHITE) -> StaticBody3D:
	const SUNK: float = -0.02
	var p := PackedVector3Array()
	for x: float in [left, right]:
		p.append_array([Vector3(x, SUNK, near), Vector3(x, near_high, near), Vector3(x, far_high, far), Vector3(x, SUNK, far)])
	var form := ConvexPolygonShape3D.new()
	form.points = p
	var shape := CollisionShape3D.new()
	shape.shape = form
	var body := StaticBody3D.new()
	body.add_child(shape)
	to.add_child(body)
	if not seen:
		return body
	var middle := Vector3((left + right) * 0.5, (near_high + far_high) * 0.25, (near + far) * 0.5)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for face: Array in [[0, 1, 2, 3], [4, 5, 6, 7], [1, 2, 6, 5], [0, 1, 5, 4], [3, 2, 6, 7]]:
		var normal: Vector3 = (p[face[1]] - p[face[0]]).cross(p[face[3]] - p[face[0]])
		if normal.is_zero_approx():
			normal = (p[face[2]] - p[face[0]]).cross(p[face[3]] - p[face[0]])
		normal = normal.normalized()
		var order: Array = [0, 1, 2, 0, 2, 3]
		if normal.dot(p[face[0]] - middle) < 0.0:
			normal = -normal
		else:
			# Seen from outside the corners go round clockwise.
			order = [0, 2, 1, 0, 3, 2]
		for i: int in order:
			tool.set_normal(normal)
			tool.add_vertex(p[face[i]])
	var made := MeshInstance3D.new()
	made.mesh = tool.commit()
	made.material_override = material(tone)
	body.add_child(made)
	return body


## Only to be seen.
static func slab(middle: Vector3, size: Vector3, tone: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var made := MeshInstance3D.new()
	made.mesh = mesh
	made.material_override = material(tone)
	made.position = middle
	# Flat things throw no shadow worth drawing, and a floor of kilometres would
	# stretch the map of shadows until those of the figures are lost.
	if size.y < 0.1 or size.x > 500.0:
		made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return made


## Words that stand upright, seen from the front (+z).
static func sign_at(to: Node3D, text: String, at: Vector3, high: float, tone: Color = INK) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font = font()
	label.font_size = 96
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	# Too small to be read from further away: gone instead of broken.
	label.visibility_range_end = clampf(high * 90.0, 14.0, 90.0)
	label.visibility_range_end_margin = label.visibility_range_end * 0.25
	label.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	# A capital letter is about 0.72 of the size of the font.
	label.pixel_size = high / (96.0 * 0.72)
	label.modulate = tone
	label.outline_size = 0
	label.position = at
	to.add_child(label)
	return label


## Words that lie on the floor, read by whoever looks along -z.
static func floor_words(to: Node3D, text: String, at: Vector3, high: float, tone: Color = INK) -> Label3D:
	var label: Label3D = sign_at(to, text, at + Vector3.UP * 0.03, high, tone)
	label.rotation.x = -PI * 0.5
	return label
