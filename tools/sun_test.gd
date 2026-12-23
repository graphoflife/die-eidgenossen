extends Node
## Open tools/sun_test.tscn and press F6. Compares the way of the sun with what
## holds for the real one at this latitude, and prints it for every season.

## Place, Swiss coordinates, latitude and longitude as published.
const PLACES: Array[Array] = [["Bern", Vector2(600000, 200000), 46.951, 7.439], ["Lucerne", Vector2(666050, 211500), 47.05, 8.31], ["Lugano", Vector2(717100, 95900), 46.00, 8.95]]

var _failures: int = 0


func _ready() -> void:
	for place: Array in PLACES:
		SunPath.stand_at(place[1])
		_check("%s lies at %.2f N %.2f E" % [place[0], SunPath.latitude, SunPath.longitude], absf(SunPath.latitude - place[2]) < 0.03 and absf(SunPath.longitude - place[3]) < 0.03)
	SunPath.stand_at_home()
	for season: StringName in Season.SHARES:
		Season.use(season)
		var half: float = SunPath.half_day(Season.day)
		var rise: Vector3 = SunPath.sun(12.0 - half)
		var noon: Vector3 = SunPath.sun(12.0)
		var set_at: Vector3 = SunPath.sun(12.0 + half)
		print("%s: rises %s at %.0f deg, noon height %.1f deg, sets %s at %.0f deg" % [season, _clock(12.0 - half), _compass(rise), rad_to_deg(asin(noon.y)), _clock(12.0 + half), _compass(set_at)])
		_check("%s: east in the morning, south at noon, west in the evening" % season, rise.x > 0.5 and noon.z > 0.0 and absf(noon.x) < 0.02 and set_at.x < -0.5)
		_check("%s: highest at noon, as latitude and season say" % season, absf(rad_to_deg(asin(noon.y)) - (90.0 - SunPath.latitude + SunPath.declination_on(Season.day))) < 0.05)
		var by_north: bool = _compass(rise) < 90.0
		_check("%s: rises on the right side of east" % season, by_north == (season in [&"spring", &"summer"]))
	_check("summer days are much longer than winter days", SunPath.half_day(191) - SunPath.half_day(24) > 3.0)
	_test_days()
	SunPath.stand_at(Vector2(750000, 211500))
	Season.use(&"spring")
	_check("further east the sun is ahead", SunPath.sun(12.0).x < 0.0)
	print("sun test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _test_days() -> void:
	Season.use(&"spring")
	var before: float = DayClock.sunrise()
	DayClock.set_hours(23.99)
	DayClock._process(DayClock.minutes_per_day * 60.0 * 0.02)
	_check("at midnight a new day begins, the sun rises a little earlier in spring", Season.day == 115 and DayClock.hours < 1.0 and DayClock.sunrise() < before - 0.01 and DayClock.sunrise() > before - 0.06)
	for i: int in 200:
		Season.next_day()
	_check("spring ends with its last day and stays spring", Season.day == 151 and Season.current == &"spring")
	_check("longest and shortest day of the year", SunPath.half_day(172) > SunPath.half_day(150) and SunPath.half_day(172) > SunPath.half_day(200) and SunPath.half_day(-9) < SunPath.half_day(20))
	Season.use(&"spring")
	_check("old calendar in 1478: %s" % Season.date_text(), Season.date_text() == "15 April")


## Degrees from north over east.
func _compass(at: Vector3) -> float:
	return fposmod(rad_to_deg(atan2(at.x, -at.z)), 360.0)


func _clock(hours: float) -> String:
	return "%02d:%02d" % [int(hours), int(fmod(hours, 1.0) * 60.0)]


func _check(what: String, good: bool) -> void:
	_failures += int(not good)
	print("%s  %s" % ["ok  " if good else "FAIL", what])
