class_name BirdBurst
extends MultiMeshInstance3D
## A great flock of jackdaws that rises all at once out of a gorge, turns once in
## the sky and is gone. Every bird follows a formula of the time, nobody is steered.

@export var seconds: float = 17.0
## The last bird leaves so much later than the first.
@export var spread: float = 1.1
@export var climb: float = 11.0
@export var circle: float = 17.0

const VOICES: int = 7

var _starts := PackedVector3Array()
## Turn, delay, own height, own width.
var _own := PackedVector4Array()
var _time: float = 0.0
var _next_voice: float = 0.0
var _voices: int = 0
var _middle: Vector3


## level: height of the one who watches; they come from below it.
static func make(level: float, at: Vector2, row: Vector2, depth: float, count: int) -> BirdBurst:
	var it := BirdBurst.new()
	var shape: TerrainShape = TerrainShape.shared()
	it._middle = Vector3(at.x, level, at.y)
	for i: int in count:
		var along: float = randf_range(-26.0, 26.0)
		var spot: Vector2 = at + row * along + row.orthogonal() * randf_range(-2.5, 2.5)
		var high: float = maxf(level - depth * randf_range(0.25, 1.1), shape.height_at(spot.x, spot.y) + 0.8)
		it._starts.append(Vector3(spot.x, high, spot.y))
		it._own.append(Vector4(randf() * TAU, absf(along) / 26.0 * 0.9 + randf() * 0.7, randf_range(0.75, 1.25), randf_range(0.6, 1.4)))
	return it


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	cast_shadow = SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(_middle - Vector3(90, 40, 90), Vector3(180, 150, 180))
	var all := MultiMesh.new()
	all.transform_format = MultiMesh.TRANSFORM_3D
	all.mesh = _bird()
	all.instance_count = _starts.size()
	multimesh = all
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/flock.gdshader")
	material_override = paint
	_place()


## Body and two wings, half a metre from tip to tip. -z is ahead.
static func _bird() -> ArrayMesh:
	var points := PackedVector3Array([
		Vector3(0, 0.02, -0.19), Vector3(0.045, 0, 0.02), Vector3(-0.045, 0, 0.02), Vector3(0.045, 0, 0.02), Vector3(0.05, 0, 0.21), Vector3(-0.05, 0, 0.21),
		Vector3(0.045, 0, 0.02), Vector3(-0.05, 0, 0.21), Vector3(-0.045, 0, 0.02)])
	for side: float in [1.0, -1.0]:
		points.append_array([Vector3(0.03 * side, 0, -0.09), Vector3(0.21 * side, 0, -0.08), Vector3(0.03 * side, 0, 0.06),
			Vector3(0.21 * side, 0, -0.08), Vector3(0.20 * side, 0, 0.05), Vector3(0.03 * side, 0, 0.06),
			Vector3(0.21 * side, 0, -0.08), Vector3(0.38 * side, 0, 0.04), Vector3(0.20 * side, 0, 0.05)])
	var parts: Array = []
	parts.resize(Mesh.ARRAY_MAX)
	parts[Mesh.ARRAY_VERTEX] = points
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts)
	return mesh


func _process(delta: float) -> void:
	_time += delta
	if _time > seconds:
		queue_free()
		return
	_place()
	if _voices < VOICES and _time > _next_voice:
		_voices += 1
		_next_voice += randf_range(0.15, 0.7)
		SkillSounds.play(self, &"life_jackdaw", _at(randi() % _starts.size(), _time), 4.0, 1.0)


func _place() -> void:
	for i: int in _starts.size():
		var here: Vector3 = _at(i, _time)
		var next: Vector3 = _at(i, _time + 0.08)
		var ahead: Vector3 = next - here
		var size: float = 1.0 - smoothstep(seconds - 2.5, seconds, _time + _own[i].y)
		var turn := Basis.IDENTITY if ahead.length_squared() < 0.0004 else Basis.looking_at(ahead, Vector3.UP)
		multimesh.set_instance_transform(i, Transform3D(turn.scaled(Vector3.ONE * size), here))


## Straight up first, then one wide turn together and away.
func _at(i: int, when: float) -> Vector3:
	var own: Vector4 = _own[i]
	var t: float = maxf(when - own.y * spread / 1.6, 0.0)
	var up: float = climb * own.z * (t - 0.4 * (1.0 - exp(-t / 0.4)))
	up = 42.0 * own.z * (1.0 - exp(-up / 42.0))
	var wide: float = circle * own.w * smoothstep(0.4, 5.0, t)
	var angle: float = own.x * 0.45 + t * 0.62
	var wobble := Vector3(sin(t * 2.1 + own.x), 0.6 * sin(t * 2.7 + own.x * 3.0), cos(t * 1.8 + own.x * 2.0)) * 0.9 * minf(t, 1.0)
	return _starts[i] + Vector3(cos(angle) * wide, up, sin(angle) * wide) + Vector3(-1.0, 0, -0.35) * pow(maxf(t - 5.0, 0.0), 1.7) * 1.4 + wobble
