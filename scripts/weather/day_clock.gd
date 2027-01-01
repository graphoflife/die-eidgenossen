extends Node
## Autoload "DayClock". Owns the time of day and nothing else.
## Hours are true solar time, as on a sundial: the sun is highest at 12.

## The day for which animals, lamps and mist were set, see april_hour().
const APRIL_DAY: int = 114

signal hour_changed(hour: int)

@export var start_hour: float = 6.8
## Real minutes for one game day.
@export var minutes_per_day: float = 24.0
@export var running: bool = true

var hours: float = start_hour


func _process(delta: float) -> void:
	if running and not Reading.holds_time():
		var later: float = hours + delta * 24.0 / (minutes_per_day * 60.0)
		if later >= 24.0:
			Season.next_day()
		set_hours(later)


func set_hours(value: float) -> void:
	var before: int = int(hours)
	hours = fposmod(value, 24.0)
	if int(hours) != before:
		hour_changed.emit(int(hours))


func as_text() -> String:
	return "%02d:%02d" % [int(hours), int(fmod(hours, 1.0) * 60.0)]


## Height of the sun above level land, degrees. Negative at night.
func sun_height() -> float:
	return rad_to_deg(asin(clampf(SunPath.sun(hours).y, -1.0, 1.0)))


func sunrise() -> float:
	return 12.0 - SunPath.half_day(Season.day)


func sunset() -> float:
	return 12.0 + SunPath.half_day(Season.day)


## The hour in mid April with as much daylight as now. Animals, lamps and mist
## were set for April; read through this they keep to the sun in every season.
func april_hour() -> float:
	var april: float = SunPath.half_day(APRIL_DAY)
	var today: float = SunPath.half_day(Season.day)
	var from_noon: float = absf(hours - 12.0)
	var there: float = from_noon / today * april if from_noon < today \
			else remap(from_noon, today, 12.0, april, 12.0)
	return 12.0 + there * signf(hours - 12.0)
