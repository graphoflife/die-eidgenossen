class_name HearthFire
extends Node3D
## Open fire: flames, embers, flickering light with shadows, and crackling.

const GROUP: StringName = &"fires"

@export var light_energy: float = 2.5
@export var light_range: float = 7.0
@export var flame_size := Vector2(0.75, 0.85)
## A forge burns coal: no logs, and no plate of embers below them.
@export var on_logs: bool = true
@export var light_color := Color(1.0, 0.80, 0.58)

## How far the light moves, so that shadows dance on the walls.
var sway: float = 1.0

var _light := OmniLight3D.new()
var _next_move: float = 0.0
var _seconds: float = 0.0


func _ready() -> void:
	add_to_group(GROUP)
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/fire.gdshader")
	material.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	for i: int in 3:
		var flame := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = flame_size * (1.0 - 0.13 * i)
		quad.center_offset = Vector3(0, quad.size.y * 0.5, 0)
		flame.mesh = quad
		flame.material_override = material
		flame.rotation.y = PI * i / 3.0
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(flame)
	if on_logs:
		_build_logs()
	_light.light_color = light_color
	_light.omni_range = light_range
	_light.omni_attenuation = 1.35
	_light.shadow_enabled = true
	# The cheaper mode bends large walls and lets light leak through them.
	_light.omni_shadow_mode = OmniLight3D.SHADOW_CUBE
	_light.shadow_bias = 0.05
	_light.light_volumetric_fog_energy = 0.6
	_light.distance_fade_enabled = true
	# Without its shadow the light would shine through walls, so both end together.
	_light.distance_fade_begin = 32.0
	_light.distance_fade_shadow = 42.0
	_light.distance_fade_length = 9.0
	add_child(_light)
	var sound: AudioStreamPlayer3D = Sounds.player_3d(self, &"fire", -3.0, 2.6, Sounds.INSIDE, true)
	sound.max_distance = 16.0
	sound.play(randf() * sound.stream.get_length())


func _process(delta: float) -> void:
	_seconds += delta
	var flicker: float = 1.0 + 0.11 * sin(_seconds * 8.1) + 0.08 * sin(_seconds * 13.7 + 1.0) + 0.09 * sin(_seconds * 3.3 + 2.0)
	_light.light_energy = light_energy * flicker
	# Every move draws all shadows of the room anew, so not in every frame.
	if _seconds < _next_move:
		return
	_next_move = _seconds + 0.1
	_light.position = Vector3(0.05 * sway * sin(_seconds * 5.1), 0.62 + 0.05 * sway * sin(_seconds * 7.7), 0.05 * sway * cos(_seconds * 4.3))


func _build_logs() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var sketch := MeshSketch.new()
	for i: int in 5:
		var angle: float = TAU * i / 5.0 + rng.randf_range(-0.3, 0.3)
		var out := Vector3(cos(angle), 0, sin(angle))
		sketch.cut_log(out * 0.42 + Vector3.UP * 0.05, out * -0.12 + Vector3.UP * 0.17, 0.06, Color(0.03, 0.02, 0.015, 0), Color(0.09, 0.05, 0.03, 0))
	BuildingParts.add_mesh(self, sketch)
	var embers := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.24
	disc.bottom_radius = 0.34
	disc.height = 0.06
	disc.radial_segments = 9
	embers.mesh = disc
	embers.position.y = 0.03
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(0.05, 0.02, 0.01)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.24, 0.05)
	glow.emission_energy_multiplier = 1.6
	embers.material_override = glow
	embers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(embers)
