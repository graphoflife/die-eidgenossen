extends Node
## Autoload "Weather". The only owner of weather state.
## Every state has a weight; the current weather is the weighted mix.
## Other systems read `current`, `wind`, `wetness` and never keep their own copy.

signal state_changed(id: StringName)
## Thunder follows after metres / 340 seconds.
signal lightning_struck(metres: float)

## Seconds for a normal change from one state to the next.
@export var blend_seconds: float = 45.0
## Let the weather change by itself.
@export var auto_change: bool = true
## Real seconds that fair weather stays, and everything else.
@export var fair_seconds_min: float = 260.0
@export var fair_seconds_max: float = 460.0
@export var poor_seconds_min: float = 60.0
@export var poor_seconds_max: float = 120.0
## Seconds until the ground is soaked in full rain / dry again in calm air.
@export var soak_seconds: float = 40.0
@export var dry_seconds: float = 150.0
## Degrees lost per 100 m of height.
@export var lapse_rate: float = 0.65
## The slice squeezes a real ~850 m climb into ~350 m, so height counts more.
@export var altitude_scale: float = 2.4
## Seconds of heavy snowfall until the ground is white, and of mild air until it is bare.
@export var snow_seconds: float = 110.0
@export var melt_seconds: float = 260.0
## Seconds between flashes in a full thunderstorm.
@export var flash_pause_min: float = 7.0
@export var flash_pause_max: float = 24.0
## The wind is this much stronger up at the pass.
@export var pass_wind: float = 1.45
## From metres of height to the climate of the game: 1 where mountains are
## drawn smaller, 0.3 on the one big map. Set by the place.
var climate_share: float = 1.0:
	set(value):
		climate_share = value
		RenderingServer.global_shader_parameter_set(&"climate_share", value)
## Above this height snow lies all year, metres. Set by the place, INF = nowhere.
var snow_line: float = INF
## Rain and snow come out of the clouds at this height, metres; above it nothing falls. Set by the sky.
var falls_below: float = INF
## Above this height the weather prefers to turn to snow and storm.
@export var mountain_weather_from: float = 160.0
## No new valley fog while the sun stands higher than this, degrees.
@export var fog_sun_height: float = 14.0
## Where the wind blows to: 0 = north, 90 = east.
@export_range(0.0, 360.0) var wind_direction_deg: float = 70.0
## The foehn blows from the main chain down to the north.
@export_range(0.0, 360.0) var foehn_direction_deg: float = 345.0
## Lower and upper edge of high fog, in the heights of the game's climate (see climate_share).
@export var deck_base: float = 95.0
@export var deck_top: float = 165.0
## Above high fog the air is this much warmer than the height alone would make it, °C.
@export var deck_inversion: float = 5.0

## The set of weather states of this season, see SeasonWeather.
var states: Dictionary = {}

const SNOW_BANDS: int = 16
const SNOW_TOP: float = 480.0

var current := WeatherParams.new()
var weights: Dictionary = {}
var wetness: float = 0.0
## Brightness of the current lightning flash, 0-1.
var flash: float = 0.0
## Share of the usual brightness of all flashes, see Options.soft_flashes.
var flash_share: float = 1.0
## Flashes last this much longer than usual; the title wants to be seen.
var flash_lasts: float = 1.0
## All snow fallen so far, in full covers. Footprints use it to fill up.
var fallen_snow: float = 0.0
## Horizontal wind in m/s, x = east, y = south (world x and z).
var wind := Vector2.ZERO
## Distance the air has travelled. Shaders use it so gusts never jump.
var wind_travel := Vector2.ZERO
## -1 follows the weather. Otherwise a fixed speed in m/s (debug panel).
var wind_override: float = -1.0
## Own clock of the swells, so that they stop with the game.
var _wind_seconds: float = 0.0
var target_state: StringName = &"clear"
## Evenings and mornings with flaming red clouds.
var burning := BurningSky.new()

var _hold_left: float = 300.0
## Snow on the ground, 0-1, for heights from 0 to SNOW_TOP.
var _snow := PackedFloat32Array()
var _snow_image: Image
var _snow_texture: ImageTexture
var _next_flash: float = 10.0
var _flash_age: float = 100.0
var _flash_strength: float = 0.0


func _ready() -> void:
	_snow.resize(SNOW_BANDS)
	_snow_image = Image.create_empty(SNOW_BANDS, 1, false, Image.FORMAT_RF)
	_snow_texture = ImageTexture.create_from_image(_snow_image)
	RenderingServer.global_shader_parameter_set(&"snow_bands", _snow_texture)
	states = SeasonWeather.states(Season.current)
	jump_to(target_state)
	Season.changed.connect(_on_season_changed)


## The same kind of weather goes on, as warm and as white as the new season.
func _on_season_changed(id: StringName) -> void:
	states = SeasonWeather.states(id)
	_mix()
	_lay_snow()


func _process(delta: float) -> void:
	_update_auto(delta)
	_update_weights(delta)
	_mix()
	_update_wind(delta)
	_update_wetness(delta)
	_update_snow(delta)
	_update_lightning(delta)
	burning.update(delta, current, below_deck(viewer_height()), Season.current, DayClock.sun_height())
	_publish_to_shaders()


func _mix() -> void:
	current.set_weighted_sum(states, weights)
	# Below high fog the sky is closed, whatever stands above it.
	current.cloud_cover = lerpf(current.cloud_cover, 1.0, below_deck(viewer_height()))


## 1 = under a closed deck of high fog, 0 = there is none or one stands above it.
func below_deck(height: float) -> float:
	return current.low_deck * smoothstep(deck_top, lerpf(deck_base, deck_top, 0.4), height * climate_share)


## Blend to a state over blend_seconds.
func change_to(id: StringName) -> void:
	target_state = id
	var fair: bool = SeasonWeather.FAIR.has(id)
	_hold_left = randf_range(fair_seconds_min, fair_seconds_max) if fair else randf_range(poor_seconds_min, poor_seconds_max)
	_hold_left += blend_seconds
	state_changed.emit(id)


## Switch at once, with the ground already as wet as it would become.
func jump_to(id: StringName) -> void:
	for key: StringName in states:
		weights[key] = 1.0 if key == id else 0.0
	change_to(id)
	_mix()
	wetness = 1.0 if current.precipitation > 0.3 else 0.0
	_lay_snow()


func _lay_snow() -> void:
	for i: int in SNOW_BANDS:
		var height: float = _band_height(i)
		_snow[i] = 1.0 if snowfall_at(height) > 0.3 else _lasting_snow(height)


## Snow that does not melt in this season.
func _lasting_snow(height: float) -> float:
	var kept: float = SeasonWeather.lying_snow(Season.current, height * climate_share)
	return kept if is_inf(snow_line) else maxf(kept, smoothstep(snow_line - 4.0, snow_line + 4.0, height))


## Same, but the snow on the ground stays.
func keep_snow_and_jump_to(id: StringName) -> void:
	var before: PackedFloat32Array = _snow.duplicate()
	jump_to(id)
	_snow = before


## Used by the debug panel: mix states by hand.
func set_weight(id: StringName, value: float) -> void:
	auto_change = false
	target_state = &""
	weights[id] = value


## Heights in metres from outside, see climate_share.
func temperature_at(height: float) -> float:
	return _temperature(height * climate_share)


func _temperature(height: float) -> float:
	# Under clouds day and night differ less.
	var daily: float = 4.0 * cos((DayClock.hours - 15.0) / 24.0 * TAU) * (1.0 - 0.7 * smoothstep(0.5, 1.0, current.cloud_cover))
	var inversion: float = deck_inversion * current.low_deck * smoothstep(deck_base, deck_top, height)
	return current.temperature + daily + inversion - height * altitude_scale * lapse_rate / 100.0


## Share of the precipitation that falls as snow.
func snow_share_at(height: float) -> float:
	return smoothstep(1.8, 0.0, temperature_at(height))


func snowfall_at(height: float) -> float:
	return current.precipitation * snow_share_at(height) * _below_clouds(height)


func rainfall_at(height: float) -> float:
	return current.precipitation * (1.0 - snow_share_at(height)) * _below_clouds(height)


func _below_clouds(height: float) -> float:
	return 1.0 if is_inf(falls_below) else smoothstep(falls_below, falls_below - 300.0, height)


## Snow on the ground, 0 = bare, 1 = everything white.
func snow_cover_at(height: float) -> float:
	var at: float = clampf(height * climate_share / SNOW_TOP, 0.0, 1.0) * (SNOW_BANDS - 1)
	var low: int = mini(int(at), SNOW_BANDS - 2)
	return lerpf(_snow[low], _snow[low + 1], at - low)


func _band_height(band: int) -> float:
	return band * SNOW_TOP / (SNOW_BANDS - 1) / climate_share


## On a journey the camera is far above all weather; it then counts as this high.
var highest_eye: float = INF


func viewer_height() -> float:
	var camera: Camera3D = get_viewport().get_camera_3d()
	return minf(camera.global_position.y, highest_eye) if camera != null else 0.0


func _update_snow(delta: float) -> void:
	fallen_snow += snowfall_at(viewer_height()) * delta / snow_seconds
	for i: int in SNOW_BANDS:
		var height: float = _band_height(i)
		var warm: float = clampf((temperature_at(height) - 0.8) / 6.0, 0.0, 1.0) + rainfall_at(height) * 0.8
		# What the season keeps does not melt.
		var least: float = minf(_lasting_snow(height), _snow[i])
		_snow[i] = clampf(_snow[i] + delta * (snowfall_at(height) / snow_seconds - warm / melt_seconds), least, 1.0)


## A flash is one bright and one weaker pulse, never a flicker.
func _update_lightning(delta: float) -> void:
	_flash_age += delta
	flash = flash_share * _flash_strength * (exp(-_flash_age * 9.0 / flash_lasts) + 0.45 * exp(-absf(_flash_age / flash_lasts - 0.42) * 11.0))
	if current.lightning < 0.05:
		return
	_next_flash -= delta * current.lightning
	if _next_flash <= 0.0:
		_next_flash = randf_range(flash_pause_min, flash_pause_max)
		strike(randf_range(500.0, 4200.0))


## Lightning at this distance, now.
func strike(metres: float) -> void:
	_flash_age = 0.0
	_flash_strength = clampf(1.15 - metres / 4500.0, 0.15, 1.0)
	lightning_struck.emit(metres)


func _update_auto(delta: float) -> void:
	if not auto_change or target_state == &"":
		return
	# While the clock stands (on a journey) the weather waits too.
	if not DayClock.running:
		return
	_hold_left -= delta
	if _hold_left <= 0.0:
		var next: StringName = SeasonWeather.next(Season.current, target_state, viewer_height() * climate_share > mountain_weather_from, DayClock.april_hour())
		# Fog lifts when the sun gets to it, so it only comes by night and in the morning.
		change_to(&"fair" if next == &"valley_fog" and DayClock.sun_height() > fog_sun_height else next)


func _update_weights(delta: float) -> void:
	if target_state == &"":
		return
	for id: StringName in weights:
		var goal: float = 1.0 if id == target_state else 0.0
		weights[id] = move_toward(weights[id], goal, delta / blend_seconds)


func _update_wind(delta: float) -> void:
	var speed: float = wind_override if wind_override >= 0.0 else current.wind_speed
	_wind_seconds += delta
	var seconds: float = _wind_seconds
	speed *= lerpf(1.0, pass_wind, smoothstep(120.0, 330.0, viewer_height() * climate_share)) if wind_override < 0.0 else 1.0
	# Slow swells, so the wind breathes. The foehn comes in gusts.
	speed *= 1.0 + (0.22 * sin(seconds * 0.21) + 0.13 * sin(seconds * 0.57 + 1.3)) * (1.0 + 0.7 * current.foehn)
	var angle: float = lerp_angle(deg_to_rad(wind_direction_deg), deg_to_rad(foehn_direction_deg), current.foehn) + deg_to_rad(9.0 * sin(seconds * 0.083))
	wind = Vector2(sin(angle), -cos(angle)) * speed
	wind_travel += wind * delta


func _update_wetness(delta: float) -> void:
	if current.precipitation > 0.02:
		wetness = minf(wetness + delta * current.precipitation / soak_seconds, 1.0)
	else:
		wetness = maxf(wetness - delta * (1.0 + wind.length() * 0.1) / dry_seconds, 0.0)


func _publish_to_shaders() -> void:
	RenderingServer.global_shader_parameter_set(&"wind_vector", wind)
	RenderingServer.global_shader_parameter_set(&"wind_travel", wind_travel)
	RenderingServer.global_shader_parameter_set(&"wetness", wetness)
	for i: int in SNOW_BANDS:
		_snow_image.set_pixel(i, 0, Color(_snow[i], 0, 0))
	_snow_texture.update(_snow_image)
	RenderingServer.global_shader_parameter_set(&"rain_amount", rainfall_at(viewer_height()))
