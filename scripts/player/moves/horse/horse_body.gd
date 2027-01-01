class_name HorseBody
extends Node3D
## Shows a horse: moves legs, back, neck and ears of the model and knows where
## saddle and bit are at any moment. Origin = on the ground under its middle.

## Middle of the seat, tread of the right stirrup, ring of the bit on the right:
## metres, on the standing horse. HorsePlan draws them there.
const SEAT := Vector3(0.0, 1.475, -0.085)
const STIRRUP := Vector3(0.355, 0.840, -0.200)
const BIT := Vector3(0.062, 1.405, -1.230)
const REIN := Color(0.060, 0.030, 0.016)

var gait := HorseGait.new()
## Part of the stride, 0-1.
var phase: float = 0.0
## Head: down (radians) and to the left; how high the front rises; 0-1 in the air.
var nod: float = 0.0
var look: float = 0.0
var rear: float = 0.0
var tucked: float = 0.0
## 0-1 moving legs.
var going: float = 0.0
## Out of breath, 0-1.
var blown: float = 0.0

signal hoof_down(which: int)

var _model: AnimalModel = AnimalModel.open(&"horse")
var _paint := ShaderMaterial.new()
var _show := MultiMeshInstance3D.new()
var _lean: float = 0.0
var _sink: float = 0.0
var _nod: float = 0.0
var _look: float = 0.0
## What the shader shows, in this physics step and the one before: stride, on the ground, nod, look; going, 0, lean, sink.
var _shows: Array[Color] = [Color(0, 1, 0, 0), Color(0, 0, 0, 0)]
var _showed: Array[Color] = [Color(0, 1, 0, 0), Color(0, 0, 0, 0)]
var _down: Array[bool] = [true, true, true, true]


func _ready() -> void:
	_paint.shader = preload("res://shaders/animal.gdshader")
	_paint.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	for key: StringName in _model.rig:
		if not key in AnimalModel.NOT_FOR_THE_SHADER:
			_paint.set_shader_parameter(key, _model.rig[key])
	var one := MultiMesh.new()
	one.transform_format = MultiMesh.TRANSFORM_3D
	one.use_custom_data = true
	one.use_colors = true
	one.mesh = _model.near
	one.instance_count = 1
	one.set_instance_transform(0, Transform3D.IDENTITY)
	_show.multimesh = one
	_show.material_override = _paint
	_show.custom_aabb = AABB(Vector3(-1.2, -0.5, -2.2), Vector3(2.4, 3.2, 4.2))
	# Its limbs are moved in _process(), it is only carried along.
	Smooth.off(_show)
	add_child(_show)
	advance(0.016, 0.0, 0.0)
	# Once now: where nothing moves, as in the collection, it has to stand rightly too.
	_process(0.0)


## Radians the head goes down until the mouth is in the grass.
func graze_nod() -> float:
	return (_model.rig[&"reach_down"] as Vector3).x


func advance(delta: float, speed: float, turning: float) -> void:
	gait.advance(delta, absf(speed), turning)
	phase = fposmod(phase + speed * delta / maxf(gait.stride, 0.4), 1.0)
	going = lerpf(going, smoothstep(0.05, 0.45, maxf(absf(speed), absf(turning) * 0.7)), 1.0 - exp(-7.0 * delta))
	if absf(speed) < 0.25 and absf(turning) > 0.2:
		phase = fposmod(phase + absf(turning) * delta * 0.55, 1.0)
	var beat: float = phase * TAU
	var works: float = going * (1.0 - tucked)
	var bobs: float = HorseGait.BOBS[gait.kind]
	# In canter the front rises after the last forefoot has left the ground.
	_lean = lerpf(_lean, gait.rock * works * sin(beat + 0.9) + rear, 1.0 - exp(-14.0 * delta))
	_sink = lerpf(_sink, gait.bob * works * (0.5 + 0.5 * cos(beat * bobs - 0.6)), 1.0 - exp(-18.0 * delta))
	_nod = lerpf(_nod, nod + gait.nod * works * sin(beat * (2.0 if gait.kind == HorseGait.Kind.WALK else 1.0) - 0.5), 1.0 - exp(-6.0 * delta))
	_look = lerpf(_look, look, 1.0 - exp(-4.0 * delta))
	_paint.set_shader_parameter(&"stride_walk", gait.stride)
	_paint.set_shader_parameter(&"stance_walk", gait.stance)
	_paint.set_shader_parameter(&"order_walk", gait.order)
	_paint.set_shader_parameter(&"step_high", gait.high)
	_paint.set_shader_parameter(&"breaths", 0.25)
	_paint.set_shader_parameter(&"breath", lerpf(0.005, 0.016, blown))
	_paint.set_shader_parameter(&"tail_raised", 0.15 + 0.45 * smoothstep(3.0, 9.0, absf(speed)))
	_showed = _shows
	_shows = [Color(phase, 1.0 - tucked, _nod, _look), Color(going, 0.0, _lean, _sink)]
	_listen()


## Between two physics steps, as Smooth draws the horse itself.
func _process(_delta: float) -> void:
	var share: float = Engine.get_physics_interpolation_fraction()
	var before: Color = _showed[0]
	# The end of a stride is the beginning of the next.
	if _shows[0].r - before.r < -0.5:
		before.r -= 1.0
	elif _shows[0].r - before.r > 0.5:
		before.r += 1.0
	var now: Color = before.lerp(_shows[0], share)
	now.r = fposmod(now.r, 1.0)
	_show.multimesh.set_instance_custom_data(0, now)
	_show.multimesh.set_instance_color(0, _showed[1].lerp(_shows[1], share))


func _listen() -> void:
	for i: int in 4:
		var down: bool = fposmod(phase + gait.order[i], 1.0) < gait.stance
		if down and not _down[i] and going > 0.3 and tucked < 0.2:
			hoof_down.emit(i)
		_down[i] = down


## Turn and place of the back against the standing horse.
func back() -> Transform3D:
	var pivot := Vector3(0, (_model.rig[&"hip_pivot"] as Vector2).x, (_model.rig[&"hip_pivot"] as Vector2).y)
	var turned := Basis(Vector3.RIGHT, _lean)
	return Transform3D(turned, pivot - turned * pivot - Vector3(0, _sink, 0))


## A point on the head of the standing horse, where it is now. The same sum as in animal.gdshader.
func on_head(at: Vector3) -> Vector3:
	var bends: float = _model.rig[&"neck_bends"]
	var skull := Vector3(0, (_model.rig[&"skull_joint"] as Vector2).x, (_model.rig[&"skull_joint"] as Vector2).y)
	var neck := Vector3(0, (_model.rig[&"neck_joint"] as Vector2).x, (_model.rig[&"neck_joint"] as Vector2).y)
	at = Basis(Vector3.UP, _look * 0.72) * (Basis(Vector3.RIGHT, -_lean - _nod * (1.0 - bends)) * (at - skull)) + skull
	at.z -= (_model.rig.get(&"neck_stretch", 0.0) as float) * clampf(_nod, 0.0, 1.0)
	at = Basis(Vector3.UP, _look * 0.28) * (Basis(Vector3.RIGHT, -_nod * bends) * (at - neck)) + neck
	return back() * at
