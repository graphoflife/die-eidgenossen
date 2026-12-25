class_name WindowGlow
extends Node3D
## Warm evening light behind a closed window. Local +z looks out of the house.

## All that carry real lights.
const GROUP: StringName = &"window_glow"
const LIGHT := Color(1.0, 0.56, 0.22)

var size := Vector2(0.7, 0.55)
var lit_from: float = 18.2
var lit_until: float = 22.0
## Only one window per house carries real lights.
var casts_light: bool = true
## Real holes in the wall need no glowing pane.
var has_pane: bool = true
var energy: float = 2.6

var _pane := StandardMaterial3D.new()
var _lamp: OmniLight3D
var _spill: SpotLight3D
var _phase: float = randf() * 50.0


func _ready() -> void:
	_pane.albedo_color = Color(0.03, 0.025, 0.02)
	_pane.emission_enabled = true
	_pane.emission = LIGHT
	var pane := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = size
	pane.mesh = quad
	pane.material_override = _pane
	pane.visible = has_pane
	add_child(pane)
	if not casts_light:
		return
	add_to_group(GROUP)
	_lamp = OmniLight3D.new()
	_lamp.omni_range = 6.0
	_lamp.position = Vector3(0, 0.1, 0.8)
	_spill = SpotLight3D.new()
	_spill.spot_range = 14.0
	_spill.spot_angle = 48.0
	_spill.position = Vector3(0, 0.3, 0.1)
	_spill.rotation_degrees = Vector3(-22, 180, 0)
	for light: Light3D in [_lamp, _spill]:
		light.light_color = LIGHT
		light.light_volumetric_fog_energy = 1.6
		light.distance_fade_enabled = true
		light.distance_fade_begin = 90.0
		light.distance_fade_length = 40.0
		add_child(light)


func _process(_delta: float) -> void:
	var hour: float = DayClock.april_hour()
	var lit: float
	if lit_from < lit_until:
		lit = smoothstep(lit_from, lit_from + 0.25, hour) * (1.0 - smoothstep(lit_until, lit_until + 0.1, hour))
	else:
		lit = maxf(smoothstep(lit_from, lit_from + 0.25, hour), 1.0 - smoothstep(lit_until, lit_until + 0.1, hour))
	var seconds: float = Time.get_ticks_msec() / 1000.0 + _phase
	lit *= 1.0 + 0.06 * sin(seconds * 7.3) + 0.05 * sin(seconds * 12.7 + 1.0) + 0.05 * sin(seconds * 3.1)
	_pane.emission_energy_multiplier = 2.4 * lit
	if casts_light:
		_lamp.light_energy = energy * 0.8 * lit
		_spill.light_energy = energy * 2.4 * lit
		_lamp.visible = lit > 0.0
		_spill.visible = lit > 0.0
