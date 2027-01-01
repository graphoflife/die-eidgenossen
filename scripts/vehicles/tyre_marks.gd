class_name TyreMarks
extends Node3D
## Black lines behind the rear wheels in a slide, and dust. The lines are one
## band of pieces that are used again and again.

const PIECES: int = 420
const STEP: float = 0.30
const WIDE: float = 0.15

var _car: Car
var _lines := MultiMeshInstance3D.new()
var _next: int = 0
var _last: Array[Vector3] = [Vector3.INF, Vector3.INF]
var _dust := GPUParticles3D.new()
var _burst := GPUParticles3D.new()


func _init(car: Car) -> void:
	_car = car


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	var piece := PlaneMesh.new()
	piece.size = Vector2(WIDE, 1.0)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.04, 0.04, 0.045, 0.62)
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.roughness = 1.0
	piece.material = paint
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = piece
	many.instance_count = PIECES
	for i: int in PIECES:
		many.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3.DOWN * 100.0))
	_lines.multimesh = many
	_lines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lines.custom_aabb = AABB(Vector3.ONE * -4000.0, Vector3.ONE * 8000.0)
	Smooth.off(_lines)
	add_child(_lines)
	_set_up(_dust, 60, 0.9, false)
	_set_up(_burst, 26, 0.8, true)


func dust(strength: float) -> void:
	_burst.global_position = _car.global_position + Vector3.UP * 0.1
	Smooth.jump(_burst)
	_burst.amount_ratio = clampf(strength, 0.2, 1.0)
	_burst.restart()


## Zero has moved, see WorldStream: the lines stay on the road.
func land_changed(by: Vector3) -> void:
	for i: int in PIECES:
		var piece: Transform3D = _lines.multimesh.get_instance_transform(i)
		piece.origin += by
		_lines.multimesh.set_instance_transform(i, piece)
	_last = [Vector3.INF, Vector3.INF]


func _physics_process(_delta: float) -> void:
	var skids: bool = not _car.flying and (absf(_car.drifts) > 2.2 or _car.brake > 0.5 and _car.speed > 5.0)
	_dust.emitting = skids and absf(_car.speed) > 4.0
	_dust.global_position = _car.global_transform * Vector3(0, 0.1, 1.2)
	for i: int in 2:
		var at: Vector3 = _car.global_transform * (_car.body.wheels[2 + i] * Vector3(1, 0, 1)) + Vector3.UP * 0.014
		if not skids:
			_last[i] = Vector3.INF
		elif _last[i] == Vector3.INF:
			_last[i] = at
		elif at.distance_to(_last[i]) > STEP:
			_draw(_last[i], at)
			_last[i] = at


func _draw(from: Vector3, to: Vector3) -> void:
	var way: Vector3 = to - from
	if way.length() < 4.0:
		var turned := Basis.looking_at(way.normalized(), _car.global_basis.y)
		_lines.multimesh.set_instance_transform(_next, Transform3D(turned.scaled_local(Vector3(1, 1, way.length())), (from + to) * 0.5))
		_next = (_next + 1) % PIECES


func _set_up(cloud: GPUParticles3D, count: int, life: float, once: bool) -> void:
	var sheet := QuadMesh.new()
	sheet.size = Vector2(0.7, 0.7)
	var paint := StandardMaterial3D.new()
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	paint.billboard_keep_scale = true
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.albedo_texture = SkiEffects._round()
	paint.albedo_color = Color(0.80, 0.79, 0.77, 0.20)
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	sheet.material = paint
	cloud.draw_pass_1 = sheet
	cloud.amount = count
	cloud.lifetime = life
	cloud.one_shot = once
	cloud.explosiveness = 0.9 if once else 0.0
	cloud.emitting = false
	cloud.local_coords = false
	cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var way := ParticleProcessMaterial.new()
	way.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	way.emission_box_extents = Vector3(0.8, 0.05, 0.5 if not once else 1.6)
	way.direction = Vector3.UP
	way.spread = 70.0
	way.initial_velocity_min = 0.4
	way.initial_velocity_max = 1.6
	way.gravity = Vector3(0, 0.5, 0)
	way.scale_min = 0.6
	way.scale_max = 1.7
	var fades := Gradient.new()
	fades.set_color(0, Color(1, 1, 1, 1))
	fades.set_color(1, Color(1, 1, 1, 0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fades
	way.color_ramp = ramp
	paint.vertex_color_use_as_albedo = true
	cloud.process_material = way
	add_child(cloud)
