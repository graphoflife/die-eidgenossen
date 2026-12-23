extends Node3D
## The night of 18 August 1993: flames, smoke, sparks and their light along the
## burning part of the chapel bridge. How it began is not known and not shown.

@export var flames: int = 150
@export var flame_high := Vector2(1.6, 5.2)
@export var plumes: int = 13
@export var lamps: int = 9
@export var lamp_energy: float = 9.0
@export var lamp_range: float = 34.0
@export var sparks: int = 420

## Set by the bridge: its course and the burning part of it.
var line := PackedVector2Array()
var share := Vector2(0.0, 1.0)

var _rng := RandomNumberGenerator.new()
var _deck: float = 0.0
var _lights: Array[OmniLight3D] = []
var _time: float = 0.0


func _ready() -> void:
	_rng.seed = 1993
	_deck = TerrainShape.shared().water_line() + 2.6
	_add_flames()
	for i: int in plumes:
		_add_smoke(_at((i + 0.5) / plumes))
	for i: int in lamps:
		var lamp := OmniLight3D.new()
		lamp.light_color = Color(1.0, 0.50, 0.17)
		lamp.omni_range = lamp_range
		lamp.omni_attenuation = 1.2
		lamp.position = _at((i + 0.5) / lamps) + Vector3.UP * 3.4
		add_child(lamp)
		_lights.append(lamp)
	for i: int in 5:
		_add_sparks(_at((i + 0.5) / 5.0))
		var sound: AudioStreamPlayer3D = Sounds.player_3d(self, &"fire", 6.0, 14.0, Sounds.INSIDE, true)
		sound.max_distance = 160.0
		sound.position = _at((i + 0.5) / 5.0)
		sound.play(_rng.randf() * sound.stream.get_length())


## A point on the deck; t = share of the burning part.
func _at(t: float) -> Vector3:
	var whole: float = 0.0
	for i: int in line.size() - 1:
		whole += line[i].distance_to(line[i + 1])
	var left: float = lerpf(share.x, share.y, t) * whole
	for i: int in line.size() - 1:
		var long: float = line[i].distance_to(line[i + 1])
		if left <= long or i == line.size() - 2:
			var spot: Vector2 = line[i].lerp(line[i + 1], left / long)
			return Vector3(spot.x, _deck, spot.y)
		left -= long
	return Vector3.ZERO


func _add_flames() -> void:
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/big_fire.gdshader")
	material.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	var quad := QuadMesh.new()
	quad.center_offset = Vector3(0, 0.5, 0)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = quad
	many.instance_count = flames
	for i: int in flames:
		var at: Vector3 = _at((i + _rng.randf()) / flames)
		# Most burn on the roof, some below on deck and beams.
		var low: bool = _rng.randf() < 0.35
		at += Vector3(_rng.randf_range(-1.6, 1.6), -0.3 if low else _rng.randf_range(1.6, 3.2), _rng.randf_range(-1.6, 1.6))
		var high: float = _rng.randf_range(flame_high.x, flame_high.y) * (0.6 if low else 1.0)
		many.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(high * _rng.randf_range(0.55, 0.8), high, 1.0)), at))
		many.set_instance_custom_data(i, Color(_rng.randf(), _rng.randf(), 0.0, 0.0))
	var fire := MultiMeshInstance3D.new()
	fire.multimesh = many
	fire.material_override = material
	fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fire.extra_cull_margin = 8.0
	add_child(fire)


func _add_smoke(at: Vector3) -> void:
	var smoke := RoofSmoke.new()
	smoke.position = at + Vector3.UP * 4.0
	add_child(smoke)
	smoke.custom_aabb = AABB(Vector3(-150, -5, -150), Vector3(300, 130, 300))
	smoke.visibility_range_end = 0.0
	var paint := smoke.material_override as ShaderMaterial
	paint.set_shader_parameter(&"life_seconds", 17.0)
	paint.set_shader_parameter(&"rise", 52.0)
	paint.set_shader_parameter(&"strength", 0.62)
	paint.set_shader_parameter(&"broad", 5.0)
	paint.set_shader_parameter(&"lit_from_below", Color(0.62, 0.17, 0.035))


func _add_sparks(at: Vector3) -> void:
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(13, 1.0, 13)
	process.direction = Vector3.UP
	process.spread = 22.0
	process.initial_velocity_min = 3.0
	process.initial_velocity_max = 8.0
	process.gravity = Vector3(Weather.wind.x * 0.5, 0.6, Weather.wind.y * 0.5)
	process.turbulence_enabled = true
	process.turbulence_noise_strength = 2.5
	process.turbulence_noise_scale = 3.0
	var fade := Gradient.new()
	fade.set_color(0, Color(1.0, 0.62, 0.22, 1.0))
	fade.set_color(1, Color(1.0, 0.18, 0.04, 0.0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	process.color_ramp = ramp
	var spark := QuadMesh.new()
	spark.size = Vector2(0.07, 0.07)
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	paint.vertex_color_use_as_albedo = true
	paint.albedo_color = Color(4.0, 4.0, 4.0)
	spark.material = paint
	var cloud := GPUParticles3D.new()
	cloud.draw_pass_1 = spark
	cloud.process_material = process
	cloud.amount = floori(sparks / 5.0)
	cloud.lifetime = 4.5
	cloud.preprocess = 4.0
	cloud.visibility_aabb = AABB(Vector3(-40, -5, -40), Vector3(80, 60, 80))
	cloud.position = at + Vector3.UP * 3.0
	add_child(cloud)


func _process(delta: float) -> void:
	_time += delta
	for i: int in _lights.size():
		_lights[i].light_energy = lamp_energy * (1.0 + 0.14 * sin(_time * 7.3 + i * 2.1) + 0.10 * sin(_time * 12.9 + i) + 0.12 * sin(_time * 2.7 + i * 0.7))
