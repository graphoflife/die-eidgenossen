class_name PlantBook
extends RefCounted
## The plants of data/plants.json: where each kind grows and when it flowers.
## Everything that plants something asks here. Safe to read on other threads.

const FILE: String = "res://data/plants.json"
## The part of the year that each season of the game shows, in months (4 = 1 April).
const SEASONS: Array[Vector2] = [Vector2(4.0, 5.5), Vector2(6.0, 8.5), Vector2(9.0, 10.8), Vector2(12.0, 14.3)]
## Spring climbs slowly: at the upper limit of a plant flowers open up to so many months later than at the lower one.
const LATER_UP_THERE: float = 2.0
## So many months of flowers within a season are enough to show all of them, fewer than LEAST show none.
const ENOUGH: float = 1.1
const LEAST: float = 0.25
## Towards its limits a plant gets rare: over this share of its range.
const THIN_ENDS: float = 0.12
## How much lime the ground needs or bears, see PlantSpot.lime.
const LIME_FROM: float = 0.55
## Limestone mountains only, not conglomerate or mixed ground.
const PURE_LIME_FROM: float = 0.80
const ACID_TO: float = 0.50

const PLACE_NAMES: Array[String] = ["meadow", "pasture", "damp", "shore", "reed", "water", "leaf_forest", "needle_forest", "edge", "shrubs", "stony_grass", "scree", "ledge", "snow_bed", "house"]
enum {MEADOW = 1, PASTURE = 2, DAMP = 4, SHORE = 8, REED = 16, WATER = 32, LEAF_FOREST = 64, NEEDLE_FOREST = 128, EDGE = 256, SHRUBS = 512,
	STONY_GRASS = 1024, SCREE = 2048, LEDGE = 4096, SNOW_BED = 8192, HOUSE = 16384}
enum Light {ANY, SUN, SHADE}


class Species:
	var id: StringName
	var name: String
	var low: float
	var high: float
	var places: int = 0
	var least_lime: float
	var flees_lime: bool
	var light: Light
	var flower := Vector2.ZERO
	var fruit := Vector2.ZERO
	var common: float
	## Only in the dry valleys inside the Alps.
	var inner_alps: bool
	var tree: bool
	## First year in this country, -10000 = always.
	var since: int

	## 0 beyond its limits, 1 in the middle of its range.
	func at_height(sea: float) -> float:
		if sea < low or sea > high:
			return 0.0
		var ends: float = (high - low) * THIN_ENDS
		# Nothing grows thinner towards the lowest land there is.
		var lower: float = 1.0 if low < 450.0 else smoothstep(low - ends * 0.3, low + ends, sea)
		return lower * smoothstep(high + ends * 0.3, high - ends, sea)

	func suits(spot: PlantSpot) -> bool:
		return (places & spot.places) != 0 and sea_and_ground(spot)

	func sea_and_ground(spot: PlantSpot) -> bool:
		if spot.sea < low or spot.sea > high or spot.lime < least_lime or (flees_lime and spot.lime > ACID_TO):
			return false
		if light == Light.SUN and spot.sunny < -0.10 or light == Light.SHADE and spot.sunny > 0.10:
			return false
		return not inner_alps or spot.inner

	## Share of its flowers in spring, summer, autumn and winter at this height.
	## shift = months after its usual time; in_fruit = its fruits instead.
	func year_at(sea: float, shift: float = 0.0, in_fruit: bool = false) -> Vector4:
		var time: Vector2 = fruit if in_fruit else flower
		if time == Vector2.ZERO:
			return Vector4.ONE
		time += Vector2.ONE * shift
		var later: float = minf((time.y - time.x) * 0.5, LATER_UP_THERE)
		var up: float = clampf(inverse_lerp(low, high, sea), 0.0, 1.0)
		var from: float = time.x + up * later
		var to: float = time.y - (1.0 - up) * later
		var year := Vector4.ZERO
		for i: int in 4:
			var both: float = minf(to, SEASONS[i].y) - maxf(from, SEASONS[i].x)
			year[i] = 0.0 if both < LEAST else clampf(both / minf(ENOUGH, to - from), 0.0, 1.0)
		return year


static var _all: Dictionary[StringName, Species] = {}
static var _lock := Mutex.new()


static func of(id: StringName) -> Species:
	_read()
	return _all[id]


static func has(id: StringName) -> bool:
	_read()
	return _all.has(id)


static func all() -> Array[Species]:
	_read()
	return _all.values()


## Trees with a mesh in tree_kinds.gd that were in the country in this year.
static func trees(year: int) -> Array[Species]:
	return all().filter(func(it: Species) -> bool: return it.tree and it.since <= year and TreeKinds.KINDS.has(String(it.id)))


static func _read() -> void:
	_lock.lock()
	if _all.is_empty():
		_all = _read_file()
	_lock.unlock()


static func _read_file() -> Dictionary[StringName, Species]:
	var found: Dictionary[StringName, Species] = {}
	var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	for line: Dictionary in file.species:
		var it := Species.new()
		it.id = line.id
		it.name = line.de
		it.low = line.low
		it.high = line.high
		for place: String in line.places:
			it.places |= 1 << PLACE_NAMES.find(place)
		it.least_lime = {"lime": LIME_FROM, "pure_lime": PURE_LIME_FROM}.get(line.rock, 0.0)
		it.flees_lime = line.rock == "acid"
		it.light = {"any": Light.ANY, "sun": Light.SUN, "shade": Light.SHADE}[line.light]
		it.flower = _months(line.flower)
		it.fruit = _months(line.fruit)
		it.common = line.common
		it.inner_alps = line.get("only", "") == "inner_alps"
		it.tree = line.get("tree", false)
		it.since = int(line.get("since", -10000))
		found[it.id] = it
	return found


## First and last month as points in time; a whole last month counts to its end.
static func _months(months: Array) -> Vector2:
	if months.is_empty():
		return Vector2.ZERO
	var last: float = months[1]
	return Vector2(months[0], last + 1.0 if last == floorf(last) else last)
