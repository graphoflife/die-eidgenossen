class_name SeasonWeather
extends RefCounted
## What the weather of each season is like: temperatures, which weather follows
## which, and the snow that lies all season. Data only; the state is in Weather.

## Weather that stays long. Everything else is a short event.
const FAIR: Array[StringName] = [&"clear", &"fair", &"fleecy_rows", &"broken_layers", &"mountain_hat", &"foehn", &"high_fog"]
## Weather that only comes between these hours of an April day, see DayClock.april_hour().
const HOURS: Dictionary = {&"storm_towers": [12.0, 18.0], &"thunderstorm": [12.0, 24.0]}

## The same in all seasons.
const STATES: Dictionary = {
	&"clear": {cloud_cover = 0.20, wind_speed = 2.6, haze_density = 0.00015},
	&"fair": {cloud_cover = 0.46, wind_speed = 3.6, haze_density = 0.00019},
	&"overcast": {cloud_cover = 0.85, wind_speed = 5.0, haze_density = 0.00045},
	&"rain": {cloud_cover = 1.0, precipitation = 0.85, wind_speed = 7.5, haze_density = 0.0015,
		fog_density = 0.002, fog_top = 60.0, lightning = 0.12, scraps = 0.85},
	&"thunderstorm": {cloud_cover = 1.0, precipitation = 1.0, wind_speed = 11.0, haze_density = 0.0020,
		fog_density = 0.002, fog_top = 60.0, lightning = 1.0, scraps = 1.0},
	&"snowfall": {cloud_cover = 1.0, precipitation = 0.5, wind_speed = 2.5, haze_density = 0.0035},
	&"blizzard": {cloud_cover = 1.0, precipitation = 1.0, wind_speed = 14.0, haze_density = 0.007,
		fog_density = 0.032, fog_top = 700.0},
	&"valley_fog": {cloud_cover = 0.18, wind_speed = 1.0, haze_density = 0.00042,
		fog_density = 0.017, fog_top = 44.0},
	# Only where a place asks for it: one sees a dozen steps.
	&"thick_fog": {cloud_cover = 0.75, wind_speed = 0.5, haze_density = 0.00045, fog_density = 0.135, fog_top = 75.0},
	# "Schaefchenwolken" on a calm day.
	&"fleecy_rows": {cloud_cover = 0.09, wind_speed = 2.4, haze_density = 0.00016, fleece = 1.0},
	# A thin veil before bad weather.
	&"sun_halo": {cloud_cover = 0.06, wind_speed = 3.2, haze_density = 0.00030, halo = 1.0},
	&"broken_layers": {cloud_cover = 0.50, wind_speed = 4.6, haze_density = 0.00030, layered = 1.0},
	# Warm, dry and gusty from the south, and one can see for a hundred kilometres.
	&"foehn": {cloud_cover = 0.05, wind_speed = 8.2, haze_density = 0.00006, foehn = 1.0},
	&"mountain_hat": {cloud_cover = 0.20, wind_speed = 4.2, haze_density = 0.00017, hat = 1.0},
	# Grey and still below, bright sun above.
	&"high_fog": {cloud_cover = 0.12, wind_speed = 1.2, haze_density = 0.00040, low_deck = 1.0},
	&"storm_towers": {cloud_cover = 0.22, wind_speed = 2.0, haze_density = 0.00026, towers = 1.0},
	&"after_storm": {cloud_cover = 0.05, wind_speed = 3.0, haze_density = 0.00018, mammatus = 1.0},
}
## °C in the valley, before the daily curve. Winter days stay near zero, so
## that nobody freezes in the hamlet.
const TEMPERATURES: Dictionary = {
	&"spring": {clear = 10.0, fair = 9.5, overcast = 7.0, rain = 4.0, thunderstorm = 7.0, snowfall = 0.0, blizzard = -1.0, valley_fog = 4.0, thick_fog = 4.0,
		fleecy_rows = 10.0, sun_halo = 9.0, broken_layers = 8.5, foehn = 16.0, mountain_hat = 10.0, high_fog = 5.0, storm_towers = 14.0, after_storm = 9.0},
	&"summer": {clear = 20.0, fair = 19.0, overcast = 15.0, rain = 12.0, thunderstorm = 14.0, snowfall = 0.0, blizzard = -1.0, valley_fog = 11.0, thick_fog = 11.0,
		fleecy_rows = 20.0, sun_halo = 19.0, broken_layers = 17.0, foehn = 25.0, mountain_hat = 20.0, high_fog = 13.0, storm_towers = 24.0, after_storm = 16.0},
	&"autumn": {clear = 10.0, fair = 9.5, overcast = 7.0, rain = 5.0, thunderstorm = 7.0, snowfall = 0.0, blizzard = -1.0, valley_fog = 5.0, thick_fog = 5.0,
		fleecy_rows = 10.0, sun_halo = 9.0, broken_layers = 8.0, foehn = 16.0, mountain_hat = 10.0, high_fog = 5.0, storm_towers = 14.0, after_storm = 9.0},
	&"winter": {clear = -0.5, fair = -0.5, overcast = -1.5, rain = 2.5, thunderstorm = 3.0, snowfall = -2.5, blizzard = -4.0, valley_fog = -2.5, thick_fog = -2.5,
		fleecy_rows = -0.5, sun_halo = -0.5, broken_layers = -1.0, foehn = 6.0, mountain_hat = -0.5, high_fog = -1.5, storm_towers = 2.0, after_storm = 1.0},
}
## What may follow each weather when it changes by itself; named twice = twice as likely.
const NEXT: Dictionary = {
	&"spring": {
		clear = [&"fair", &"fair", &"fleecy_rows", &"mountain_hat", &"foehn", &"valley_fog"], fair = [&"clear", &"clear", &"fleecy_rows", &"broken_layers", &"sun_halo"],
		fleecy_rows = [&"clear", &"fair", &"fair", &"sun_halo"], sun_halo = [&"overcast", &"clear", &"broken_layers"], broken_layers = [&"fair", &"clear", &"overcast"],
		foehn = [&"foehn", &"clear", &"overcast"], mountain_hat = [&"clear", &"fair"], high_fog = [&"clear"], storm_towers = [&"thunderstorm", &"fair"], after_storm = [&"clear", &"fair"],
		overcast = [&"rain", &"broken_layers", &"clear"], rain = [&"fair", &"clear", &"broken_layers", &"thunderstorm"],
		thunderstorm = [&"after_storm", &"clear"], snowfall = [&"fair", &"clear"], blizzard = [&"snowfall"], valley_fog = [&"clear", &"fleecy_rows"], thick_fog = [&"clear", &"fleecy_rows"]},
	&"summer": {
		clear = [&"fair", &"fair", &"fleecy_rows", &"mountain_hat"], fair = [&"clear", &"clear", &"fleecy_rows", &"storm_towers", &"storm_towers", &"broken_layers"],
		fleecy_rows = [&"clear", &"fair", &"storm_towers"], sun_halo = [&"overcast", &"clear"], broken_layers = [&"fair", &"clear", &"overcast"],
		foehn = [&"clear", &"overcast"], mountain_hat = [&"clear", &"fair", &"sun_halo"], high_fog = [&"clear"], storm_towers = [&"thunderstorm", &"thunderstorm", &"fair"], after_storm = [&"clear", &"fair"],
		overcast = [&"thunderstorm", &"rain", &"broken_layers"], rain = [&"fair", &"clear", &"broken_layers"],
		thunderstorm = [&"after_storm", &"after_storm", &"clear", &"rain"], snowfall = [&"fair"], blizzard = [&"snowfall"], valley_fog = [&"clear"], thick_fog = [&"clear"]},
	&"autumn": {
		clear = [&"fair", &"fleecy_rows", &"foehn", &"high_fog", &"mountain_hat", &"valley_fog"], fair = [&"clear", &"clear", &"fleecy_rows", &"broken_layers", &"sun_halo", &"valley_fog"],
		fleecy_rows = [&"clear", &"fair", &"sun_halo"], sun_halo = [&"overcast", &"foehn", &"clear"], broken_layers = [&"fair", &"clear", &"overcast"],
		foehn = [&"foehn", &"clear", &"overcast"], mountain_hat = [&"clear", &"fair"], high_fog = [&"clear", &"clear", &"fleecy_rows"], storm_towers = [&"thunderstorm"], after_storm = [&"clear", &"fair"],
		overcast = [&"rain", &"broken_layers", &"clear"], rain = [&"fair", &"broken_layers", &"valley_fog", &"high_fog"],
		thunderstorm = [&"after_storm", &"rain"], snowfall = [&"fair", &"clear"], blizzard = [&"snowfall"], valley_fog = [&"clear", &"fleecy_rows"], thick_fog = [&"clear", &"fleecy_rows"]},
	&"winter": {
		clear = [&"fair", &"fleecy_rows", &"high_fog", &"foehn", &"mountain_hat", &"valley_fog"], fair = [&"clear", &"clear", &"fleecy_rows", &"broken_layers", &"sun_halo"],
		fleecy_rows = [&"clear", &"fair", &"sun_halo"], sun_halo = [&"overcast", &"foehn", &"clear"], broken_layers = [&"fair", &"clear", &"overcast"],
		foehn = [&"clear", &"overcast"], mountain_hat = [&"clear", &"fair"], high_fog = [&"clear", &"clear", &"broken_layers"], storm_towers = [&"thunderstorm"], after_storm = [&"clear"],
		overcast = [&"snowfall", &"snowfall", &"broken_layers"], rain = [&"snowfall", &"fair"],
		thunderstorm = [&"snowfall"], snowfall = [&"clear", &"fair", &"broken_layers"], blizzard = [&"snowfall", &"clear"], valley_fog = [&"clear", &"fleecy_rows"], thick_fog = [&"clear", &"fleecy_rows"]},
}
## Laid over the table of the season high on the mountain, where it is quicker to turn.
const NEXT_MOUNTAIN: Dictionary = {
	overcast = [&"snowfall", &"snowfall", &"clear"], rain = [&"snowfall"], thunderstorm = [&"snowfall", &"blizzard"],
	snowfall = [&"blizzard", &"broken_layers", &"clear"], blizzard = [&"snowfall", &"fair"]}
const NEXT_MOUNTAIN_SUMMER: Dictionary = {
	overcast = [&"thunderstorm", &"rain", &"clear"], rain = [&"fair", &"thunderstorm"], snowfall = [&"fair"], blizzard = [&"fair"]}
## Snow that lies the whole season: [from this height some, from this height a closed cover, share in the valley].
const LYING_SNOW: Dictionary = {
	&"spring": [9000.0, 9001.0, 0.0], &"summer": [9000.0, 9001.0, 0.0],
	&"autumn": [385.0, 500.0, 0.0], &"winter": [0.0, 90.0, 0.80]}
## The heights above are for the usual day of the season. On each earlier day of
## autumn the snow begins this much higher: golden larches stand on bare ground.
const AUTUMN_SNOW_PER_DAY: float = 20.0


static func states(season: StringName) -> Dictionary:
	var result: Dictionary = {}
	for id: StringName in STATES:
		var params: WeatherParams = WeatherParams.create(STATES[id])
		params.temperature = TEMPERATURES[season][id]
		result[id] = params
	return result


static func next(season: StringName, now: StringName, on_mountain: bool, april_hour: float) -> StringName:
	var table: Dictionary = NEXT[season]
	if on_mountain:
		table = table.merged(NEXT_MOUNTAIN_SUMMER if season == &"summer" else NEXT_MOUNTAIN, true)
	var open: Array = (table[now] as Array).filter(func(id: StringName) -> bool: return comes_at(id, april_hour))
	return open.pick_random() if not open.is_empty() else &"fair"


static func comes_at(id: StringName, april_hour: float) -> bool:
	var hours: Array = HOURS.get(id, [0.0, 24.0])
	return april_hour >= hours[0] and april_hour <= hours[1]


## 0 = bare, 1 = everything white, at this height all season long.
static func lying_snow(season: StringName, height: float) -> float:
	var line: Array = LYING_SNOW[season]
	if season == &"autumn" and season == Season.current:
		height -= maxf((Season.DAYS[season] as Vector3i).y - Season.day, 0.0) * AUTUMN_SNOW_PER_DAY
	return lerpf(line[2], 1.0, smoothstep(line[0], line[1], height))
