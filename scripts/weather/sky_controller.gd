extends Node3D
## Turns time and weather into sun, moon, sky colours and fog.

## Direction to the sun by day and to the moon by night.
signal main_light_moved(towards: Vector3)
## Cloud cover 0-1, way of the clouds in kilometres, direction to the light.
signal clouds_moved(cover: float, travel: Vector2, towards: Vector3)
## Colours of the side in the sun and of the belly.
signal clouds_painted(light: Vector3, shadow: Vector3)

@export_group("Brightness")
@export var sun_energy: float = 2.5
@export var moon_energy: float = 0.55
@export var ambient_energy: float = 0.42
## Light from all sides under a closed cover by day, times the usual one.
@export var grey_ambient: float = 2.1
## Snow throws the light of a grey sky back up: this much brighter when all is white.
@export var snow_brightening: float = 0.2
## So much brighter is it under high fog than under rain clouds.
@export var deck_brightening: float = 0.35
## Colour strength in clear weather and under grey clouds, 1 = unchanged.
@export var clear_saturation: float = 1.32
@export var grey_saturation: float = 1.25
@export var night_saturation: float = 0.85
## Brightness of the whole picture, by day and how much more at dusk and night.
@export var exposure: float = 1.02
@export var twilight_exposure: float = 1.25
## Eyes open up in the shade of a mountain and under trees, by this much more.
@export var shade_exposure: float = 0.60
@export var forest_exposure: float = 0.22
@export var dark_forest_exposure: float = 0.75
## Seconds until the eyes have got used to it.
@export var eye_seconds: float = 0.9
@export_group("Dawn and dusk")
## 0 = plain sky, 1 = full pastel colours in clear weather.
@export_range(0.0, 1.0) var pastel_strength: float = 0.9
@export var pastel_brightness: float = 0.72
## Light on the land when the clouds burn.
@export var fire_sunlight := Color(1.0, 0.36, 0.14)
@export var fire_ambient := Color(0.90, 0.52, 0.46)
@export_group("Shadows")
## Sun and moon move on in steps of this many degrees. Turning the light a tiny
## bit every frame would make all shadow edges crawl.
@export var shadow_step_deg: float = 0.1
@export_group("Clouds")
## Clouds drift this much faster than the wind near the ground.
@export var cloud_speed: float = 4.0
## The sky on a day with foehn, times the usual colours.
@export var foehn_zenith := Color(0.66, 0.76, 0.90)
@export var foehn_horizon := Color(0.80, 0.90, 1.02)
## A thin sheet of ice takes this share of the sunlight.
@export_range(0.0, 1.0) var halo_dimming: float = 0.28
## Broken layers make the light this grey, 1 = as under a closed cover.
@export_range(0.0, 1.0) var layered_grey: float = 0.30
@export_group("Fog")
## Light shafts through the gaps of broken layers.
@export var gap_beam_strength: float = 0.55
## Strength of the light shafts around a low sun, and what is left of them at noon.
@export var beam_strength: float = 0.36
@export var beam_noon_share: float = 0.12
## Valley fog close by that lies evenly over everything; the rest shows light and shadow.
@export_range(0.0, 1.0) var near_fog_share: float = 0.2
## Range of the shadowed fog that makes light shafts, in metres.
@export var shaft_range: float = 160.0
## Constant thin mist so that shafts show in clear air too.
@export var shaft_light: float = 1.7
@export var shaft_density: float = 0.0015
## Share of it that is left when the sun stands high.
@export var midday_dust: float = 0.15

## Colours by sun height in degrees:
## height, zenith, horizon, glow around the sun, sunlight, ambient light
const PALETTE: Array = [
	[-18.0, Color(0.014, 0.034, 0.105), Color(0.045, 0.085, 0.185), Color(0, 0, 0), Color(0, 0, 0), Color(0.085, 0.150, 0.300)],
	[-9.0, Color(0.024, 0.055, 0.180), Color(0.095, 0.150, 0.290), Color(0.09, 0.05, 0.04), Color(0, 0, 0), Color(0.150, 0.205, 0.370)],
	[-4.0, Color(0.045, 0.095, 0.25), Color(0.22, 0.24, 0.34), Color(0.36, 0.17, 0.13), Color(0, 0, 0), Color(0.56, 0.51, 0.78)],
	[0.5, Color(0.09, 0.19, 0.44), Color(0.50, 0.43, 0.44), Color(0.58, 0.28, 0.18), Color(1.0, 0.50, 0.30), Color(0.64, 0.58, 0.80)],
	[8.0, Color(0.10, 0.25, 0.59), Color(0.60, 0.61, 0.64), Color(0.90, 0.57, 0.29), Color(1.0, 0.69, 0.41), Color(0.56, 0.59, 0.79)],
	[25.0, Color(0.040, 0.18, 0.62), Color(0.38, 0.62, 0.88), Color(0.64, 0.46, 0.27), Color(1.0, 0.86, 0.66), Color(0.36, 0.49, 0.72)],
	[60.0, Color(0.030, 0.16, 0.61), Color(0.34, 0.60, 0.90), Color(0.46, 0.38, 0.27), Color(1.0, 0.925, 0.79), Color(0.31, 0.46, 0.70)],
]

## Kinds of cloud that the sky shader draws, fields of WeatherParams.
const SKY_KINDS: Array[StringName] = [&"fleece", &"layered", &"halo", &"foehn", &"towers", &"mammatus", &"scraps"]

@onready var _sun: DirectionalLight3D = $Sun
@onready var _moon: DirectionalLight3D = $Moon
@onready var _environment: Environment = ($WorldEnvironment as WorldEnvironment).environment
@onready var _fog_quad: MeshInstance3D = $FogQuad
@onready var _mist: FogVolume = $Mist

var _shape: TerrainShape = TerrainShape.shared()
var _sky: ShaderMaterial
## How the air of this place differs, see TerrainShape.air().
var _air: Dictionary = {}
var _fog: ShaderMaterial
var _mist_material: ShaderMaterial
## High above the land on a journey: no place around the camera, no shade of a mountain.
var aloft: bool = false:
	set(now):
		aloft = now
		_fog.set_shader_parameter(&"sky_distance", 260000.0 if now else _air.get(&"sky_distance", 6000.0))
## How much wider the eyes are open than in full light.
var _eye: float = 1.0
## Kilometres that the zero point has moved while somebody flew on, see WorldStream.
static var clouds_moved_by := Vector2.ZERO

var _sun_skyline := Skyline.new()
var _moon_skyline := Skyline.new()


func _ready() -> void:
	_sky = _environment.sky.sky_material
	_fog = _fog_quad.material_override
	_sky.set_shader_parameter(&"billow_tex", CloudBillows.shared())
	_sky.set_shader_parameter(&"cloud_map", CloudMap.shared())
	for material: ShaderMaterial in [_sky, _fog]:
		material.set_shader_parameter(&"cell_tex", CloudCells.shared())
	_mist_material = _mist.material
	for material: ShaderMaterial in [_sky, _fog, _mist_material]:
		material.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	_environment.volumetric_fog_length = shaft_range
	_air = _shape.air()
	for values: Array in [[&"haze_scale", "thins_over"], [&"sky_distance", "sky_distance"], [&"blue_from", "blue_from"], [&"blue_to", "blue_to"], [&"fog_waves", "fog_waves"], [&"deep_shade", "deep_shade"]]:
		if _air.has(values[1]):
			_fog.set_shader_parameter(values[0], _air[values[1]])
	Quality.changed.connect(_apply_quality)
	_apply_quality()
	main_light_moved.connect(($MountainShadow as SubViewport).follow_light)
	clouds_painted.connect(($MountainHat as MountainHat).paint)
	clouds_moved.connect(($MountainShadow as SubViewport).follow_clouds)
	_update()
	_eye = _wanted_eye()


func _process(delta: float) -> void:
	_eye = lerpf(_eye, _wanted_eye(), 1.0 - exp(-delta / eye_seconds))
	_update()


## How far the eyes would open at the camera's place.
func _wanted_eye() -> float:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null or aloft:
		return 1.0
	var at: Vector3 = camera.global_position
	var day: float = smoothstep(2.0, 9.0, DayClock.sun_height())
	var closed: float = smoothstep(0.35, 1.0, Weather.current.cloud_cover)
	var forest: float = 0.0
	if maxf(absf(at.x), absf(at.z)) < TerrainShape.HALF:
		forest = _shape.forest_at(at.x, at.z, at.y) * smoothstep(30.0, 14.0, at.y - _shape.height_at(at.x, at.z))
	return 1.0 + day * (shade_exposure * (1.0 - closed) * (1.0 - _reaches(_sun_skyline, at, SunPath.sun(DayClock.hours)))
			+ forest * lerpf(forest_exposure, dark_forest_exposure, closed))


## How grey the light is, 0-1.
func clouded_now() -> float:
	return maxf(smoothstep(0.35, 1.0, Weather.current.cloud_cover), Weather.current.layered * layered_grey)


func _apply_quality() -> void:
	_environment.volumetric_fog_enabled = Quality.values.shafts
	_environment.ssao_enabled = Quality.values.ssao
	_sky.set_shader_parameter(&"cloud_steps", Quality.values.cloud_steps)
	_fog.set_shader_parameter(&"near_range", shaft_range)


func _update() -> void:
	var weather: WeatherParams = Weather.current
	var sun_dir: Vector3 = SunPath.sun(DayClock.hours)
	var moon_dir: Vector3 = SunPath.moon(DayClock.hours)
	var sun_height: float = rad_to_deg(asin(sun_dir.y))
	var season: Dictionary = SeasonLight.now()
	var colors: Array[Color] = _sample_palette(sun_height)
	colors[0] *= season.zenith
	colors[1] *= season.horizon
	# The dry air of the foehn: a dark blue sky down to the mountains.
	colors[0] *= Color.WHITE.lerp(foehn_zenith, weather.foehn)
	colors[1] *= Color.WHITE.lerp(foehn_horizon, weather.foehn)
	# At sunrise and sunset every season glows alike.
	colors[3] *= Color.WHITE.lerp(season.sun, smoothstep(4.0, 16.0, sun_height))
	colors[4] *= season.ambient
	var clouded: float = clouded_now()
	var night: float = smoothstep(-5.0, -12.0, sun_height)

	var grey: float = colors[1].get_luminance()
	# Rain clouds are slate blue, thunderclouds darker still.
	var heavy: float = weather.precipitation * (0.55 + 0.45 * weather.lightning)
	var cloud_grey: Color = Color(grey * 0.70, grey * 0.76, grey * 0.84).lerp(Color(grey * 0.48, grey * 0.54, grey * 0.60), heavy)
	# Falling snow scatters the light: brighter and softer than rain.
	cloud_grey = cloud_grey.lerp(Color(grey * 0.68, grey * 0.76, grey * 0.88), Weather.snow_share_at(Weather.viewer_height()) * weather.precipitation)
	# High fog is thin and lets much light through.
	var under_deck: float = Weather.below_deck(Weather.viewer_height())
	cloud_grey = cloud_grey.lerp(Color(grey * 0.98, grey * 1.01, grey * 1.05), under_deck * 0.8)
	var zenith: Color = colors[0].lerp(cloud_grey * 0.8, clouded)
	var horizon: Color = colors[1].lerp(cloud_grey, clouded)
	var glow: Color = colors[2] * (1.0 - clouded * 0.93)

	_point_light(_sun, sun_dir)
	_sun.light_color = colors[3]
	_sun.light_energy = sun_energy * smoothstep(0.0, 5.0, sun_height) * (1.0 - clouded * 0.94) * (1.0 - halo_dimming * weather.halo)
	_sun.visible = _sun.light_energy > 0.003
	_point_light(_moon, moon_dir)
	_moon.light_energy = moon_energy * night * smoothstep(0.0, 0.2, moon_dir.y) * (1.0 - clouded * 0.85)
	_moon.visible = _moon.light_energy > 0.003 and not _sun.visible

	# Lightning lights up sky, clouds and land together.
	var bolt := Color(0.50, 0.56, 0.72) * Weather.flash
	zenith += bolt * 0.55
	horizon += bolt * 0.8

	var main_dir: Vector3 = sun_dir if sun_height > -5.0 else moon_dir
	main_light_moved.emit(main_dir)
	var cloud_travel: Vector2 = _cloud_travel()
	# Broken layers and high fog hide the heaps above them.
	var heap_cover: float = weather.cloud_cover * (1.0 - smoothstep(0.0, 0.6, weather.layered))
	clouds_moved.emit(heap_cover, cloud_travel, main_dir)

	# On a burning evening the whole sky throws red light on the land.
	var fire: float = Weather.burning.strength
	RenderingServer.global_shader_parameter_set(&"sky_fire", Vector2(fire, sun_height))
	var red: float = fire * smoothstep(4.0, 0.5, sun_height) * smoothstep(-6.5, -2.0, sun_height)
	_sun.light_color = _sun.light_color.lerp(fire_sunlight, fire * smoothstep(8.0, 2.0, sun_height) * 0.6)
	var ambient: Color = colors[4]
	ambient = ambient.lerp(fire_ambient * (ambient.get_luminance() * 1.25 / fire_ambient.get_luminance()), red * 0.40)
	var ambient_grey: float = ambient.get_luminance()
	ambient = ambient.lerp(Color(ambient_grey * 0.84, ambient_grey * 0.98, ambient_grey * 1.24), clouded)
	ambient *= 1.0 + snow_brightening * clouded * Weather.snow_cover_at(Weather.viewer_height())
	ambient *= 1.0 + deck_brightening * under_deck
	ambient += bolt * 1.5
	# The palette is linear, but Godot expects light colours in sRGB.
	_environment.ambient_light_color = ambient.linear_to_srgb()
	# Eyes see little colour in the dark.
	_environment.adjustment_saturation = lerpf(lerpf(clear_saturation, grey_saturation, clouded), night_saturation, night)
	# Eyes open up a little in the twilight.
	_environment.tonemap_exposure = exposure * lerpf(twilight_exposure, 1.0, smoothstep(2.0, 14.0, sun_height)) * _eye
	_environment.ambient_light_energy = ambient_energy * lerpf(1.0, lerpf(grey_ambient, 1.9, night), clouded)

	var pastel: float = pastel_strength * smoothstep(-10.0, -3.0, sun_height) \
			* smoothstep(13.0, 3.0, sun_height) * (1.0 - clouded * 0.9)
	_environment.adjustment_saturation *= 1.0 + 0.18 * pastel
	var pastel_light: float = pastel_brightness * lerpf(0.25, 1.0, smoothstep(-8.5, 0.5, sun_height))
	RenderingServer.global_shader_parameter_set(&"sky_zenith", _to_vector(zenith))
	RenderingServer.global_shader_parameter_set(&"sky_horizon", _to_vector(horizon))
	RenderingServer.global_shader_parameter_set(&"sky_pastel", pastel)
	RenderingServer.global_shader_parameter_set(&"sky_pastel_light", pastel_light)
	RenderingServer.global_shader_parameter_set(&"sky_ambient", _to_vector(ambient * _environment.ambient_light_energy))
	_sky.set_shader_parameter(&"glow_color", glow)
	RenderingServer.global_shader_parameter_set(&"sun_dir", sun_dir)
	_sky.set_shader_parameter(&"moon_dir", moon_dir)
	_sky.set_shader_parameter(&"cloud_cover", heap_cover)
	_sky.set_shader_parameter(&"veil", season.veil * (1.0 - 0.6 * maxf(weather.foehn, maxf(weather.halo, weather.fleece))))
	_sky.set_shader_parameter(&"even_cover", under_deck)
	for kind: StringName in SKY_KINDS:
		_sky.set_shader_parameter(kind, weather.get(kind))
	_sky.set_shader_parameter(&"night", night)
	# Bellies: soft blue-grey, a little lighter than the night sky.
	var belly: Color = colors[1].lerp(Color(grey * 1.06, grey * 1.02, grey * 1.16), 0.72)
	belly = belly.lerp(colors[1] * Color(0.62, 0.70, 0.84), night)
	var lit_side: Color = (colors[1] * 1.7).lerp(colors[1] * 0.45 + colors[3] * 1.08, smoothstep(-2.5, 1.5, sun_height))
	var cloud_light: Vector3 = _cloud_color(lit_side, night)
	var cloud_shadow: Vector3 = _cloud_color(belly * lerpf(1.0, 0.95, night), night)
	_sky.set_shader_parameter(&"cloud_light", cloud_light)
	_sky.set_shader_parameter(&"cloud_shadow", cloud_shadow)
	clouds_painted.emit(cloud_light, cloud_shadow)
	for material: ShaderMaterial in [_sky, _fog]:
		material.set_shader_parameter(&"cover_light", _cloud_color(horizon * 1.30, night))
		material.set_shader_parameter(&"cover_dark", _cloud_color(horizon * Color(0.64, 0.68, 0.74), night))
	_sky.set_shader_parameter(&"cloud_travel", cloud_travel)

	_update_fog(weather, glow, sun_dir, ambient, weather.haze_density * lerpf(season.haze, 1.0, clouded))


func _update_fog(weather: WeatherParams, glow: Color, sun_dir: Vector3, ambient: Color, haze: float) -> void:
	var sunlight: Color = _sun.light_color * (_sun.light_energy if _sun.visible else 0.0)
	var moonlight: Color = _moon.light_color * (_moon.light_energy if _moon.visible else 0.0)
	# Fog is white: it mixes the blue of the sky with the light from the ground.
	var fog_color: Color = ambient.lerp(Color.WHITE * ambient.get_luminance() * 1.15, 0.5) * 1.25
	_fog.set_shader_parameter(&"sun_part", sunlight * 0.24 + moonlight * 0.12)
	_fog.set_shader_parameter(&"shade_color", ambient * 0.8)
	_fog.set_shader_parameter(&"fog_color", fog_color)
	# In clean air less of a low sun hangs between the eye and the mountains.
	glow *= _air.get(&"dazzle", 1.0)
	_fog.set_shader_parameter(&"glow_color", glow)
	_fog.set_shader_parameter(&"haze_density", haze * _air.get(&"share", 1.0))
	_fog.set_shader_parameter(&"fog_density", weather.fog_density)
	_fog.set_shader_parameter(&"fog_top", weather.fog_top + _air.get(&"fog_lift", 0.0) * smoothstep(0.003, 0.012, weather.fog_density))
	var closed: float = smoothstep(0.35, 1.0, weather.cloud_cover)
	_fog.set_shader_parameter(&"closed", closed)
	_fog.set_shader_parameter(&"sky_closed", smoothstep(0.55, 0.95, weather.cloud_cover))
	_fog.set_shader_parameter(&"near_share", lerpf(near_fog_share, 1.0, closed) if Quality.values.shafts else 1.0)
	_fog.set_shader_parameter(&"layered", weather.layered)
	_fog.set_shader_parameter(&"gap_beam", _to_vector((sunlight * 0.5 + glow) * gap_beam_strength * weather.layered))
	_fog.set_shader_parameter(&"cloud_travel", _cloud_travel())
	_fog.set_shader_parameter(&"deck", Vector4(Weather.deck_base, Weather.deck_top, weather.low_deck, 0.0) / Vector4(Weather.climate_share, Weather.climate_share, 1.0, 1.0))
	var camera_height: float = Weather.viewer_height()
	_fog.set_shader_parameter(&"below_deck", smoothstep(0.0, 1.0, Weather.below_deck(camera_height) / maxf(weather.low_deck, 0.001)))
	RenderingServer.global_shader_parameter_set(&"air_density", Vector2(haze, weather.fog_density))

	# The air is clearest around midday; a low sun shows every bit of dust.
	var sun_up: float = rad_to_deg(asin(clampf(sun_dir.y, -1.0, 1.0)))
	var dust: float = lerpf(1.0, midday_dust, smoothstep(12.0, 32.0, sun_up))
	_mist_material.set_shader_parameter(&"base_density", shaft_density * dust + haze * 1.2)
	_mist_material.set_shader_parameter(&"fog_density", weather.fog_density * lerpf(0.36, 0.5, closed))
	_mist_material.set_shader_parameter(&"fog_top", weather.fog_top + _air.get(&"fog_lift", 0.0) * smoothstep(0.003, 0.012, weather.fog_density))
	# Golden in the sun, cold in rain and snow.
	_mist_material.set_shader_parameter(&"mist_color", Vector3(1.0, 0.95, 0.88).lerp(Vector3(0.88, 0.95, 1.0), closed))
	_environment.volumetric_fog_ambient_inject = 0.6
	var beam: float = beam_strength * smoothstep(-0.5, 2.5, sun_up) * lerpf(1.0, beam_noon_share, smoothstep(14.0, 40.0, sun_up)) \
			* (1.0 - smoothstep(0.45, 0.8, weather.cloud_cover))
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera != null:
		if Quality.values.beams:
			beam *= _reaches(_sun_skyline, camera.global_position, sun_dir)
		else:
			beam = 0.0
		_fog.set_shader_parameter(&"beam_color", glow * beam)
		_mist.global_position = camera.global_position
		# Shafts near the camera only while the light clears the mountains.
		_sun.light_volumetric_fog_energy = shaft_light * lerpf(1.0, 0.5, smoothstep(18.0, 42.0, sun_up)) * _reaches(_sun_skyline, camera.global_position, sun_dir)
		if _moon.visible:
			_moon.light_volumetric_fog_energy = shaft_light * _reaches(_moon_skyline, camera.global_position, _moon.global_basis.z)


## 0 = hidden behind a mountain, 1 = in full view.
## Kilometres.
func _cloud_travel() -> Vector2:
	return Weather.wind_travel * cloud_speed * 0.001 + clouds_moved_by


## x = 0, z = 0 has become another point of the country, everything lies `by` further:
## the clouds stay over their land. shape: the land from now on.
func move_zero(shape: TrueShape, by: Vector3, shadows_reach: float) -> void:
	clouds_moved_by += Vector2(by.x, by.z) * 0.001
	_shape = shape
	# The one summit with a cloud on it stays behind.
	$MountainHat.set_process(false)
	$MountainHat.visible = false
	_sun_skyline.move(shape, by)
	_moon_skyline.move(shape, by)
	(get_node(^"MountainShadow") as Node).call(&"move_zero", shape.zero, shadows_reach)


func _reaches(skyline: Skyline, point: Vector3, towards: Vector3) -> float:
	if aloft:
		return smoothstep(-0.02, 0.02, towards.y)
	return smoothstep(-0.7, 0.9, skyline.degrees(point, towards))


## Clouds are drawn with more contrast by day than at night.
func _cloud_color(color: Color, night: float) -> Vector3:
	return _to_vector(color.srgb_to_linear().lerp(color, night))


func _to_vector(color: Color) -> Vector3:
	return Vector3(color.r, color.g, color.b)


func _point_light(light: DirectionalLight3D, towards: Vector3) -> void:
	if rad_to_deg(light.global_basis.z.angle_to(towards)) < shadow_step_deg:
		return
	light.look_at_from_position(Vector3.ZERO, -towards, Vector3.FORWARD if absf(towards.y) > 0.99 else Vector3.UP)


func _sample_palette(height: float) -> Array[Color]:
	var last: int = PALETTE.size() - 1
	var i: int = 0
	while i < last - 1 and height > PALETTE[i + 1][0]:
		i += 1
	var t: float = clampf(inverse_lerp(PALETTE[i][0], PALETTE[i + 1][0], height), 0.0, 1.0)
	var result: Array[Color] = []
	for column: int in range(1, 6):
		result.append((PALETTE[i][column] as Color).lerp(PALETTE[i + 1][column], t))
	return result
