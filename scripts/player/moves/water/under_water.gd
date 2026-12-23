class_name UnderWater
extends MeshInstance3D
## Shows and dulls the world whenever the camera is below a water surface, in
## any place. Lives beside the camera; knows nothing about diving.

@export var muffled_hz: float = 620.0

## Is the eye under water?
var under: bool = false

var _material := ShaderMaterial.new()
var _dull := AudioEffectLowPassFilter.new()
var _hum: AudioStreamPlayer
var _grains := GPUParticles3D.new()


func _ready() -> void:
	top_level = true
	var sheet := QuadMesh.new()
	sheet.size = Vector2(2, 2)
	mesh = sheet
	extra_cull_margin = 16000.0
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_material.shader = preload("res://shaders/under_water.gdshader")
	# After water, rain, haze and everything else that can be seen through.
	_material.render_priority = 100
	for id: StringName in [&"wave_tex", &"small_wave_tex"]:
		_material.set_shader_parameter(id, WaterMaterial.WAVES)
	_material.set_shader_parameter(&"mark_tex", WaterMaterial.MARKS)
	material_override = _material
	visible = false
	_dull.cutoff_hz = muffled_hz
	_hum = AudioStreamPlayer.new()
	_hum.stream = Sounds.load_sound(&"under_water", true)
	_hum.volume_db = -60.0
	add_child(_hum)
	_make_grains()


func _exit_tree() -> void:
	_muffle(false)


func _process(delta: float) -> void:
	var eye: Camera3D = get_viewport().get_camera_3d()
	if eye == null:
		return
	var at: Vector3 = eye.global_position
	var shape: TerrainShape = TerrainShape.shared()
	var level: float = shape.water_level_at(at.x, at.z)
	var wet: bool = level > shape.height_at(at.x, at.z) and absf(at.x) < TerrainShape.HALF and absf(at.z) < TerrainShape.HALF
	visible = wet and at.y < level + 0.12
	var below: bool = wet and at.y < level - 0.03
	if below != under:
		under = below
		_muffle(under)
		_grains.emitting = under
	_grains.visible = under
	if visible:
		_grains.global_position = at - eye.global_basis.z * 3.0
		_material.set_shader_parameter(&"level", level)
		_material.set_shader_parameter(&"sun", _sunlight())
	_hum.volume_db = lerpf(_hum.volume_db, -7.0 if under else -60.0, 1.0 - exp(-4.0 * delta))
	if under and not _hum.playing:
		_hum.play()
	elif not under and _hum.volume_db < -50.0:
		_hum.stop()


func _sunlight() -> float:
	return clampf(1.0 - Weather.current.cloud_cover, 0.0, 1.0) * smoothstep(0.02, 0.35, DayClock.sun_height())


func _muffle(on: bool) -> void:
	for i: int in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, i) == _dull:
			AudioServer.remove_bus_effect(0, i)
			break
	if on:
		AudioServer.add_bus_effect(0, _dull, 0)


## Fine dirt that drifts in front of the eye and gives the water depth.
func _make_grains() -> void:
	var dot := QuadMesh.new()
	dot.size = Vector2(0.012, 0.012)
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.albedo_texture = SkiEffects._round()
	paint.albedo_color = Color(0.42, 0.68, 0.60, 0.42)
	paint.render_priority = 105
	dot.material = paint
	_grains.draw_pass_1 = dot
	_grains.amount = 170
	_grains.lifetime = 7.0
	_grains.emitting = false
	_grains.local_coords = false
	_grains.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var way := ParticleProcessMaterial.new()
	way.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	way.emission_box_extents = Vector3(4.5, 2.5, 4.5)
	way.gravity = Vector3.ZERO
	way.initial_velocity_max = 0.05
	way.direction = Vector3(1, -0.4, 0.3)
	way.spread = 90.0
	way.scale_min = 0.4
	way.scale_max = 1.7
	_grains.process_material = way
	add_child(_grains)
