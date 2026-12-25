class_name TitleLight
extends Node3D
## What the real morning lacks for a portrait: the glow of the sky on the three
## men. Sky, clouds, land and haze are those of the game, see SkyController; the
## ridge still hides the sun from the meadow, but not its light in the clouds.

@export var saturation: float = 1.08
## Times the brightness of the game: a cheerful picture.
@export var brighter: float = 1.18
## The clouds stay red and gold this long after sunrise: they burn as if the sun
## stood no higher than this, degrees.
@export var burns_up_to: float = -3.0
## Blue haze of the morning over the lake and the hills behind it: colour,
## thickness per metre, and up to which height.
@export var haze_color := Color(0.50, 0.68, 1.0)
@export var haze_thick: float = 0.00011
@export var haze_top: float = 90.0
## Gold on the horizon beside the Mythen: where, degrees as in TitleStage; how
## high, how wide and how far away, metres.
@export var gold_color := Color(1.4, 1.0, 0.4)
@export var gold_turn: float = 128.0
@export var gold_up: float = 5.0
@export var gold_size := Vector2(7600.0, 3400.0)
@export var gold_away: float = 13000.0
## The first sun on the right flanks of the two Mythen, from where it really comes up.
@export var peaks_color := Color(1.0, 0.62, 0.36)
@export var peaks_energy: float = 30.0
@export_group("Men")
## The first sun, low from the right.
@export var glow_color := Color(1.0, 0.74, 0.46)
@export var glow_energy: float = 2.6
## From the burning clouds above, on faces and palms.
@export var sky_color := Color(1.0, 0.82, 0.72)
@export var sky_energy: float = 0.60

var stage: TitleStage
var _glow := DirectionalLight3D.new()
var _sky_light := DirectionalLight3D.new()
var _environment: Environment
var _haze: ShaderMaterial


func _ready() -> void:
	# After the sky controller.
	process_priority = 100
	var sky: Node = stage.place.get_node("Sky")
	_environment = (sky.get_node("WorldEnvironment") as WorldEnvironment).environment
	_haze = (sky.get_node("FogQuad") as MeshInstance3D).material_override
	var ahead: Vector3 = stage.ahead()
	var right: Vector3 = ahead.cross(Vector3.UP)
	for one: Array in [[_glow, glow_color, glow_energy, -right * 0.80 + ahead * 0.50 - Vector3.UP * 0.34], [_sky_light, sky_color, sky_energy, ahead * 0.85 + right * 0.45 - Vector3.UP * 0.55]]:
		var lamp: DirectionalLight3D = one[0]
		lamp.light_color = one[1]
		lamp.light_energy = one[2]
		lamp.light_cull_mask = 1 << (Oath.LIGHT_LAYER - 1)
		lamp.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
		lamp.light_volumetric_fog_energy = 0.0
		lamp.light_specular = 0.25
		add_child(lamp)
		lamp.look_at_from_position(Vector3.ZERO, one[3])
	_glow.shadow_enabled = true
	_glow.shadow_blur = 3.5
	_glow.shadow_opacity = 0.7
	_glow.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_glow.directional_shadow_max_distance = 14.0
	_add_gold()
	_light_peaks()


## Behind all mountains, only light: no depth, no edge.
func _add_gold() -> void:
	var fade := Gradient.new()
	fade.set_color(0, Color.WHITE)
	fade.set_color(1, Color(0, 0, 0, 1))
	fade.add_point(0.45, Color(0.42, 0.42, 0.42))
	fade.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
	var disc := GradientTexture2D.new()
	disc.gradient = fade
	disc.fill = GradientTexture2D.FILL_RADIAL
	disc.fill_from = Vector2(0.5, 0.5)
	disc.fill_to = Vector2(1.0, 0.5)
	disc.width = 256
	disc.height = 256
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	paint.disable_fog = true
	paint.albedo_texture = disc
	paint.albedo_color = gold_color
	var quad := QuadMesh.new()
	quad.size = gold_size
	quad.material = paint
	var gold := MeshInstance3D.new()
	gold.mesh = quad
	gold.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(gold)
	var turn: float = deg_to_rad(gold_turn)
	gold.global_position = stage.camera.global_position + Vector3(sin(turn), tan(deg_to_rad(gold_up)), cos(turn)) * gold_away


## The two peaks stand at 134 and 140 degrees, 10 km away and about 7.5 degrees up.
func _light_peaks() -> void:
	var turn: float = deg_to_rad(136.5)
	var peaks: Vector3 = stage.camera.global_position + Vector3(sin(turn), tan(deg_to_rad(7.2)), cos(turn)) * 10300.0
	var lamp := SpotLight3D.new()
	lamp.light_color = peaks_color
	lamp.light_energy = peaks_energy
	lamp.spot_range = 9000.0
	lamp.spot_attenuation = 0.0
	lamp.spot_angle = 15.0
	lamp.spot_angle_attenuation = 0.6
	lamp.light_specular = 0.0
	lamp.light_volumetric_fog_energy = 0.0
	add_child(lamp)
	lamp.look_at_from_position(peaks + Vector3(4300.0, 750.0, 1500.0), peaks)


func _process(_delta: float) -> void:
	# The haze below is enough here; without the shadowed fog the picture is quicker.
	# Quality may switch it on again.
	if _environment.volumetric_fog_enabled:
		_environment.volumetric_fog_enabled = false
	_haze.set_shader_parameter(&"near_share", 1.0)
	_environment.adjustment_saturation *= saturation
	_environment.tonemap_exposure *= brighter
	RenderingServer.global_shader_parameter_set(&"sky_fire", Vector2(Weather.burning.strength, minf(DayClock.sun_height(), burns_up_to)))
	RenderingServer.global_shader_parameter_set(&"wetness", stage.dew)
	var blue := Vector3(haze_color.r, haze_color.g, haze_color.b)
	_haze.set_shader_parameter(&"fog_color", blue)
	_haze.set_shader_parameter(&"shade_color", blue * 0.8)
	_haze.set_shader_parameter(&"fog_density", haze_thick)
	_haze.set_shader_parameter(&"fog_top", haze_top)
