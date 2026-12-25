class_name LabSkyPage
extends MenuPage
## Sky and weather of the lab. Everything shows at once behind the menu. The first
## weather is none: the even light of the lab.

const LAB: StringName = &"lab_light"
const WEATHERS: Array[StringName] = [LAB, &"clear", &"fair", &"overcast", &"valley_fog", &"rain", &"thunderstorm", &"snowfall", &"blizzard", &"foehn"]
const TIMES: Array[StringName] = [&"dawn", &"morning", &"noon", &"afternoon", &"dusk", &"night"]
## At dawn and dusk the sun stands so high, degrees.
const LOW_SUN: float = 2.5

var _light: LabLight
var _rows: Array[MenuValue] = []


func _init(light: LabLight) -> void:
	super()
	_light = light
	hints = [[[&"ui_left", &"ui_right"], "hint.choose"], [&"ui_cancel", "hint.back"]]


func _fill() -> void:
	heading("menu.light")
	_row("map.weather", "weather.", WEATHERS, _weather_now, func(id: StringName) -> void:
		if id == LAB:
			_light.to_lab()
		else:
			_light.use_weather(id))
	_row("lab.time_of_day", "time.", TIMES, _time_now, func(id: StringName) -> void: _light.use_hour(hour_of(id)))
	_row("map.season", "season.", Season.SHARES.keys(), func() -> StringName: return Season.current, func(id: StringName) -> void:
		# Dusk stays dusk, though it comes earlier in winter.
		var time: StringName = _time_now()
		_light.use_season(id)
		if time in [&"dawn", &"dusk"]:
			_light.use_hour(hour_of(time)))
	space(20.0)
	choice("lab.light_back", func() -> void:
		_light.to_lab()
		_show(), Ink.TEXT)


func _row(title: String, prefix: String, ids: Array, now: Callable, does: Callable) -> void:
	var row: MenuValue = MenuValue.words_of(title, ids.map(func(id: StringName) -> String: return prefix + id), ids, now.call())
	row.set_meta(&"now", now)
	row.moved.connect(func(id: StringName) -> void:
		does.call(id)
		_show())
	column.add_child(row)
	_rows.append(row)


## One choice can change what the others say.
func _show() -> void:
	for row: MenuValue in _rows:
		row.value = (row.get_meta(&"now") as Callable).call()
		row.queue_redraw()


func _weather_now() -> StringName:
	if not _light.is_wanted():
		return LAB
	return Weather.target_state if Weather.target_state in WEATHERS else &"clear"


func _time_now() -> StringName:
	var best: StringName = TIMES[0]
	for id: StringName in TIMES:
		if _apart(hour_of(id)) < _apart(hour_of(best)):
			best = id
	return best


static func _apart(hour: float) -> float:
	return absf(wrapf(hour - DayClock.hours, -12.0, 12.0))


## Dawn and dusk are when the sun of this season stands low.
static func hour_of(id: StringName) -> float:
	match id:
		&"morning": return 9.0
		&"noon": return 12.0
		&"afternoon": return 15.0
		&"night": return 23.0
	var step: float = 0.05 if id == &"dawn" else -0.05
	var hour: float = 0.0 if id == &"dawn" else 23.9
	while absf(hour - 12.0) > 0.1 and rad_to_deg(asin(SunPath.sun(hour).y)) < LOW_SUN:
		hour += step
	return hour
