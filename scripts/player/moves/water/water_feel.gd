class_name WaterFeel
extends RefCounted
## How cold lakes and rivers are at this time of the year, °C at the surface.
## Our estimates for a lake at the foot of the Alps.

const SURFACE: Array[float] = [8.0, 20.0, 13.0, 4.5]


static func temperature() -> float:
	return Season.pick(SURFACE[0], SURFACE[1], SURFACE[2], SURFACE[3])
