class_name GameTrail
extends Node3D
## Prints of one animal along a line, and on a flight the signs in the tall
## grass: broken stalks with a tuft of hair. Grows while the animal walks.

const PRINTS: Shader = preload("res://shaders/trace_print.gdshader")
const MOST_PRINTS: int = 1200
## See trace_print.gdshader.
const TRODDEN_EARTH: int = 6
const MOST_SIGNS: int = 40

## Depth of a print, and so far it is seen, metres.
@export var depth: float = 0.95
@export var seen_until: float = 20.0
@export var sign_every: float = 6.5

## Metres of trail so far.
var length: float = 0.0
var signs := PackedVector3Array()

var _prints := MultiMeshInstance3D.new()
var _stalks := MultiMeshInstance3D.new()
var _count: int = 0
var _next_print: float = 0.0
var _next_sign: float = 0.0
var _steps: int = 0
var _shape: TerrainShape = TerrainShape.shared()
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 1478
	var flat := QuadMesh.new()
	flat.size = Vector2(2.0, 2.0)
	flat.orientation = PlaneMesh.FACE_Y
	var ink := ShaderMaterial.new()
	ink.shader = PRINTS
	ink.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	_fill(_prints, flat, MOST_PRINTS)
	_prints.material_override = ink
	_prints.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fill(_stalks, _tuft(), MOST_SIGNS)
	_stalks.material_override = BuildingParts.material()


func _fill(what: MultiMeshInstance3D, mesh: Mesh, most: int) -> void:
	what.multimesh = MultiMesh.new()
	what.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	what.multimesh.use_custom_data = what == _prints
	what.multimesh.mesh = mesh
	what.multimesh.instance_count = most
	what.multimesh.visible_instance_count = 0
	what.custom_aabb = AABB(Vector3(-400, -100, -400), Vector3(800, 300, 800))
	add_child(what)


## Stalks bent to one side, and hair that hangs on them.
func _tuft() -> Mesh:
	var sketch := MeshSketch.new()
	var straw := Color(0.55, 0.46, 0.22)
	for i: int in 7:
		var foot := Vector3(_rng.randf_range(-0.13, 0.13), 0, _rng.randf_range(-0.10, 0.10))
		var knee: Vector3 = foot + Vector3(_rng.randf_range(-0.04, 0.04), _rng.randf_range(0.50, 0.78), _rng.randf_range(0.0, 0.08))
		sketch.stick(foot, knee, 0.006, 0.005, 4, straw)
		sketch.stick(knee, knee + Vector3(_rng.randf_range(-0.10, 0.10), _rng.randf_range(-0.22, -0.05), _rng.randf_range(0.18, 0.34)), 0.005, 0.002, 4, straw)
	for i: int in 16:
		var root := Vector3(_rng.randf_range(-0.05, 0.05), _rng.randf_range(0.60, 0.72), _rng.randf_range(0.02, 0.12))
		sketch.stick(root, root + Vector3(_rng.randf_range(-0.05, 0.05), _rng.randf_range(-0.09, 0.01), _rng.randf_range(-0.03, 0.08)), 0.0035, 0.0012, 3, Color(0.70, 0.60, 0.46))
	return sketch.commit()


func wipe() -> void:
	_count = 0
	_steps = 0
	length = 0.0
	_next_print = 0.0
	_next_sign = sign_every * 0.4
	signs.clear()
	_prints.multimesh.visible_instance_count = 0
	_stalks.multimesh.visible_instance_count = 0


## One straight piece of the way of an animal of this kind.
func walk(from: Vector3, to: Vector3, who: Quarry, with_signs: bool, stride: float = 1.0) -> void:
	var way := Vector3(to.x - from.x, 0, to.z - from.z)
	var far: float = way.length()
	if far < 0.01:
		return
	way /= far
	while _next_print <= length + far:
		var at: Vector3 = from + way * (_next_print - length)
		_put_print(at, way, who)
		_next_print += who.print_step.y * stride
	while with_signs and _next_sign <= length + far and signs.size() < MOST_SIGNS:
		_put_sign(from + way * (_next_sign - length) + way.cross(Vector3.UP) * _rng.randf_range(-0.25, 0.25), way)
		_next_sign += sign_every * _rng.randf_range(0.8, 1.2)
	length += far


func along(line: PackedVector2Array, who: Quarry) -> void:
	for i: int in line.size() - 1:
		walk(Vector3(line[i].x, 0, line[i].y), Vector3(line[i + 1].x, 0, line[i + 1].y), who, false)


func mark(at: Vector3) -> void:
	if signs.size() < MOST_SIGNS:
		_put_sign(at + Vector3(0.7, 0, 0.3), Vector3.FORWARD)


func _put_print(at: Vector3, way: Vector3, who: Quarry) -> void:
	if _count + 2 > MOST_PRINTS:
		return
	_steps += 1
	var foot: Vector3 = at + way.cross(Vector3.UP) * who.print_step.x * (1.0 if _steps % 2 == 0 else -1.0)
	foot.y = _shape.height_at(foot.x, foot.z)
	var up: Vector3 = _shape.normal_at(foot.x, foot.z)
	# The print looks ahead along its -z.
	var back: Vector3 = -way.rotated(Vector3.UP, _rng.randfn() * 0.08)
	var side: Vector3 = up.cross(back).normalized()
	var turn := Basis(side, up, side.cross(up))
	# Earth trodden open below it, or nobody would find a print in the turf.
	_stamp(turn, foot, who.print_size * Vector2(3.4, 2.9) * _rng.randf_range(0.8, 1.2), TRODDEN_EARTH, 0.80)
	_stamp(turn, foot + up * 0.002, who.print_size * _rng.randf_range(0.95, 1.06), who.print_kind, depth)


func _stamp(turn: Basis, foot: Vector3, size: Vector2, kind: int, deep: float) -> void:
	_prints.multimesh.set_instance_transform(_count, Transform3D(Basis(turn.x * size.x, turn.y, turn.z * size.y), foot))
	_prints.multimesh.set_instance_custom_data(_count, Color(deep, kind, _rng.randf(), seen_until))
	_count += 1
	_prints.multimesh.visible_instance_count = _count


func _put_sign(at: Vector3, way: Vector3) -> void:
	at.y = _shape.height_at(at.x, at.z)
	_stalks.multimesh.set_instance_transform(signs.size(), Transform3D(Basis.looking_at(-way, Vector3.UP).scaled(Vector3.ONE * _rng.randf_range(0.95, 1.2)), at))
	signs.append(at)
	_stalks.multimesh.visible_instance_count = signs.size()
