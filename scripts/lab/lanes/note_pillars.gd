class_name NotePillars
extends Node3D
## Nine pillars, one for each note, low to high. A note lifts its pillar, lights
## it up and throws the ball on it into the air: louder is higher.

const COUNT: int = 9
const APART: float = 1.25
const LOW: float = 0.7
const STEP: float = 0.14
const RISES: float = 0.9
const BALL: float = 0.27
const GRAVITY: float = 11.0
const TONES: Array[Color] = [Color(0.20, 0.30, 0.78), Color(0.10, 0.52, 0.82), Color(0.05, 0.66, 0.62), Color(0.22, 0.70, 0.28), Color(0.72, 0.76, 0.12),
	Color(0.96, 0.70, 0.08), Color(0.95, 0.45, 0.08), Color(0.90, 0.20, 0.14), Color(0.78, 0.14, 0.50)]

var _pillars: Array[MeshInstance3D] = []
var _balls: Array[MeshInstance3D] = []
var _paints: Array[StandardMaterial3D] = []
var _lit := PackedFloat32Array()
var _up := PackedFloat32Array()
var _ball_at := PackedFloat32Array()
var _ball_speed := PackedFloat32Array()
var _voice: InstrumentVoice


func _init() -> void:
	_lit.resize(COUNT)
	_up.resize(COUNT)
	_ball_at.resize(COUNT)
	_ball_speed.resize(COUNT)
	var round_one := SphereMesh.new()
	round_one.radius = BALL
	round_one.height = BALL * 2.0
	for i: int in COUNT:
		var paint := StandardMaterial3D.new()
		paint.albedo_color = TONES[i].lerp(Color.WHITE, 0.35)
		paint.roughness = 0.5
		paint.emission_enabled = true
		paint.emission = TONES[i]
		paint.emission_energy_multiplier = 0.0
		_paints.append(paint)
		var post := CylinderMesh.new()
		post.top_radius = 0.40
		post.bottom_radius = 0.40
		post.height = 1.0
		post.radial_segments = 28
		post.rings = 1
		_pillars.append(_show(post, paint, i))
		_balls.append(_show(round_one, paint, i))
	_place()


func _show(mesh: Mesh, paint: Material, i: int) -> MeshInstance3D:
	var made := MeshInstance3D.new()
	made.mesh = mesh
	made.material_override = paint
	made.position.x = (i - (COUNT - 1) * 0.5) * APART
	add_child(made)
	return made


func listen(voice: InstrumentVoice) -> void:
	_voice = voice
	voice.began.connect(on_note)


func on_note(note: int, loud: float) -> void:
	if note < COUNT:
		_lit[note] = 1.0
		_ball_speed[note] = lerpf(4.0, 9.5, clampf(loud, 0.0, 1.0))


func ball_height(note: int) -> float:
	return _ball_at[note]


func _process(delta: float) -> void:
	var now: int = _voice.note() if is_instance_valid(_voice) else -1
	for i: int in COUNT:
		var sounds: bool = i == now
		_lit[i] = move_toward(_lit[i], 0.75 if sounds else 0.0, delta * 2.6)
		_up[i] = lerpf(_up[i], (0.5 + _voice.loudness()) * RISES if sounds else 0.0, 1.0 - exp(-(18.0 if sounds else 5.0) * delta))
		_ball_speed[i] -= GRAVITY * delta
		_ball_at[i] += _ball_speed[i] * delta
		if _ball_at[i] <= 0.0:
			_ball_at[i] = 0.0
			_ball_speed[i] = -_ball_speed[i] * 0.45 if _ball_speed[i] < -1.2 else 0.0
		_paints[i].emission_energy_multiplier = 1.6 * _lit[i]
	_place()


func _place() -> void:
	for i: int in COUNT:
		var high: float = LOW + STEP * i + _up[i]
		_pillars[i].scale.y = high
		_pillars[i].position.y = high * 0.5
		_balls[i].position.y = high + BALL + _ball_at[i]
