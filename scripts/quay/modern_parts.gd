class_name ModernParts
extends RefCounted
## Colours, material and shapes for everything on the promenade since the 19th
## century. What the alpha of a colour means stands in modern.gdshader.

const STONE := Color(0.42, 0.40, 0.36, 1.0)
const GRANITE := Color(0.30, 0.30, 0.29, 1.0)
const GRAVEL := Color(0.40, 0.365, 0.295, 0.9)
const ASPHALT := Color(0.082, 0.096, 0.120, 0.8)
const SLABS := Color(0.31, 0.30, 0.28, 0.835)
const SETTS := Color(0.175, 0.175, 0.180, 0.865)
const SLATE := Color(0.115, 0.130, 0.155, 0.5)
const TILES := Color(0.270, 0.092, 0.050, 0.5)
const COPPER := Color(0.085, 0.215, 0.165, 0.5)
const IRON := Color(0.030, 0.048, 0.040, 0.3)
const STEEL := Color(0.30, 0.31, 0.32, 0.3)
const WHITE := Color(0.76, 0.74, 0.68, 1.0)
## Light, friendly fronts; sun-warm rather than grey.
const PLASTERS: Array[Color] = [Color(0.78, 0.72, 0.58, 1.0), Color(0.80, 0.62, 0.36, 1.0), Color(0.74, 0.50, 0.36, 1.0), Color(0.70, 0.72, 0.62, 1.0), Color(0.82, 0.76, 0.66, 1.0), Color(0.66, 0.64, 0.56, 1.0)]
const PANE_ALPHA: float = 0.7

static var _material: ShaderMaterial
## Parts of a place may be built on several cores at once.
static var _lock := Mutex.new()


static func material() -> ShaderMaterial:
	_lock.lock()
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = preload("res://shaders/modern.gdshader")
		_material.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	var found: ShaderMaterial = _material
	_lock.unlock()
	return found


static func in_use() -> bool:
	return _material != null


## Called when the place leaves, so nothing is left over.
static func forget() -> void:
	_material = null


static func plaster(tint: float) -> Color:
	return PLASTERS[int(tint * 0.999 * PLASTERS.size())]


## reach = seen up to so many metres, 0 = always; small things throw no shadow.
static func add_mesh(parent: Node3D, sketch: MeshSketch, at := Vector3.ZERO, reach: float = 0.0, shadow: bool = true) -> MeshInstance3D:
	if sketch.is_empty():
		return null
	var instance := MeshInstance3D.new()
	instance.mesh = sketch.commit()
	instance.material_override = material()
	instance.position = at
	instance.visibility_range_end = reach
	if not shadow:
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance


## Window; basis.z looks outwards.
static func pane(sketch: MeshSketch, middle: Vector3, size: Vector2, basis: Basis, luck: float) -> void:
	sketch.box(middle, Vector3(size.x, size.y, 0.04), Color(0.05, 0.05, luck, PANE_ALPHA), basis, MeshSketch.FRONT_ONLY)


## Four slopes from one rectangle to a smaller one above it; half sizes.
static func hipped(sketch: MeshSketch, turn: Basis, y: float, low: Vector2, top: Vector2, high: float, color: Color, at := Vector3.ZERO) -> void:
	var foot: Array[Vector3] = [Vector3(-low.x, y, low.y), Vector3(low.x, y, low.y), Vector3(low.x, y, -low.y), Vector3(-low.x, y, -low.y)]
	var head: Array[Vector3] = [Vector3(-top.x, y + high, top.y), Vector3(top.x, y + high, top.y), Vector3(top.x, y + high, -top.y), Vector3(-top.x, y + high, -top.y)]
	for i: int in 4:
		var k: int = (i + 1) % 4
		sketch.quad(at + turn * foot[i], at + turn * head[i], at + turn * head[k], at + turn * foot[k], color)
	sketch.quad(at + turn * head[3], at + turn * head[2], at + turn * head[1], at + turn * head[0], color)


## Sloping ring of `sides` faces between two radii.
static func ring(sketch: MeshSketch, turn: Basis, foot: Vector3, low: float, top: float, high: float, sides: int, color: Color) -> void:
	for i: int in sides:
		var a := Basis(Vector3.UP, TAU * (i + 0.5) / sides) * Vector3.BACK
		var b := Basis(Vector3.UP, TAU * (i + 1.5) / sides) * Vector3.BACK
		sketch.quad(turn * (foot + a * low), turn * (foot + a * top + Vector3.UP * high), turn * (foot + b * top + Vector3.UP * high), turn * (foot + b * low), color)
