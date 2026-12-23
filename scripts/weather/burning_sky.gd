class_name BurningSky
extends RefCounted
## Evenings and mornings on which the clouds catch fire. Every twilight draws
## once whether it may happen; then middle and high clouds, an open horizon and
## clean air decide how strong it gets. Owned by Weather, which asks for `strength`.

## How likely a twilight burns in each season, if there are clouds for it.
const CHANCE: Dictionary = {&"spring": 0.20, &"summer": 0.18, &"autumn": 0.34, &"winter": 0.24}
## Added when rain has washed the air, or with foehn.
const CLEAN_AIR_BONUS: float = 0.35
## Real seconds until the air is dusty again after rain.
const WASHED_SECONDS: float = 600.0
const WEAKEST: float = 0.65
## A twilight lies between these heights of the sun, degrees.
const TWILIGHT: float = 9.0
## How well each kind of cloud takes the light from below.
const TAKES_FIRE: Dictionary = {&"fleece": 1.0, &"mammatus": 1.0, &"foehn": 0.95, &"layered": 0.90, &"towers": 0.80, &"hat": 0.65, &"halo": 0.45}
## The wisps that hang in every open sky.
const WISPS: float = 0.60

## 0 = plain pastel twilight, 1 = the whole sky in flames.
var strength: float = 0.0
## -1 follows the weather. Otherwise fixed (debug panel, screenshots).
var override: float = -1.0

var _drawn: float = 0.0
var _may_draw: bool = true
var _washed: float = 0.0


func update(delta: float, weather: WeatherParams, below_deck: float, season: StringName, sun_height: float) -> void:
	_washed = 1.0 if weather.precipitation > 0.3 else maxf(_washed - delta / WASHED_SECONDS, 0.0)
	if absf(sun_height) > TWILIGHT:
		_may_draw = true
	elif _may_draw:
		_may_draw = false
		_drawn = randf_range(WEAKEST, 1.0) if randf() < chance(season, weather) else 0.0
	strength = (override if override >= 0.0 else _drawn) * readiness(weather, below_deck)


func chance(season: StringName, weather: WeatherParams) -> float:
	return CHANCE[season] + CLEAN_AIR_BONUS * maxf(weather.foehn, smoothstep(0.1, 0.5, _washed))


## Can this sky burn at all? Never under a closed cover, in rain or below high fog.
static func readiness(weather: WeatherParams, below_deck: float) -> float:
	var clouds: float = WISPS
	for kind: StringName in TAKES_FIRE:
		clouds = maxf(clouds, float(weather.get(kind)) * TAKES_FIRE[kind])
	return clouds * (1.0 - smoothstep(0.55, 0.85, weather.cloud_cover)) * (1.0 - below_deck) \
			* (1.0 - smoothstep(0.05, 0.3, weather.precipitation)) * (1.0 - smoothstep(0.006, 0.02, weather.fog_density) * 0.7)
