class_name TitleBirds
extends Node3D
## A few birds far out over the lake, dark against the morning: two strokes of a
## pen each. They cross the picture slowly and come again.

@export var count: int = 5
## Distance from the camera, height over it, metres; and metres per second.
@export var far := Vector2(150.0, 230.0)
@export var high := Vector2(16.0, 34.0)
@export var pace: float = 6.5
@export var span: float = 1.8
## So far to both sides they fly, metres.
@export var reach: float = 130.0

const DARK := Color(0.10, 0.06, 0.09)

var _middle := Vector3.ZERO
var _across := Vector3.RIGHT
var _ahead := Vector3.FORWARD
var _birds: Array[Dictionary] = []
var _seconds: float = 0.0


func setup(camera: Camera3D, ahead: Vector3) -> void:
	_middle = camera.global_position
	_ahead = ahead
	_across = ahead.cross(Vector3.UP)


func _ready() -> void:
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = DARK
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	var lead := Vector3(randf_range(-reach, 0.0), randf_range(high.x, high.y), randf_range(far.x, far.y))
	for i: int in count:
		var wings: Array[MeshInstance3D] = []
		var body := Node3D.new()
		add_child(body)
		for side: float in [-1.0, 1.0]:
			var wing := MeshInstance3D.new()
			wing.mesh = _wing(side)
			wing.material_override = paint
			wing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			body.add_child(wing)
			wings.append(wing)
		_birds.append({body = body, wings = wings, at = lead + Vector3(-i * 5.5, randf_range(-3.0, 3.0), randf_range(-8.0, 8.0)), beat = randf() * TAU})


## Narrow, swept back at the tip.
func _wing(side: float) -> ArrayMesh:
	var half: float = span * 0.5
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(0, 0, -0.16), Vector3(side * half * 0.5, 0.05, -0.13), Vector3(0, 0, 0.18), Vector3(side * half * 0.5, 0.05, 0.05), Vector3(side * half, 0.0, 0.16)])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 1, 3, 2, 1, 4, 3])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _process(delta: float) -> void:
	_seconds += delta
	for bird: Dictionary in _birds:
		bird.at.x += pace * delta
		if bird.at.x > reach:
			bird.at.x -= reach * 2.0
		var body: Node3D = bird.body
		body.global_position = _middle + _across * bird.at.x + _ahead * bird.at.z + Vector3.UP * (bird.at.y + sin(_seconds * 0.4 + bird.beat) * 1.2)
		body.global_basis = Basis.looking_at((_across * 0.45 + _ahead).normalized(), Vector3.UP)
		# Some beats, then a glide.
		var beats: float = smoothstep(-0.2, 0.3, sin(_seconds * 0.7 + bird.beat))
		var lift: float = 0.16 + sin(_seconds * 9.0 + bird.beat) * 0.55 * beats
		(bird.wings[0] as Node3D).rotation.z = -lift
		(bird.wings[1] as Node3D).rotation.z = lift
