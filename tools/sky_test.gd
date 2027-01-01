extends Node
## Open tools/sky_test.tscn and press F6. Checks that every weather can come
## by itself, at the right season and hour, that it blends without a jump, and
## that high fog lies between valley and summit. Also works with --headless.

## Weather that only comes where a place asks for it.
const ON_CALL: Array[StringName] = [&"thick_fog"]
const BLEND: float = 1.0
## A field may change by at most this share of its way in one frame.
const LARGEST_JUMP: float = 0.25
const SEASONS: Array[StringName] = [&"spring", &"summer", &"autumn", &"winter"]

var _failures: int = 0


func _ready() -> void:
	var main: Node = (load("res://scenes/entlebuch_1478.tscn") as PackedScene).instantiate()
	add_child(main)
	Weather.auto_change = false
	DayClock.running = false
	DayClock.set_hours(12.0)
	await get_tree().process_frame
	_test_tables()
	_test_reach()
	_test_hours()
	_test_panel(main)
	_test_high_fog()
	_test_hat(main)
	_test_burning_sky()
	_test_bright_nights(main)
	_test_haze_comes_along(main)
	await _test_blends()
	print("sky test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


## Whoever flies far away from the middle of the land still has haze before the eyes.
func _test_haze_comes_along(main: Node) -> void:
	var eye := Camera3D.new()
	main.add_child(eye)
	var before: Camera3D = get_viewport().get_camera_3d()
	eye.make_current()
	eye.global_position = Vector3(19000.0, 1600.0, -24000.0)
	var quad := main.find_children("FogQuad", "MeshInstance3D", true, false)[0] as MeshInstance3D
	quad.get_parent().call("_update")
	_check("the haze comes along", quad.global_position.distance_to(eye.global_position) < 1.0, str(quad.global_position))
	before.make_current()
	eye.free()


## The brighter dusk and night change nothing by day, and make no jump on the way through the evening.
func _test_bright_nights(main: Node) -> void:
	var sky: Node = main.find_children("*", "", true, false).filter(func(node: Node) -> bool: return "bright_nights" in node)[0]
	var chosen: int = sky.get("bright_nights")
	var night: Array[float] = []
	for way: int in 3:
		var other: int = 0
		var largest: float = 0.0
		var before: float = -1.0
		var hours: float = 12.0
		while hours < 23.0:
			DayClock.set_hours(hours)
			sky.set("bright_nights", 0)
			sky.call("_update")
			var usual: Array = _light(sky)
			sky.set("bright_nights", way)
			sky.call("_update")
			var now: Array = _light(sky)
			other += int(DayClock.sun_height() > 8.0 and now != usual)
			var sum: float = now[0].get_luminance() * now[1] + now[2] * 0.3 + now[3] * 0.3
			largest = maxf(largest, absf(sum - before) if before >= 0.0 else 0.0)
			before = sum
			hours += 0.05
		night.append((_light(sky)[0] as Color).get_luminance())
		_check("bright nights %d: the day stays as it was" % way, other == 0, "%d moments differ" % other)
		_check("bright nights %d: the evening comes evenly" % way, largest < 0.12, "at most %.3f in three minutes" % largest)
	DayClock.set_hours(DayClock.sunset() + 0.3)
	sky.call("_update")
	_check("the light after sunset costs no shadows", (sky.get_node(^"Sun") as DirectionalLight3D).visible and not (sky.get_node(^"Sun") as DirectionalLight3D).shadow_enabled, "")
	sky.set("_outdoors", 0.0)
	sky.call("_update")
	var indoors: Array = _light(sky)
	sky.set("bright_nights", 0)
	sky.call("_update")
	_check("in a room dusk stays as it was", indoors.slice(0, 5) == _light(sky).slice(0, 5), "%s" % [indoors])
	sky.set("_outdoors", 1.0)
	_check("each step is brighter at night", night[0] < night[1] and night[1] < night[2], "%s" % [night])
	sky.set("bright_nights", chosen)
	DayClock.set_hours(12.0)


## Light from all sides and its strength, sun, moon, exposure, where the sun shines from.
func _light(sky: Node) -> Array:
	var sun: DirectionalLight3D = sky.get_node(^"Sun")
	var moon: DirectionalLight3D = sky.get_node(^"Moon")
	var air: Environment = (sky.get_node(^"WorldEnvironment") as WorldEnvironment).environment
	return [air.ambient_light_color, air.ambient_light_energy, sun.light_energy if sun.visible else 0.0, moon.light_energy if moon.visible else 0.0,
			air.tonemap_exposure, sun.light_color, sun.global_basis.z]


func _test_tables() -> void:
	var missing: Array[String] = []
	for season: StringName in SEASONS:
		for id: StringName in SeasonWeather.STATES:
			if not (SeasonWeather.TEMPERATURES[season] as Dictionary).has(id):
				missing.append("%s in %s has no temperature" % [id, season])
			for next: StringName in (SeasonWeather.NEXT[season] as Dictionary).get(id, [&"nothing"]):
				if not SeasonWeather.STATES.has(next):
					missing.append("%s in %s leads to %s" % [id, season, next])
	_check("every weather is complete in every season", missing.is_empty(), ", ".join(missing))


## Follows the tables from clear weather.
func _test_reach() -> void:
	var seen_ever: Dictionary = {}
	var by_season: Dictionary = {}
	for season: StringName in SEASONS:
		var seen: Dictionary = {}
		var open: Array[StringName] = [&"clear"]
		while not open.is_empty():
			var id: StringName = open.pop_back()
			if seen.has(id):
				continue
			seen[id] = true
			seen_ever[id] = true
			for on_mountain: bool in [false, true]:
				for try: int in 60:
					open.append(SeasonWeather.next(season, id, on_mountain, 15.0))
		by_season[season] = seen
	var never: Array = SeasonWeather.STATES.keys().filter(func(id: StringName) -> bool: return not seen_ever.has(id) and id not in ON_CALL)
	_check("every weather comes by itself", never.is_empty(), "never: %s" % [never])
	_check("high fog belongs to autumn and winter", by_season.autumn.has(&"high_fog") and by_season.winter.has(&"high_fog")
			and not by_season.summer.has(&"high_fog") and not by_season.spring.has(&"high_fog"), "")
	_check("thunder clouds build up in summer only", by_season.summer.has(&"storm_towers") and not by_season.winter.has(&"storm_towers"), "")


func _test_hours() -> void:
	var early: int = 0
	var late: int = 0
	for try: int in 300:
		early += int(SeasonWeather.next(&"summer", &"fair", false, 8.0) == &"storm_towers")
		late += int(SeasonWeather.next(&"summer", &"fair", false, 15.0) == &"storm_towers")
	_check("thunder clouds grow in the afternoon", early == 0 and late > 0, "%d in the morning, %d in the afternoon of 300" % [early, late])


func _test_panel(main: Node) -> void:
	var texts: Array[String] = []
	for button: Node in main.get_node("DebugPanel").find_children("*", "Button", true, false):
		texts.append((button as Button).text)
	var missing: Array = Weather.states.keys().filter(func(id: StringName) -> bool: return not texts.has(String(id).capitalize()))
	_check("the F1 panel offers every weather", missing.is_empty(), "missing: %s" % [missing])
	for button: Node in main.get_node("DebugPanel").find_children("*", "Button", true, false):
		if (button as Button).text == "Red evening now":
			(button as Button).pressed.emit()
	Weather.burning.update(0.1, Weather.current, 0.0, &"spring", DayClock.sun_height())
	_check("one button shows the burning sky", Weather.burning.strength > 0.9 and DayClock.sun_height() < 6.0,
			"strength %.2f, sun at %.1f degrees" % [Weather.burning.strength, DayClock.sun_height()])
	Weather.burning.override = -1.0


func _test_high_fog() -> void:
	Weather.jump_to(&"high_fog")
	_check("high fog closes the sky over Lake Lucerne, the pass stands above it", Weather.below_deck(10.0) > 0.99 and Weather.below_deck(1164.0) < 0.01,
			"%.2f at the lake, %.2f on the pass" % [Weather.below_deck(10.0), Weather.below_deck(1164.0)])
	_check("Rigi and Pilatus stand above it", Weather.below_deck(434.0 * 0.5) > 0.99 and Weather.below_deck(1360.0) < 0.01, "upper edge at %d m" % int(Weather.deck_top / Weather.climate_share))


func _test_hat(main: Node) -> void:
	Weather.jump_to(&"mountain_hat")
	var hats: Array[Node] = main.find_children("*", "MountainHat", true, false)
	_check("one mountain wears the hat", hats.size() == 1 and (hats[0] as Node3D).position.y > 150.0,
			"at %s" % [(hats[0] as Node3D).position.round() if not hats.is_empty() else Vector3.ZERO])


## A thousand evenings with changing weather, as the tables would bring them.
func _test_burning_sky() -> void:
	var share: Dictionary = {}
	for season: StringName in SEASONS:
		var sky := BurningSky.new()
		var states: Dictionary = SeasonWeather.states(season)
		var id: StringName = &"clear"
		var burnt: int = 0
		for evening: int in 1000:
			for change: int in 3:
				id = SeasonWeather.next(season, id, false, 15.0)
				sky.update(240.0, states[id], states[id].low_deck, season, 30.0)
			sky.update(0.1, states[id], states[id].low_deck, season, 5.0)
			burnt += int(sky.strength > 0.35)
		share[season] = burnt / 10.0
	_check("some evenings burn, most do not", share.values().all(func(percent: float) -> bool: return percent > 6.0 and percent < 45.0), "percent %s" % [share])
	_check("most often in autumn", share.autumn > share.spring and share.autumn > share.summer, "")
	var closed: Array = [&"overcast", &"rain", &"thunderstorm", &"blizzard"].filter(
			func(id: StringName) -> bool: return BurningSky.readiness(SeasonWeather.states(&"spring")[id], 0.0) > 0.01)
	_check("a closed cover never burns", closed.is_empty() and BurningSky.readiness(SeasonWeather.states(&"autumn")[&"high_fog"], 1.0) < 0.01, "%s" % [closed])


func _test_blends() -> void:
	Weather.blend_seconds = BLEND
	for id: StringName in SeasonWeather.STATES:
		if id == &"clear":
			continue
		Weather.jump_to(&"clear")
		await get_tree().process_frame
		Weather.change_to(id)
		var goal: WeatherParams = Weather.states[id]
		var worst: float = 0.0
		var before: Dictionary = _values()
		var way: Dictionary = {}
		for field: StringName in WeatherParams.FIELDS:
			way[field] = absf(float(goal.get(field)) - float(Weather.states[&"clear"].get(field)))
		var left: float = BLEND * 3.0
		while left > 0.0 and Weather.weights[id] < 1.0:
			await get_tree().process_frame
			var delta: float = minf(get_process_delta_time(), BLEND)
			left -= delta
			var now: Dictionary = _values()
			for field: StringName in WeatherParams.FIELDS:
				# The cover also depends on where the camera stands, see below_deck().
				if way[field] > 0.0001 and field != &"cloud_cover":
					worst = maxf(worst, absf(now[field] - before[field]) / way[field] - 2.0 * delta / BLEND)
			before = now
		var arrived: bool = Weather.weights[id] >= 1.0 and is_equal_approx(Weather.current.wind_speed, goal.wind_speed)
		_check("clear turns into %s" % id, arrived and worst < LARGEST_JUMP, "largest jump %.2f" % worst)


func _values() -> Dictionary:
	var result: Dictionary = {}
	for field: StringName in WeatherParams.FIELDS:
		result[field] = float(Weather.current.get(field))
	return result


func _check(what: String, passed: bool, detail: String) -> void:
	print("%s  %s  (%s)" % ["ok  " if passed else "FAIL", what, detail])
	if not passed:
		_failures += 1
