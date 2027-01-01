extends Node3D
## Turns time and weather into sun, moon, sky colours and fog.

## Direction to the sun by day and to the moon by night.
signal main_light_moved(towards: Vector3)
## Cover of heaps and of the closed cover, 0-1, the clouds that throw shadows, direction to the light.
signal clouds_moved(cover: float, closed: float, clouds: Clouds, towards: Vector3)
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
@export_group("Air in the wood")
## Haze between the trunks around the eye in clear weather, per metre, and how far it reaches, metres.
@export var wood_haze: float = 0.0028
@export var wood_haze_reach: float = 110.0
@export_group("Dawn and dusk")
## 0 = plain sky, 1 = full pastel colours in clear weather.
@export_range(0.0, 1.0) var pastel_strength: float = 0.9
@export var pastel_brightness: float = 0.72
## Light on the land when the clouds burn.
@export var fire_sunlight := Color(1.0, 0.36, 0.14)
@export var fire_ambient := Color(0.90, 0.52, 0.46)
@export_group("Brighter dusk and night")
## 0 = as it always was, 1 = a little brighter, 2 = clearly brighter. The rows below have one number for each.
## With the sun higher than AFTERGLOW_FROM degrees, and in a room, nothing changes at all.
@export_range(0, 2) var bright_nights: int = 1
## Light from all sides at dusk and at night, times the usual one.
@export var dusk_ambient: Array[float] = [1.0, 1.4, 1.9]
@export var night_ambient: Array[float] = [1.0, 1.8, 3.0]
## The bright sky where the sun went down still lights one side of everything.
@export var afterglow: Array[float] = [0.0, 0.50, 0.85]
@export var afterglow_early := Color(1.0, 0.74, 0.60)
@export var afterglow_late := Color(0.72, 0.60, 0.92)
@export var night_moon: Array[float] = [1.0, 1.4, 1.9]
## Eyes open so much more in a wood at night.
@export var night_wood: Array[float] = [0.0, 0.30, 0.60]
## A paler sky low down, before which trees and mountains stand out.
@export var night_horizon: Array[float] = [1.0, 1.15, 1.35]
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
## Dust and vapour lie low: between these heights over the ground, and over the lakes, the mist thins out
## to this share. Else a flight towards a low sun turns the whole land yellow.
@export var dust_over_ground := Vector2(60.0, 300.0)
@export var dust_over_lakes := Vector2(500.0, 1400.0)
@export_range(0.0, 1.0) var dust_up_there: float = 0.25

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

## The afterglow begins below this height of the sun, degrees, and comes from so high up in the end.
const AFTERGLOW_FROM: float = 6.0
const AFTERGLOW_HEIGHT: float = 14.0
## Only when it is gone does the moon begin to shine: two lights would throw two shadows.
const AFTERGLOW_ENDS: float = -8.0
## Kinds of cloud that the sky shader draws, fields of WeatherParams. The others stand in space, see Clouds.
const SKY_KINDS: Array[StringName] = [&"fleece", &"halo", &"foehn", &"towers", &"mammatus"]

@onready var _sun: DirectionalLight3D = $Sun
@onready var _moon: DirectionalLight3D = $Moon
@onready var _environment: Environment = ($WorldEnvironment as WorldEnvironment).environment
@onready var _fog_quad: MeshInstance3D = $FogQuad
@onready var _mist: FogVolume = $Mist
@onready var _clouds: Clouds = $Clouds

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
## How much wood stands around the eye, 0-1: what is wanted, and what the air shows by now.
var _wood_wanted: float = 0.0
var _wood: float = 0.0
## 0 = the camera is well inside a room. Fires and candles keep their light there, and no sky shines through walls.
var _outdoors: float = 1.0
## How much of the closed cover is over the viewer, 0-1: from above one stands in the sun.
var _cover: float = 0.0
var _under_cover: float = 1.0

var _sun_skyline := Skyline.new()
var _moon_skyline := Skyline.new()


func _ready() -> void:
	_sky = _environment.sky.sky_material
	_fog = _fog_quad.material_override
	_sky.set_shader_parameter(&"billow_tex", CloudBillows.shared())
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
	_wood = _wood_wanted


func _process(delta: float) -> void:
	_eye = lerpf(_eye, _wanted_eye(), 1.0 - exp(-delta / eye_seconds))
	_outdoors = 1.0
	for room: RoomZone in get_tree().get_nodes_in_group(RoomZone.GROUP):
		_outdoors = minf(_outdoors, 1.0 - room.inside)
	_wood = lerpf(_wood, _wood_wanted, 1.0 - exp(-delta / (eye_seconds * 1.5)))
	_update()


## How far the eyes would open at the camera's place.
func _wanted_eye() -> float:
	var camera: Camera3D = get_viewport().get_camera_3d()
	_wood_wanted = 0.0
	if camera == null or aloft:
		return 1.0
	var at: Vector3 = camera.global_position
	var day: float = smoothstep(2.0, 9.0, DayClock.sun_height())
	var closed: float = smoothstep(0.35, 1.0, _cover)
	var forest: float = 0.0
	if maxf(absf(at.x), absf(at.z)) < TerrainShape.HALF:
		forest = _shape.forest_at(at.x, at.z, at.y) * smoothstep(30.0, 14.0, at.y - _shape.height_at(at.x, at.z))
	_wood_wanted = forest
	return 1.0 + day * (shade_exposure * (1.0 - closed) * (1.0 - _reaches(_sun_skyline, at, SunPath.sun(DayClock.hours)))
			+ forest * lerpf(forest_exposure, dark_forest_exposure, closed)) \
			+ forest * _brighter(night_wood) * smoothstep(-4.0, -12.0, DayClock.sun_height())


## How grey the light is, 0-1.
func clouded_now() -> float:
	return maxf(smoothstep(0.35, 1.0, _cover), Weather.current.layered * layered_grey * _under_cover)


func _apply_quality() -> void:
	_environment.volumetric_fog_enabled = Quality.values.shafts
	_environment.ssao_enabled = Quality.values.ssao
	_fog.set_shader_parameter(&"near_range", shaft_range)


func _update() -> void:
	var weather: WeatherParams = Weather.current
	var camera: Camera3D = get_viewport().get_camera_3d()
	var eye: Vector3 = camera.global_position if camera != null else Vector3.ZERO
	var under_deck: float = Weather.below_deck(Weather.viewer_height())
	_under_cover = 1.0 if aloft else 1.0 - _clouds.over_cover(eye) * (1.0 - under_deck)
	_cover = weather.cloud_cover * _under_cover
	Weather.falls_below = _clouds.base_at(eye) + (Clouds.COVER_UP + 0.4) * 1000.0 if not aloft else INF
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

	colors[1] *= lerpf(1.0, _brighter(night_horizon), night)
	var grey: float = colors[1].get_luminance()
	# Rain clouds are slate blue, thunderclouds darker still.
	var heavy: float = weather.precipitation * (0.55 + 0.45 * weather.lightning)
	var cloud_grey: Color = Color(grey * 0.70, grey * 0.76, grey * 0.84).lerp(Color(grey * 0.48, grey * 0.54, grey * 0.60), heavy)
	# Falling snow scatters the light: brighter and softer than rain.
	cloud_grey = cloud_grey.lerp(Color(grey * 0.68, grey * 0.76, grey * 0.88), Weather.snow_share_at(Weather.viewer_height()) * weather.precipitation)
	# High fog is thin and lets much light through.
	cloud_grey = cloud_grey.lerp(Color(grey * 0.98, grey * 1.01, grey * 1.05), under_deck * 0.8)
	var zenith: Color = colors[0].lerp(cloud_grey * 0.8, clouded)
	var horizon: Color = colors[1].lerp(cloud_grey, clouded)
	var glow: Color = colors[2] * (1.0 - clouded * 0.93)

	var lit_from: Vector3 = _after_sunset(sun_dir, sun_height)
	_point_light(_sun, lit_from)
	_sun.light_color = colors[3]
	_sun.light_energy = sun_energy * smoothstep(0.0, 5.0, sun_height) * (1.0 - clouded * 0.94) * (1.0 - halo_dimming * weather.halo)
	_add_afterglow(sun_height, clouded)
	_sun.visible = _sun.light_energy > 0.003
	_point_light(_moon, moon_dir)
	var moon_night: float = night if bright_nights == 0 else smoothstep(AFTERGLOW_ENDS, -13.0, sun_height)
	_moon.light_energy = moon_energy * _brighter(night_moon) * moon_night * smoothstep(0.0, 0.2, moon_dir.y) * (1.0 - clouded * 0.85)
	_moon.visible = _moon.light_energy > 0.003 and not _sun.visible

	# Lightning lights up sky, clouds and land together.
	var bolt := Color(0.50, 0.56, 0.72) * Weather.flash
	zenith += bolt * 0.55
	horizon += bolt * 0.8

	var main_dir: Vector3 = lit_from if _sun.visible or sun_height > -5.0 else moon_dir
	main_light_moved.emit(main_dir)
	_clouds.drift = Weather.wind_travel * cloud_speed * 0.001
	# Broken layers and high fog hide the heaps above them.
	var heap_cover: float = weather.cloud_cover * (1.0 - smoothstep(0.0, 0.6, weather.layered))
	# The closed cover of high fog has no shape of its own, see distance_fog.gdshader.
	var closed_space: float = smoothstep(0.55, 0.95, weather.cloud_cover) * (1.0 - under_deck)
	clouds_moved.emit(heap_cover, closed_space, _clouds, main_dir)

	# On a burning evening the whole sky throws red light on the land.
	var fire: float = Weather.burning.strength
	RenderingServer.global_shader_parameter_set(&"sky_fire", Vector2(fire, sun_height))
	var red: float = fire * smoothstep(4.0, 0.5, sun_height) * smoothstep(-6.5, -2.0, sun_height)
	_sun.light_color = _sun.light_color.lerp(fire_sunlight, fire * smoothstep(8.0, 2.0, sun_height) * 0.6)
	var ambient: Color = colors[4] * lerpf(1.0, lerpf(_brighter(dusk_ambient), _brighter(night_ambient), night), smoothstep(AFTERGLOW_FROM, 0.0, sun_height))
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
	_sky.set_shader_parameter(&"closed", smoothstep(0.55, 0.95, weather.cloud_cover) * _under_cover)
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
	# Mirrors on the water lie under the cover also when the eye is above it.
	var cover: Vector3 = _cloud_color(horizon * Color(0.64, 0.68, 0.74), night)
	RenderingServer.global_shader_parameter_set(&"sky_cover", Vector4(cover.x, cover.y, cover.z, smoothstep(0.55, 0.95, weather.cloud_cover)))
	_sky.set_shader_parameter(&"cloud_travel", _clouds.travel())
	_sky.set_shader_parameter(&"above_ground", eye.y * 0.001)
	_clouds.follow({
		sun_dir = sun_dir, night = night, moon_dir = moon_dir, sky_pastel = pastel,
		sky_zenith = _to_vector(zenith), sky_pastel_light = pastel_light, sky_horizon = _to_vector(horizon), share = 0.0 if aloft else 1.0 - under_deck,
		glow_color = _to_vector(glow), heap_cover = heap_cover, cloud_light = cloud_light, layered = weather.layered,
		cloud_shadow = cloud_shadow, closed = closed_space, scraps = weather.scraps, sky_fire = Vector2(fire, sun_height),
		cover_light = _cloud_color(horizon * 1.30, night), cover_dark = _cloud_color(horizon * Color(0.64, 0.68, 0.74), night),
	} as Dictionary[StringName, Variant], eye)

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
	_fog.set_shader_parameter(&"wood_haze", Vector2(wood_haze * _wood, wood_haze_reach))
	_fog.set_shader_parameter(&"fog_density", weather.fog_density)
	_fog.set_shader_parameter(&"fog_top", weather.fog_top + _air.get(&"fog_lift", 0.0) * smoothstep(0.003, 0.012, weather.fog_density))
	var closed: float = smoothstep(0.35, 1.0, _cover)
	_fog.set_shader_parameter(&"closed", closed)
	_fog.set_shader_parameter(&"sky_closed", smoothstep(0.55, 0.95, _cover))
	_fog.set_shader_parameter(&"near_share", lerpf(near_fog_share, 1.0, closed) if Quality.values.shafts else 1.0)
	_fog.set_shader_parameter(&"layered", weather.layered)
	_fog.set_shader_parameter(&"gap_beam", _to_vector((sunlight * 0.5 + glow) * gap_beam_strength * weather.layered))
	_fog.set_shader_parameter(&"cloud_travel", _clouds.travel())
	_fog.set_shader_parameter(&"deck", Vector4(Weather.deck_base, Weather.deck_top, weather.low_deck, 0.0) / Vector4(Weather.climate_share, Weather.climate_share, 1.0, 1.0))
	var camera_height: float = Weather.viewer_height()
	_fog.set_shader_parameter(&"below_deck", smoothstep(0.0, 1.0, Weather.below_deck(camera_height) / maxf(weather.low_deck, 0.001)))
	RenderingServer.global_shader_parameter_set(&"air_density", Vector2(haze, weather.fog_density))

	# The air is clearest around midday; a low sun shows every bit of dust.
	var sun_up: float = rad_to_deg(asin(clampf(sun_dir.y, -1.0, 1.0)))
	var dust: float = lerpf(1.0, midday_dust, smoothstep(12.0, 32.0, sun_up))
	_mist_material.set_shader_parameter(&"base_density", (shaft_density * dust + haze * 1.2) * _dust_here())
	_mist_material.set_shader_parameter(&"fog_density", weather.fog_density * lerpf(0.36, 0.5, closed))
	_mist_material.set_shader_parameter(&"fog_top", weather.fog_top + _air.get(&"fog_lift", 0.0) * smoothstep(0.003, 0.012, weather.fog_density))
	# Golden in the sun, cold in rain and snow.
	_mist_material.set_shader_parameter(&"mist_color", Vector3(1.0, 0.95, 0.88).lerp(Vector3(0.88, 0.95, 1.0), closed))
	_environment.volumetric_fog_ambient_inject = 0.6
	var beam: float = beam_strength * smoothstep(-0.5, 2.5, sun_up) * lerpf(1.0, beam_noon_share, smoothstep(14.0, 40.0, sun_up)) \
			* (1.0 - smoothstep(0.45, 0.8, _cover))
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera != null:
		if Quality.values.beams:
			beam *= _reaches(_sun_skyline, camera.global_position, sun_dir)
		else:
			beam = 0.0
		_fog.set_shader_parameter(&"beam_color", glow * beam)
		_mist.global_position = camera.global_position
		# It fills the screen wherever it stands, but left far behind it would count as out of view
		# and all haze would vanish at once, depending on where one looks.
		_fog_quad.global_position = camera.global_position
		# Shafts near the camera only while the light clears the mountains.
		_sun.light_volumetric_fog_energy = shaft_light * lerpf(1.0, 0.5, smoothstep(18.0, 42.0, sun_up)) * _reaches(_sun_skyline, camera.global_position, sun_dir)
		if _moon.visible:
			_moon.light_volumetric_fog_energy = shaft_light * _reaches(_moon_skyline, camera.global_position, _moon.global_basis.z)


## x = 0, z = 0 has become another point of the country, everything lies `by` further:
## the clouds stay over their land. shape: the land from now on.
func move_zero(shape: TrueShape, by: Vector3, shadows_reach: float) -> void:
	_shape = shape
	_clouds.stand_on(shape)
	# The one summit with a cloud on it stays behind.
	$MountainHat.set_process(false)
	$MountainHat.visible = false
	_sun_skyline.move(shape, by)
	_moon_skyline.move(shape, by)
	(get_node(^"MountainShadow") as Node).call(&"move_zero", shape.zero, shadows_reach)


## How dusty the air around the eye is, 1 = as close to the ground in the valley. The sky comes along when one
## leaves a place: it asks for the land of now, `_shape` may be the one left behind.
func _dust_here() -> float:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return 1.0
	var at: Vector3 = camera.global_position
	var land: TerrainShape = TerrainShape.between if TerrainShape.between != null else _shape
	var up: float = maxf(smoothstep(dust_over_lakes.x, dust_over_lakes.y, at.y),
			smoothstep(dust_over_ground.x, dust_over_ground.y, at.y - land.height_at(at.x, at.z)))
	return lerpf(1.0, dust_up_there, up)


## 0 = hidden behind a mountain, 1 = in full view.
func _reaches(skyline: Skyline, point: Vector3, towards: Vector3) -> float:
	if aloft:
		return smoothstep(-0.02, 0.02, towards.y)
	return smoothstep(-0.7, 0.9, skyline.degrees(point, towards))


## Clouds are drawn with more contrast by day than at night.
func _cloud_color(color: Color, night: float) -> Vector3:
	return _to_vector(color.srgb_to_linear().lerp(color, night))


func _to_vector(color: Color) -> Vector3:
	return Vector3(color.r, color.g, color.b)


## The chosen step out of a row of three.
func _brighter(steps: Array[float]) -> float:
	return lerpf(steps[0], steps[bright_nights], _outdoors)


## Where the light comes from after sunset: no longer from the sun, but from the bright sky above it.
func _after_sunset(sun_dir: Vector3, sun_height: float) -> Vector3:
	if bright_nights == 0 or sun_height > 3.0:
		return sun_dir
	var high: float = deg_to_rad(lerpf(sun_height, AFTERGLOW_HEIGHT, smoothstep(3.0, -3.0, sun_height)))
	var flat: Vector3 = Vector3(sun_dir.x, 0.0, sun_dir.z).normalized()
	return flat * cos(high) + Vector3.UP * sin(high)


## Light of the sky is soft: the shadows of the sun fade away with it. Drawing them would also cost a lot.
func _add_afterglow(sun_height: float, clouded: float) -> void:
	_sun.shadow_opacity = 1.0 if bright_nights == 0 else smoothstep(0.0, 3.0, sun_height)
	_sun.shadow_enabled = _sun.shadow_opacity > 0.0
	var much: float = _brighter(afterglow) * smoothstep(AFTERGLOW_FROM, 0.0, sun_height) * smoothstep(AFTERGLOW_ENDS, -3.0, sun_height) * (1.0 - clouded * 0.85)
	if much <= 0.0:
		return
	var both: float = _sun.light_energy + much
	_sun.light_color = _sun.light_color.lerp(afterglow_early.lerp(afterglow_late, smoothstep(-1.0, -7.0, sun_height)), much / both)
	_sun.light_energy = both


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
