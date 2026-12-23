class_name SunPath
extends RefCounted
## Where sun and moon stand at an hour of true solar time, on every day of the year.
## x = east, y = up, -z = north. Reads the day from Season; knows on which spot of the
## earth the current place lies, see stand_at().

## Lucerne. DayClock counts its solar time; further east the sun is ahead.
const HOME_LATITUDE: float = 47.05
const HOME_LONGITUDE: float = 8.31
## The air lifts the sun, and its upper edge counts: so far below the horizon it rises.
const RISES_AT: float = -0.83
## Tilt of the earth around 1478, degrees.
const TILT: float = 23.50
## A nearly full moon stands roughly opposite: high in winter, low in summer.
const MOON_DECLINATION: Dictionary = {&"spring": 4.0, &"summer": -15.0, &"autumn": 12.0, &"winter": 20.0}
const MOON_LAG: float = 0.93  ## 1 = exactly opposite the sun


static var latitude: float = HOME_LATITUDE
static var longitude: float = HOME_LONGITUDE


## Swiss coordinates LV03 to degrees, with swisstopo's published approximation.
static func stand_at(swiss: Vector2) -> void:
	var y: float = (swiss.x - 600000.0) / 1000000.0
	var x: float = (swiss.y - 200000.0) / 1000000.0
	longitude = (2.6779094 + 4.728982 * y + 0.791484 * y * x + 0.1306 * y * x * x - 0.0436 * y * y * y) * 100.0 / 36.0
	latitude = (16.9023892 + 3.238272 * x - 0.270978 * y * y - 0.002528 * x * x - 0.0447 * y * y * x - 0.0140 * x * x * x) * 100.0 / 36.0


## For places that are not on the big map.
static func stand_at_home() -> void:
	latitude = HOME_LATITUDE
	longitude = HOME_LONGITUDE


static func sun(hours: float) -> Vector3:
	return _direction(_hour_angle(hours), deg_to_rad(declination_on(Season.day)))


static func moon(hours: float) -> Vector3:
	return _direction(_hour_angle(hours) + PI * MOON_LAG, deg_to_rad(MOON_DECLINATION[Season.current]))


## Height of the sun over the equator, degrees, on a day counted from 1 January.
static func declination_on(day: int) -> float:
	return TILT * sin(TAU * (day + 284.0) / 365.25)


## 0 = the sun stands in the south. Four minutes for each degree of longitude.
static func _hour_angle(hours: float) -> float:
	return (hours - 12.0) / 24.0 * TAU + deg_to_rad(longitude - HOME_LONGITUDE)


## Hours from sunrise to noon, on level land.
static func half_day(day: int) -> float:
	var lat: float = deg_to_rad(latitude)
	var declination: float = deg_to_rad(declination_on(day))
	return acos((sin(deg_to_rad(RISES_AT)) - sin(lat) * sin(declination)) / (cos(lat) * cos(declination))) / TAU * 24.0


static func _direction(hour_angle: float, declination: float) -> Vector3:
	var lat: float = deg_to_rad(latitude)
	var east: float = -cos(declination) * sin(hour_angle)
	var up: float = sin(lat) * sin(declination) + cos(lat) * cos(declination) * cos(hour_angle)
	var north: float = cos(lat) * sin(declination) - sin(lat) * cos(declination) * cos(hour_angle)
	return Vector3(east, up, -north).normalized()
