class_name HearthFire
extends Node3D
## Open fire: flames, embers, a softly living light with calm shadows, and crackling.

const GROUP: StringName = &"fires"

@export var light_energy: float = 2.5
@export var light_range: float = 7.0
@export var flame_size := Vector2(0.75, 0.85)
## A forge burns coal: no logs, and no plate of embers below them.
@export var on_logs: bool = true
@export var light_color := Color(1.0, 0.80, 0.58)

## How much the light swells and sinks, a share of its strength.
@export var flicker: float = 0.13

## From so far away the light fades out at night, over `fades_over`; its shadow goes last. Metres.
@export var seen_from: float = 32.0
@export var fades_over: float = 9.0
## By day nobody sees from outside that a hearth lights its room: there it fades at this share of the distance. Its
## shadows are drawn to all six sides, again in each picture as long as somebody walks past.
@export var seen_by_day: float = 0.5
## Height of the sun between which night becomes day for it, degrees.
@export var day_begins := Vector2(2.0, 14.0)

var _light := OmniLight3D.new()
var _seconds: float = randf() * 40.0
var _next_look: float = 0.0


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
	_set_reach()
	# It stands still for good: see FireFlicker.
	_light.position.y = 0.62
	add_child(_light)
	var sound: AudioStreamPlayer3D = Sounds.player_3d(self, &"fire", -3.0, 2.6, Sounds.INSIDE, true)
	sound.max_distance = 16.0
	sound.play(randf() * sound.stream.get_length())


func _set_reach() -> void:
	var share: float = lerpf(1.0, seen_by_day, smoothstep(day_begins.x, day_begins.y, DayClock.sun_height()))
	_light.distance_fade_begin = seen_from * share
	_light.distance_fade_length = fades_over * share
	_light.distance_fade_shadow = (seen_from + fades_over + 1.0) * share


func _process(delta: float) -> void:
	_seconds += delta
	_next_look -= delta
	if _next_look <= 0.0:
		_next_look = 1.0
		_set_reach()
	var bright: float = FireFlicker.brightness(_seconds, flicker)
	_light.light_energy = light_energy * bright
	_light.light_color = FireFlicker.color(light_color, bright)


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
