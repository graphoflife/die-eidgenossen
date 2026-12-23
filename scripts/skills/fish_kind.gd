class_name FishKind
extends RefCounted
## One kind of fish: where and when it bites, how its bite looks on the float,
## how it fights and what it looks like. All of them lived in Lake Lucerne, the
## Reuss or their brooks before 1800. Sources: docs/SKILLS.md.

enum Bait {WORM, HOPPER, BREAD, MINNOW}
## What betrays the fish on the water.
enum Sign {RINGS, BUBBLES, FRY, SHADOW}
## How the float moves; see FishBite.
enum Bite {YANK, DIPS, WANDER, LIFT, TREMBLE, RATTLE, SINK}

const BAIT_NAMES: Array[String] = ["worm", "grasshopper", "bread", "small fish"]

var id: StringName
var gsw: String
var english: String
## Kilos: small, big, and the rare old one.
var least: float
var most: float
var legend: float
## Lake and pond, river, brook: how common, 0-1.
var waters: Vector3
## Liking for each bait, 0-1.
var baits: Array[float]
## How well it bites at dawn, by day, at dusk, at night.
var hours: Vector4
## Rain and dark sky: 1 = much better, -1 = much worse.
var likes_rain: float
var shows: Sign
var bite: Bite
## Pull of a middling one.
var power: float
## Share of its time that it runs, leaps and dives.
var runs: float
var leaps: float
var dives: float
## Pull that tears the hook out, for soft mouths; 1 = none.
var mouth: float
## Colours of back, flank and belly, fins; pattern: 0 none, 1 dots, 2 bars, 3 pale spots.
var back: Color
var flank: Color
var belly: Color
var fins: Color
var pattern: int
## Height of the body by its length.
var deep: float


static var _all: Array[FishKind] = []


static func all() -> Array[FishKind]:
	if _all.is_empty():
		_add(&"trout", "Forälle", "trout", [0.25, 2.4, 9.5], Vector3(0.7, 1.0, 1.0), [0.8, 1.0, 0.1, 0.7], Vector4(1.0, 0.45, 1.0, 0.3), 0.8,
				Sign.RINGS, Bite.YANK, 1.05, [0.42, 0.30, 0.0], 1.0,
				[Color(0.20, 0.19, 0.09), Color(0.62, 0.50, 0.24), Color(0.82, 0.74, 0.50), Color(0.52, 0.36, 0.14)], 1, 0.225)
		_add(&"perch", "Egli", "perch", [0.10, 0.9, 1.9], Vector3(1.0, 0.4, 0.0), [1.0, 0.4, 0.1, 0.8], Vector4(0.7, 1.0, 0.7, 0.05), 0.0,
				Sign.FRY, Bite.DIPS, 0.62, [0.30, 0.0, 0.12], 1.0,
				[Color(0.17, 0.22, 0.08), Color(0.52, 0.55, 0.22), Color(0.80, 0.78, 0.58), Color(0.86, 0.22, 0.06)], 2, 0.29)
		_add(&"pike", "Hächt", "pike", [1.0, 6.5, 15.0], Vector3(0.5, 0.25, 0.0), [0.1, 0.05, 0.0, 1.0], Vector4(0.8, 0.9, 0.6, 0.05), 0.2,
				Sign.SHADOW, Bite.WANDER, 1.35, [0.40, 0.08, 0.16], 1.0,
				[Color(0.13, 0.19, 0.08), Color(0.34, 0.42, 0.17), Color(0.80, 0.77, 0.56), Color(0.50, 0.30, 0.12)], 3, 0.165)
		_add(&"tench", "Schleie", "tench", [0.4, 2.2, 4.0], Vector3(0.7, 0.05, 0.0), [1.0, 0.1, 0.9, 0.0], Vector4(1.0, 0.25, 0.9, 0.5), 0.3,
				Sign.BUBBLES, Bite.LIFT, 0.95, [0.14, 0.0, 0.42], 1.0,
				[Color(0.12, 0.16, 0.06), Color(0.36, 0.36, 0.11), Color(0.66, 0.54, 0.20), Color(0.14, 0.15, 0.08)], 0, 0.30)
		_add(&"whitefish", "Balche", "whitefish", [0.3, 1.2, 2.6], Vector3(0.7, 0.0, 0.0), [0.6, 0.8, 0.4, 0.0], Vector4(0.8, 0.3, 1.0, 0.3), 0.4,
				Sign.RINGS, Bite.TREMBLE, 0.60, [0.34, 0.0, 0.0], 0.72,
				[Color(0.24, 0.34, 0.38), Color(0.72, 0.76, 0.74), Color(0.92, 0.91, 0.86), Color(0.42, 0.46, 0.46)], 0, 0.22)
		_add(&"grayling", "Äsche", "grayling", [0.3, 1.1, 2.0], Vector3(0.0, 1.0, 0.5), [0.7, 1.0, 0.1, 0.0], Vector4(0.7, 0.9, 0.9, 0.05), 0.2,
				Sign.RINGS, Bite.TREMBLE, 0.80, [0.38, 0.10, 0.0], 0.80,
				[Color(0.24, 0.26, 0.24), Color(0.62, 0.62, 0.52), Color(0.86, 0.84, 0.74), Color(0.50, 0.22, 0.26)], 1, 0.225)
		_add(&"chub", "Alet", "chub", [0.3, 1.8, 3.6], Vector3(0.6, 0.9, 0.2), [0.7, 0.8, 1.0, 0.5], Vector4(0.7, 1.0, 0.8, 0.1), -0.1,
				Sign.RINGS, Bite.YANK, 0.85, [0.34, 0.0, 0.14], 1.0,
				[Color(0.22, 0.23, 0.14), Color(0.62, 0.60, 0.42), Color(0.86, 0.82, 0.66), Color(0.66, 0.26, 0.12)], 0, 0.235)
		_add(&"barbel", "Barbe", "barbel", [0.6, 2.8, 5.5], Vector3(0.0, 0.9, 0.0), [1.0, 0.1, 0.8, 0.1], Vector4(0.8, 0.3, 1.0, 0.8), 0.6,
				Sign.BUBBLES, Bite.RATTLE, 1.20, [0.32, 0.0, 0.36], 1.0,
				[Color(0.26, 0.22, 0.11), Color(0.60, 0.47, 0.22), Color(0.86, 0.80, 0.62), Color(0.68, 0.34, 0.16)], 0, 0.195)
		_add(&"burbot", "Trüsche", "burbot", [0.3, 1.6, 3.8], Vector3(0.6, 0.4, 0.1), [0.9, 0.0, 0.1, 0.9], Vector4(0.2, 0.02, 0.35, 1.0), 0.5,
				Sign.BUBBLES, Bite.SINK, 0.70, [0.10, 0.0, 0.46], 1.0,
				[Color(0.17, 0.13, 0.07), Color(0.42, 0.33, 0.16), Color(0.76, 0.68, 0.48), Color(0.30, 0.22, 0.11)], 3, 0.175)
	return _all


static func named(name: StringName) -> FishKind:
	for kind: FishKind in all():
		if kind.id == name:
			return kind
	return null


static func _add(name: StringName, swiss: String, in_english: String, kilos: Array[float], where: Vector3, liking: Array[float], when: Vector4, rain: float,
		seen: Sign, how: Bite, pull: float, fight: Array[float], soft: float, paint: Array[Color], drawn: int, high: float) -> void:
	var kind := FishKind.new()
	kind.id = name
	kind.gsw = swiss
	kind.english = in_english
	kind.least = kilos[0]
	kind.most = kilos[1]
	kind.legend = kilos[2]
	kind.waters = where
	kind.baits = liking
	kind.hours = when
	kind.likes_rain = rain
	kind.shows = seen
	kind.bite = how
	kind.power = pull
	kind.runs = fight[0]
	kind.leaps = fight[1]
	kind.dives = fight[2]
	kind.mouth = soft
	kind.back = paint[0]
	kind.flank = paint[1]
	kind.belly = paint[2]
	kind.fins = paint[3]
	kind.pattern = drawn
	kind.deep = high
	_all.append(kind)


## How willing it is right now, 0-1. hour = as if in April, dark = 0 clear, 1 rain.
func appetite(hour: float, dark: float) -> float:
	var dawn: float = smoothstep(2.8, 0.8, absf(hour - 6.0))
	var dusk: float = smoothstep(2.8, 0.8, absf(hour - 18.8))
	var night: float = 1.0 - smoothstep(4.2, 5.6, hour) * smoothstep(21.4, 19.8, hour)
	var day: float = clampf(1.0 - dawn - dusk - night, 0.0, 1.0)
	var fits: float = (hours.x * dawn + hours.y * day + hours.z * dusk + hours.w * night) / maxf(dawn + day + dusk + night, 0.01)
	return clampf(fits * (1.0 + 0.6 * likes_rain * dark), 0.0, 1.0)


## Length in metres for a weight; the same rule for all, slim ones are longer.
func length_of(kilos: float) -> float:
	return 0.44 * pow(kilos, 0.333) * pow(0.225 / deep, 0.6)
