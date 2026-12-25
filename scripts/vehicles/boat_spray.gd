class_name BoatSpray
extends Node3D
## Water that flies: two sheets beside the bow, a high fan on the outside of a
## slide, and a burst when the hull comes down.

var _boat: MotorBoat
## Left, right.
var _bow: Array[GPUParticles3D] = []
var _fan: Array[GPUParticles3D] = []
var _burst: GPUParticles3D
var _sheets: Array[ShaderMaterial] = []
var _shown: Array[float] = [0.0, 0.0]
var _seconds: float = 0.0


func _init(boat: MotorBoat) -> void:
	_boat = boat


func _ready() -> void:
	for side: float in [-1.0, 1.0]:
		_bow.append(_cloud(220, 0.65, Vector3(side * 0.95, 0.15, -0.4), Vector3(side, 0.75, -0.1), 5.0, 20.0, 0.15, false, Vector3(0.1, 0.03, 0.7)))
		_fan.append(_cloud(420, 1.0, Vector3(side * 1.0, 0.15, 0.8), Vector3(side, 0.95, 0.2), 9.5, 24.0, 0.24, false, Vector3(0.1, 0.03, 1.2)))
	_burst = _cloud(420, 1.0, Vector3(0, 0.05, -0.4), Vector3.UP, 7.5, 70.0, 0.26, true, Vector3(0.9, 0.05, 2.0))
	for side: float in [-1.0, 1.0]:
		_sheets.append(_sheet(side))


func splash(strength: float) -> void:
	_burst.amount_ratio = clampf(strength, 0.25, 1.0)
	_burst.restart()


func _process(delta: float) -> void:
	_seconds = fmod(_seconds + delta, 600.0)
	var fast: float = smoothstep(5.0, 16.0, absf(_boat.speed)) if not _boat.flying and _boat.is_wet() else 0.0
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		_run(_bow[i], fast)
		# The hull pushes the water to where it slips.
		var out: float = smoothstep(2.0, 8.0, _boat.drifts * side)
		_run(_fan[i], out if fast > 0.05 else 0.0)
		var leans: float = smoothstep(0.05, 0.3, -_boat.leaning() * side)
		_shown[i] = lerpf(_shown[i], fast * (0.55 + 0.35 * leans) + out * fast * 0.9, 1.0 - exp(-(7.0 if fast > 0.0 else 12.0) * delta))
		_sheets[i].set_shader_parameter(&"strength", _shown[i])
		_sheets[i].set_shader_parameter(&"seconds", _seconds)


## A flat net along the side of the hull; the shader throws it up.
func _sheet(side: float) -> ShaderMaterial:
	const LONG: int = 28
	const OUT: int = 8
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k: int in LONG + 1:
		var back: float = float(k) / LONG
		var z: float = lerpf(-1.75, 2.9, back)
		var x: float = lerpf(0.42, 0.86, smoothstep(0.0, 0.3, back)) - 0.08 * smoothstep(0.6, 1.0, back)
		for n: int in OUT + 1:
			tool.set_uv(Vector2(back, float(n) / OUT))
			tool.add_vertex(Vector3(side * x, 0.02, z))
	for k: int in LONG:
		for n: int in OUT:
			var a: int = k * (OUT + 1) + n
			for corner: int in [a, a + 1, a + OUT + 2, a, a + OUT + 2, a + OUT + 1]:
				tool.add_index(corner)
	var made := MeshInstance3D.new()
	made.mesh = tool.commit()
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	made.custom_aabb = AABB(Vector3(-5, -1, -4), Vector3(10, 4, 10))
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/spray_sheet.gdshader")
	paint.render_priority = 2
	paint.set_shader_parameter(&"side", side)
	made.material_override = paint
	add_child(made)
	return paint


static func _run(cloud: GPUParticles3D, share: float) -> void:
	cloud.emitting = share > 0.06
	cloud.amount_ratio = clampf(share, 0.1, 1.0)


func _cloud(count: int, life: float, at: Vector3, way: Vector3, pace: float, spread: float, size: float, once: bool, room: Vector3) -> GPUParticles3D:
	var cloud := GPUParticles3D.new()
	var sheet := QuadMesh.new()
	sheet.size = Vector2(size, size)
	var paint := StandardMaterial3D.new()
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	paint.billboard_keep_scale = true
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.albedo_texture = SkiEffects._round()
	paint.albedo_color = Color(0.93, 0.97, 1.0, 0.55)
	paint.vertex_color_use_as_albedo = true
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	paint.render_priority = 2
	sheet.material = paint
	cloud.draw_pass_1 = sheet
	cloud.amount = count
	cloud.lifetime = life
	cloud.one_shot = once
	cloud.explosiveness = 0.92 if once else 0.0
	cloud.emitting = false
	cloud.local_coords = false
	cloud.position = at
	cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cloud.visibility_aabb = AABB(Vector3(-9, -3, -9), Vector3(18, 9, 24))
	var how := ParticleProcessMaterial.new()
	how.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	how.emission_box_extents = room
	how.direction = way.normalized()
	how.spread = spread
	how.initial_velocity_min = pace * 0.55
	how.initial_velocity_max = pace
	how.inherit_velocity_ratio = 0.35
	how.gravity = Vector3(0, -9.8, 0)
	how.scale_min = 0.5
	how.scale_max = 1.9
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.9))
	fade.set_color(1, Color(1, 1, 1, 0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	how.color_ramp = ramp
	cloud.process_material = how
	add_child(cloud)
	return cloud
