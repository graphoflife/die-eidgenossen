class_name RanftLamp
extends Node3D
## A small clay or iron lamp with a tallow flame. That a light burned here at
## night is guessed.

const LIGHT := Color(1.0, 0.60, 0.27)

var reach: float = 4.0
var energy: float = 1.5
## Hangs so far below the ceiling on a cord; 0 = it stands.
var hangs: float = 0.0
## Only the flame, on a candle that somebody else has made; no shadow of its own.
var is_candle: bool = false
## Burns between these hours; the first is later than the second.
var from_hour: float = 17.6
var until_hour: float = 7.2

var _light := OmniLight3D.new()
var _flame := MeshInstance3D.new()
var _phase: float = randf() * 40.0


func _ready() -> void:
	var sketch := MeshSketch.new()
	sketch.stick(Vector3(0, -0.05, 0), Vector3.ZERO, 0.035, 0.06, 9, Color(0.10, 0.055, 0.035, 1.0), true)
	if hangs > 0.0:
		sketch.stick(Vector3(0, 0.0, 0), Vector3(0, hangs, 0), 0.006, 0.006, 4, BuildingParts.DARK)
	if not is_candle:
		BuildingParts.add_mesh(self, sketch).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shape := SphereMesh.new()
	shape.radius = 0.014
	shape.height = 0.062
	shape.radial_segments = 8
	shape.rings = 4
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(1.0, 0.78, 0.42)
	material.emission_enabled = true
	material.emission = LIGHT
	material.emission_energy_multiplier = 5.0
	_flame.mesh = shape
	_flame.material_override = material
	_flame.position.y = 0.035
	_flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_flame)
	_light.light_color = LIGHT
	_light.omni_range = reach
	_light.position.y = 0.10
	_light.shadow_enabled = not is_candle
	_light.omni_shadow_mode = OmniLight3D.SHADOW_CUBE
	_light.shadow_bias = 0.04
	_light.distance_fade_enabled = true
	# Light and shadow end together, or it would shine through the logs.
	_light.distance_fade_begin = 32.0
	_light.distance_fade_shadow = 42.0
	_light.distance_fade_length = 9.0
	add_child(_light)


func _process(_delta: float) -> void:
	var hour: float = DayClock.april_hour()
	var burns: bool = hour > from_hour or hour < until_hour
	_light.visible = burns
	_flame.visible = burns
	if burns:
		var seconds: float = Time.get_ticks_msec() * 0.001 + _phase
		_light.light_energy = energy * (1.0 + 0.07 * sin(seconds * 6.7) + 0.05 * sin(seconds * 11.9 + 1.0))
