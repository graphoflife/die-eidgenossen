class_name Candle
extends Node3D
## A stump of candle that burns, with a little light. The foot is the origin.

@export var strength: float = 1.0
@export var reach: float = 4.0

const TALLOW := Color(0.62, 0.55, 0.40)
const HIGH: float = 0.09

var _flame := MeshInstance3D.new()
var _light := OmniLight3D.new()
var _clock: float = randf() * 10.0
var _unrest: float = 0.0


func _ready() -> void:
	var sketch := MeshSketch.new()
	sketch.stick(Vector3.ZERO, Vector3.UP * HIGH, 0.021, 0.018, 8, TALLOW, true)
	# The flame shines through the tallow.
	var tallow := StandardMaterial3D.new()
	tallow.albedo_color = TALLOW
	tallow.emission_enabled = true
	tallow.emission = Color(0.50, 0.30, 0.12)
	BuildingParts.add_mesh(self, sketch).material_override = tallow
	var drop := SphereMesh.new()
	drop.radius = 0.014
	drop.height = 0.062
	drop.radial_segments = 8
	drop.rings = 4
	_flame.mesh = drop
	_flame.position.y = HIGH + 0.032
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(1.0, 0.80, 0.44) * 1.6
	_flame.material_override = glow
	_flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_flame)
	var gleam := FarGlow.new()
	gleam.position.y = _flame.position.y
	gleam.least = 0.7
	gleam.near_strength = 1.3
	add_child(gleam)
	# A little before it, so that whoever holds it is not in the shade.
	_light.position = Vector3(0, HIGH + 0.08, -0.16)
	_light.light_color = Color(1.0, 0.70, 0.40)
	_light.omni_range = reach
	_light.light_volumetric_fog_energy = 0.0
	_light.add_to_group(CaveGloom.LAMPS)
	add_child(_light)


## A breath, or a blow through the ground.
func shake() -> void:
	_unrest = 1.0


func _process(delta: float) -> void:
	_clock += delta
	_unrest = maxf(_unrest - delta * 1.6, 0.0)
	var flicker: float = 1.0 + 0.06 * sin(_clock * 11.0) + 0.04 * sin(_clock * 23.0) - 0.6 * _unrest * (0.5 + 0.5 * sin(_clock * 41.0))
	_light.light_energy = strength * flicker
	_flame.scale = Vector3(1.0, flicker, 1.0)
	_flame.rotation.z = 0.5 * _unrest * sin(_clock * 29.0)
