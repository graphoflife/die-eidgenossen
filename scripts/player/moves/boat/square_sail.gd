class_name SquareSail
extends Node3D
## Mast, yard, sail, ropes and pennant. Origin = foot of the mast. It only
## shows; how hard the wind pushes is worked out by the boat.

@export var hoist_speed: float = 0.36

const MAST: float = 7.4
const WIDE: float = 4.7
const TALL: float = 4.3
const YARD_UP: float = 6.75
const YARD_DOWN: float = 2.35
const LINEN := Color(0.80, 0.71, 0.55)

## 0 = rolled up on the lowered yard, 1 = set. Moves towards `wanted`.
var hoisted: float = 0.0
var wanted: float = 0.0
## Turn of the yard, radians: positive = its left end goes back.
var brace: float = 0.0

var _yard := Node3D.new()
var _sail := MeshInstance3D.new()
var _pennant := MeshInstance3D.new()
var _ropes: Array[Node3D] = []
var _fill: float = 0.0
var _flap: float = 0.0
## Deck rings of the sheets, seen from the foot of the mast.
var _rings: Array[Vector3] = []


func _init(rings: Array[Vector3]) -> void:
	_rings = rings


func _ready() -> void:
	var sketch := MeshSketch.new()
	sketch.stick(Vector3(0, -0.3, 0), Vector3(0, MAST, 0), 0.095, 0.058, 9, BuildingParts.PLANK * 0.95, true)
	for side: float in [-1.0, 1.0]:
		sketch.stick(Vector3(0, MAST - 0.45, 0), Vector3(side * 1.36, 0.75, 1.15), 0.013, 0.013, 5, ROPE)
	sketch.stick(Vector3(0, MAST - 0.40, 0), Vector3(0, 1.15, -4.35), 0.013, 0.013, 5, ROPE)
	BuildingParts.add_mesh(self, sketch)
	add_child(_yard)
	var spar := MeshSketch.new()
	for side: float in [-1.0, 1.0]:
		spar.stick(Vector3(0, 0.05, -0.12), Vector3(side * (WIDE * 0.5 + 0.18), 0.05, -0.12), 0.062, 0.038, 8, BuildingParts.PLANK * 0.85, true)
	for i: int in 9:
		var x: float = lerpf(-WIDE * 0.48, WIDE * 0.48, i / 8.0)
		spar.stick(Vector3(x, -0.03, -0.14), Vector3(x, 0.12, -0.14), 0.052, 0.052, 6, ROPE)
	BuildingParts.add_mesh(_yard, spar)
	_sail.mesh = _net(18, 14)
	_sail.position.z = -0.14
	_sail.material_override = _cloth(LINEN, LINEN, false)
	_sail.custom_aabb = AABB(Vector3(-3, -5, -2), Vector3(6, 6, 4))
	_yard.add_child(_sail)
	_pennant.mesh = _net(22, 2)
	_pennant.position.y = MAST - 0.12
	_pennant.material_override = _cloth(Color(0.80, 0.80, 0.76), Color(0.03, 0.14, 0.40), true)
	_pennant.custom_aabb = AABB(Vector3(-2, -2, -2), Vector3(4, 3, 4))
	add_child(_pennant)
	for i: int in 2:
		var rope := Node3D.new()
		var line := MeshSketch.new()
		line.stick(Vector3.ZERO, Vector3(0, 1, 0), 0.011, 0.011, 5, ROPE)
		BuildingParts.add_mesh(rope, line)
		rope.top_level = true
		add_child(rope)
		_ropes.append(rope)

const ROPE := Color(0.30, 0.235, 0.145, 0.0)


func _net(columns: int, rows: int) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j: int in rows + 1:
		for i: int in columns + 1:
			tool.set_uv(Vector2(float(i) / columns, float(j) / rows))
			tool.set_normal(Vector3.FORWARD)
			tool.add_vertex(Vector3(float(i) / columns - 0.5, -float(j) / rows, 0))
	for j: int in rows:
		for i: int in columns:
			var a: int = j * (columns + 1) + i
			for k: int in [a, a + 1, a + columns + 2, a, a + columns + 2, a + columns + 1]:
				tool.add_index(k)
	return tool.commit()


func _cloth(color: Color, stripe: Color, pennant: bool) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/sail.gdshader")
	paint.set_shader_parameter(&"color", color)
	paint.set_shader_parameter(&"stripe", stripe)
	paint.set_shader_parameter(&"pennant", pennant)
	paint.set_shader_parameter(&"size", Vector2(1.9, 0.34) if pennant else Vector2(WIDE, TALL))
	paint.set_shader_parameter(&"grain_tex", NoiseTextures.grain())
	return paint


## press: how full the sail is, -1 to 1. wind: in the world, m/s.
func advance(delta: float, press: float, wind: Vector2) -> void:
	hoisted = move_toward(hoisted, wanted, hoist_speed * delta)
	var up: float = smoothstep(0.0, 1.0, hoisted)
	_yard.position.y = lerpf(YARD_DOWN, YARD_UP, up)
	_yard.rotation.y = lerp_angle(_yard.rotation.y, brace * up, 1.0 - exp(-1.6 * delta))
	_yard.rotation.z = 0.05 * sin(hoisted * 23.0) * (1.0 - absf(hoisted - 0.5) * 2.0)
	_fill = lerpf(_fill, press, 1.0 - exp(-2.6 * delta))
	_flap = lerpf(_flap, smoothstep(0.35, 0.05, absf(press)) * smoothstep(1.0, 6.0, wind.length()), 1.0 - exp(-3.0 * delta))
	var seconds: float = Swell.seconds()
	var paint: ShaderMaterial = _sail.material_override
	paint.set_shader_parameter(&"fill", _fill)
	paint.set_shader_parameter(&"flap", _flap)
	paint.set_shader_parameter(&"seconds", seconds)
	paint.set_shader_parameter(&"size", Vector2(WIDE, maxf(TALL * up, 0.02)))
	paint = _pennant.material_override
	paint.set_shader_parameter(&"seconds", seconds)
	paint.set_shader_parameter(&"fill", smoothstep(0.5, 5.0, wind.length()))
	_pennant.global_rotation = Vector3(0, atan2(-wind.y, wind.x), 0)
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		var corner: Vector3 = _yard.global_transform * Vector3(side * WIDE * 0.475, -TALL * up * 0.94, -0.14)
		_stretch(_ropes[i], global_transform * _rings[i], corner)


func _stretch(rope: Node3D, from: Vector3, to: Vector3) -> void:
	var way: Vector3 = to - from
	var turn := Basis(Quaternion(Vector3.UP, way.normalized()))
	rope.global_transform = Transform3D(turn.scaled_local(Vector3(1, way.length(), 1)), from)
