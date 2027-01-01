class_name LifeCast
extends RefCounted
## Every kind of animal with its measures and manners. Where, when and how many
## stands in data/animals.json; the behaviour is in the other scripts of this folder.

## All that belongs to a farm.
const OF_THE_FARM: Array[StringName] = [&"hens", &"cat", &"dog", &"cows", &"goats", &"sparrows"]

static var _shape: TerrainShape
static var _town: bool
static var _perches: Perches
static var _noise: Image


## Returns name -> LifeKind, not yet in the tree.
static func make(shape: TerrainShape, perches: Perches, flowers: FlowerSpots) -> Dictionary:
	_shape = shape
	_town = shape.is_town()
	_perches = perches
	_noise = NoiseTextures.soft_image()
	var makers: Dictionary = {
		&"butterflies": _butterflies.bind(flowers), &"bees": _bees.bind(flowers), &"ladybirds": _ladybirds.bind(flowers), &"grasshoppers": _grasshoppers, &"dragonflies": _dragonflies,
		&"sparrows": _sparrows, &"wagtail": _wagtail, &"grey_wagtail": _grey_wagtail, &"dipper": _dipper, &"blackbird": _blackbird, &"robin": _robin, &"tits": _tits, &"jays": _jays, &"starlings": _starlings,
		&"starlings_in_the_air": _starlings_in_the_air, &"crows": _crows, &"ravens": _ravens, &"heron": _heron, &"stork": _stork, &"hens": _hens, &"owl": _owl,
		&"ducks": _ducks, &"family": _family, &"coots": _coots, &"grebes": _grebes, &"gulls": _gulls, &"swallows": _swallows, &"mud_swallows": _mud_swallows, &"bats": _bats,
		&"kites": _kites, &"buzzard": _buzzard, &"kestrel": _kestrel, &"eagle": _eagle, &"bearded_vulture": _bearded_vulture,
		&"choughs": _choughs, &"choughs_in_the_air": _choughs_in_the_air, &"pipits": _pipits, &"snow_finches": _snow_finches, &"ptarmigan": _ptarmigan, &"black_grouse": _black_grouse, &"capercaillie": _capercaillie,
		&"trout": _trout, &"minnows": _minnows, &"frogs": _frogs, &"lizards": _lizards, &"squirrels": _squirrels, &"hare": _hare, &"fox": _fox, &"hedgehog": _hedgehog,
		&"marmots": _marmots, &"chamois": _chamois, &"ibex": _ibex, &"roe": _roe, &"red_deer": _red_deer,
		&"cat": _cat, &"dog": _dog, &"snails": _snails, &"cows": _cows, &"goats": _goats,
	}
	if _town:
		makers[&"pigeons"] = _pigeons
		makers[&"geese"] = _geese
		for id: StringName in [&"cows", &"goats"]:
			makers.erase(id)
	var land: Vector2 = _lowest_and_highest()
	var cast: Dictionary = {}
	for id: StringName in makers:
		if not AnimalTable.lives_in(id, WorldTime.year) or not AnimalTable.fits_between(id, land.x, land.y):
			continue
		# Hens and house cats need people who feed them.
		if AnimalTable.line(id).get("where", "") == "village" and not _shape.has_valley_life():
			continue
		if id in OF_THE_FARM and shape.hamlet != null and not shape.hamlet.farmed:
			continue
		var kind: LifeKind = makers[id].call()
		AnimalTable.fill(kind, id)
		var place: String = AnimalTable.line(id).get("place", "")
		if place != "":
			kind.set(&"habitat", PLACES[StringName(place)])
		cast[id] = kind
	_perches = null
	return cast


## Metres above the sea of the playable land.
static func _lowest_and_highest() -> Vector2:
	const PACE: int = 97
	var low: float = INF
	var high: float = -INF
	for i: int in range(0, _shape.heights.size(), PACE):
		low = minf(low, _shape.heights[i])
		high = maxf(high, _shape.heights[i])
	return Vector2(_shape.sea_height(low), _shape.sea_height(high))


## Called when the place leaves, so nothing is left over at the end.
static func forget() -> void:
	_shape = null
	_noise = null


static func _set_up(kind: LifeKind, values: Dictionary) -> LifeKind:
	for key: StringName in values:
		assert(key in kind, "unknown value " + key)
		kind.set(key, values[key])
	return kind


# --- Places --------------------------------------------------------------------

static func _dry(x: float, z: float) -> bool:
	return not _shape.is_wet(x, z, 0.05)


static func _meadow(x: float, z: float, y: float) -> bool:
	return _dry(x, z) and _shape.building_distance(x, z) > 6.0 and _shape.forest_at(x, z, y) < 0.12 and _shape.normal_at(x, z).y > 0.86 and _shape.bare_at(x, z) < 0.4


static func _near_houses(x: float, z: float, _y: float) -> bool:
	if not _dry(x, z) or not _shape.has_farm_life(x, z):
		return false
	if _town:
		return _shape.is_paved(x, z) or (_shape.building_distance(x, z) <= 0.0 and _shape.trodden_distance(x, z) < 1.0)
	# On lanes and in yards, where no tall grass hides them.
	return _shape.building_distance(x, z) < 14.0 and _shape.building_distance(x, z) > 0.9 and _shape.trodden_distance(x, z) < 1.1


static func _waterside(x: float, z: float, _y: float) -> bool:
	return _dry(x, z) and _shape.is_wet(x, z, 0.75) and _shape.building_distance(x, z) > 0.0


static func _shallows(x: float, z: float, _y: float) -> bool:
	var depth: float = _shape.water_depth_at(x, z)
	return depth > 0.08 and depth < 0.38 and not _in_reeds(x, z)


## The same patches as in grass.gdshader.
static func _in_reeds(x: float, z: float) -> bool:
	const PIXELS: int = NoiseTextures.SIZE
	return _noise.get_pixel(posmod(int((x * 0.031 + 0.2) * PIXELS), PIXELS), posmod(int((z * 0.031 + 0.2) * PIXELS), PIXELS)).r > 0.53


static func _garden(x: float, z: float, y: float) -> bool:
	return _dry(x, z) and _shape.forest_at(x, z, y) < 0.5 and _shape.building_distance(x, z) > 0.9 and _shape.building_distance(x, z) < 45.0 \
			and _shape.trodden_distance(x, z) > 0.6


static func _forest_edge(x: float, z: float, y: float) -> bool:
	return _meadow(x, z, y) and _shape.building_distance(x, z) > 28.0 and _shape.trodden_distance(x, z) > 3.0


static func _high_meadow(x: float, z: float, y: float) -> bool:
	return _dry(x, z) and _shape.forest_at(x, z, y) < 0.15 and _shape.normal_at(x, z).y > 0.80 and _shape.trodden_distance(x, z) > 2.5


static func _pass_ground(x: float, z: float, y: float) -> bool:
	return _shape.forest_at(x, z, y) < 0.15 and _shape.normal_at(x, z).y > 0.82


static func _steep_slope(x: float, z: float, y: float) -> bool:
	var up: float = _shape.normal_at(x, z).y
	return up > 0.66 and up < 0.93 and _shape.forest_at(x, z, y) < 0.25 and _dry(x, z)


## Below this the cattle stay near the houses, metres above the sea.
const ALP_FROM: float = 1150.0


## Grass close to the houses, where the cattle stand; on the alp every gentle meadow.
static func _pasture(x: float, z: float, y: float) -> bool:
	if _shape.sea_height(y) > ALP_FROM and _meadow(x, z, y):
		return _shape.normal_at(x, z).y > 0.92 and _shape.trodden_distance(x, z) > 1.4 and not _shape.is_wet(x, z, 0.6)
	var away: float = _shape.building_distance(x, z)
	if _shape.hamlet != null and not _shape.hamlet.is_lived_in() or not _shape.has_farm_life(x, z):
		return false
	return _dry(x, z) and not _shape.is_wet(x, z, 0.6) and away > 5.0 and away < 42.0 and _shape.forest_at(x, z, y) < 0.10 and _shape.normal_at(x, z).y > 0.93 and _shape.trodden_distance(x, z) > 1.4


static func _damp_meadow(x: float, z: float, y: float) -> bool:
	return _meadow(x, z, y) and _shape.building_distance(x, z) > 18.0 and _shape.is_wet(x, z, 9.0)


static func _under_trees(x: float, z: float, y: float) -> bool:
	return _dry(x, z) and _shape.forest_at(x, z, y) > 0.2 and _shape.building_distance(x, z) > 5.0


static func _yard(x: float, z: float, y: float) -> bool:
	return _near_houses(x, z, y) and _shape.normal_at(x, z).y > 0.93 and _shape.building_distance(x, z) > 1.3


static func _by_the_water(x: float, z: float, y: float) -> bool:
	return _dry(x, z) and _shape.is_wet(x, z, 7.0) and _shape.building_distance(x, z) > 1.5 and _shape.normal_at(x, z).y > 0.9 and _shape.forest_at(x, z, y) < 0.4


## Running water: the bank of a brook or a river.
static func _brookside(x: float, z: float, y: float) -> bool:
	return _waterside(x, z, y) and not Surroundings.is_lake(_shape, x, z)


## Open ground without trees and houses.
static func _open(x: float, z: float, y: float) -> bool:
	return _dry(x, z) and _shape.forest_at(x, z, y) < 0.12 and _shape.building_distance(x, z) > 6.0 and _shape.normal_at(x, z).y > 0.74 and _shape.trodden_distance(x, z) > 1.0


## In the valley, where it spends the winter, only at the water.
static func _pipit_ground(x: float, z: float, y: float) -> bool:
	return _waterside(x, z, y) if _shape.sea_height(y) < 1000.0 else _open(x, z, y)


## Open ground with the last trees close by.
static func _tree_line(x: float, z: float, y: float) -> bool:
	if not _open(x, z, y):
		return false
	for way: Vector2 in [Vector2(22, 0), Vector2(-22, 0), Vector2(0, 22), Vector2(0, -22)]:
		if _shape.forest_at(x + way.x, z + way.y, y) > 0.2:
			return true
	return false


## The names in data/animals.json.
static var PLACES: Dictionary = {
	&"near_houses": _near_houses, &"waterside": _waterside, &"shallows": _shallows, &"meadow": _meadow, &"garden": _garden, &"forest_edge": _forest_edge, &"high_meadow": _high_meadow, &"pass_ground": _pass_ground,
	&"steep_slope": _steep_slope, &"pasture": _pasture, &"damp_meadow": _damp_meadow, &"under_trees": _under_trees, &"yard": _yard, &"by_the_water": _by_the_water,
	&"brookside": _brookside, &"open": _open, &"pipit_ground": _pipit_ground, &"tree_line": _tree_line,
}


# --- Insects -------------------------------------------------------------------

static func _butterflies(flowers: FlowerSpots) -> LifeKind:
	var kind: LifeKind = _set_up(FlowerVisitors.new(), {is_insect = true, fine_until = 4.5, flowers = flowers, nearest = 2.5, furthest = 12.0, leave = 26.0, unseen_from = 9.0,
		slow_from = 13.0, most_wind = 4.8, most_rain = 0.03, most_cloud = 0.75, least_warmth = 5.0, most_snow = 0.1,
		size_min = 1.6, size_max = 2.1, casts_shadow = false})
	for id: StringName in [&"orange_tip", &"brimstone", &"tortoiseshell", &"peacock", &"blue", &"red_admiral"]:
		kind.add_skin(id)
	return kind


static func _bees(flowers: FlowerSpots) -> LifeKind:
	var kind: LifeKind = _set_up(FlowerVisitors.new(), {is_insect = true, fine_until = 2.5, flowers = flowers, nearest = 2.0, furthest = 7.0, leave = 20.0, unseen_from = 6.0,
		slow_from = 8.0, most_wind = 6.0, most_rain = 0.06, least_warmth = 3.0, most_snow = 0.2,
		size_min = 1.5, size_max = 1.9, casts_shadow = false, pace = 1.7, flutter = 0.35, beat = 0.9, sit_min = 1.5, sit_max = 5.0, shyness = 0.0,
		opens_wings = false, humming = true})
	kind.add_skin(&"bumblebee")
	return kind


# --- Birds on the ground -------------------------------------------------------

static func _sparrows() -> LifeKind:
	var kind: LifeKind = _set_up(GroundBirds.new(), {fine_until = 6.0, most_snow = 1.1, bathes = 0.05, nearest = 5.0, furthest = 26.0, leave = 62.0, unseen_from = 34.0,
		slow_from = 30.0, most_wind = 9.0, most_rain = 0.35, size_min = 1.08, size_max = 1.22, shyness = 4.2, step_length = 0.11, voice = &"sparrow", voices = 3,
		voice_db = -14.0, call_pause = 5.0, bounding = true, perches = _perches})
	kind.add_skin(&"sparrow_cock", {&"beats": 14.8})
	kind.add_skin(&"sparrow_hen", {&"beats": 14.8})
	return kind


static func _pigeons() -> LifeKind:
	var kind: LifeKind = _set_up(GroundBirds.new(), {wings = &"pigeon", fine_until = 10.0, most_snow = 1.1, nearest = 6.0, furthest = 30.0, leave = 90.0, unseen_from = 50.0,
		most_wind = 9.0, most_rain = 0.35, size_min = 1.0, size_max = 1.1, shyness = 3.4, hops = false, nods = true, step_length = 0.15, walk_pace = 0.42, spread = 2.8, roam = 5.0,
		flight_pace = 10.5, flight_high = 5.5, flap = 1.0, voice = &"pigeon", voices = 2, voice_db = -11.0, call_pause = 11.0, perches = _perches})
	kind.add_skin(&"pigeon", {&"beats": 7.4})
	kind.add_skin(&"pigeon_chequered", {&"beats": 7.4})
	return kind


static func _wagtail() -> LifeKind:
	var kind: LifeKind = _set_up(GroundBirds.new(), {fine_until = 6.0, nearest = 5.0, furthest = 24.0, leave = 60.0, unseen_from = 34.0, most_rain = 0.6,
		most_wind = 9.0, size_min = 1.08, size_max = 1.2, shyness = 5.0, hops = false, step_length = 0.07, walk_pace = 0.75, roam = 6.0, peck_chance = 0.35, look_time = 0.6,
		bounding = true, voice = &"wagtail", voices = 2, voice_db = -11.0, call_pause = 13.0})
	kind.add_skin(&"wagtail", {&"beats": 10.8, &"tail_bob": 0.24, &"tail_speed": 2.4})
	return kind


static func _blackbird() -> LifeKind:
	var kind: LifeKind = _set_up(GroundBirds.new(), {fine_until = 8.0, most_snow = 1.1, nearest = 7.0, furthest = 34.0, leave = 80.0, unseen_from = 45.0,
		most_rain = 0.6, most_wind = 9.0, size_max = 1.15, shyness = 5.5, step_length = 0.24, roam = 7.0, spread = 5.0, look_time = 1.4,
		sings = true, voice = &"blackbird", voices = 3, voice_db = 0.0, call_pause = 9.0, perches = _perches})
	kind.add_skin(&"blackbird_cock", {&"beats": 11.6})
	kind.add_skin(&"blackbird_hen", {&"beats": 11.6})
	return kind


static func _crows() -> LifeKind:
	var kind: LifeKind = _set_up(GroundBirds.new(), {wings = &"big", fine_until = 15.0, most_snow = 1.1, nearest = 17.0, furthest = 50.0, leave = 150.0, unseen_from = 95.0,
		slow_from = 75.0, most_wind = 12.0, most_rain = 0.7, shyness = 11.0, moves_on = 25.0, hops = false, step_length = 0.17, walk_pace = 0.42, spread = 5.0, roam = 9.0, look_time = 1.6,
		flight_pace = 9.5, flight_high = 8.0, flap = 0.7, voice = &"crow", voices = 2, voice_db = -6.0, call_pause = 24.0})
	kind.add_skin(&"crow", {&"beats": 4.7})
	return kind


static func _choughs() -> LifeKind:
	var kind: LifeKind = _set_up(GroundBirds.new(), {wings = &"big", fine_until = 14.0, nearest = 8.0, furthest = 40.0, leave = 120.0, unseen_from = 80.0,
		slow_from = 60.0, most_wind = 10.0, most_snow = 1.1, shyness = 4.0, hops = false, step_length = 0.14, walk_pace = 0.45, spread = 3.5, roam = 7.0,
		flight_pace = 9.0, flight_high = 7.0, flap = 0.7, voice = &"chough", voices = 2, voice_db = -7.0, call_pause = 9.0})
	kind.add_skin(&"chough", {&"beats": 4.7})
	return kind


static func _heron() -> LifeKind:
	var kind: LifeKind = _set_up(GroundBirds.new(), {wings = &"big", most_snow = 1.1, fine_until = 24.0, searches = 4, nearest = 17.0, furthest = 60.0, leave = 170.0, unseen_from = 120.0, slow_from = 90.0, 
		most_wind = 10.0, most_rain = 0.9, shyness = 13.0, moves_on = 150.0, hops = false, step_length = 0.42, walk_pace = 0.22, roam = 8.0, spread = 0.5, peck_chance = 0.10,
		look_time = 9.0, flight_pace = 8.0, flight_high = 7.0, flap = 0.62, voice = &"heron", voices = 1, voice_db = -9.0, call_pause = 90.0})
	kind.add_skin(&"heron", {&"beats": 2.3})
	return kind


static func _hens() -> LifeKind:
	var kind: LifeKind = _set_up(GroundBirds.new(), {fine_until = 13.0, bathes = 0.02, nearest = 7.0, furthest = 38.0, leave = 95.0, unseen_from = 65.0,
		most_wind = 9.0, most_rain = 0.4, most_snow = 0.3, shyness = 1.5, hops = false, nods = true, step_length = 0.17, walk_pace = 0.34, head_rests = 0.55,
		spread = 2.6, roam = 5.0, peck_chance = 0.65, flies = false, voice = &"hen", voices = 3, voice_db = -14.0, call_pause = 7.0})
	for id: StringName in [&"hen_brown", &"hen_white", &"hen_brown", &"cock"]:
		kind.add_skin(id)
	return kind


static func _grey_wagtail() -> LifeKind:
	var kind: LifeKind = _set_up(GroundBirds.new(), {fine_until = 6.0, nearest = 5.0, furthest = 26.0, leave = 60.0, unseen_from = 34.0, most_rain = 0.7, searches = 3,
		most_wind = 9.0, most_snow = 1.1, size_min = 1.08, size_max = 1.2, shyness = 5.0, hops = false, step_length = 0.07, walk_pace = 0.7, roam = 6.0, peck_chance = 0.35, look_time = 0.6,
		bounding = true, voice = &"wagtail", voices = 2, voice_db = -11.0, call_pause = 13.0})
	kind.add_skin(&"grey_wagtail", {&"beats": 10.8, &"tail_bob": 0.30, &"tail_speed": 2.0}, Vector4(1, 1, 0, 0))
	kind.add_skin(&"grey_wagtail_winter", {&"beats": 10.8, &"tail_bob": 0.30, &"tail_speed": 2.0}, Vector4(0, 0, 1, 1))
	return kind


## It bobs on the stones of the brook.
static func _dipper() -> LifeKind:
	var kind: LifeKind = _set_up(GroundBirds.new(), {fine_until = 7.0, nearest = 6.0, furthest = 28.0, leave = 65.0, unseen_from = 38.0, most_rain = 0.9, most_wind = 11.0, most_snow = 1.1, searches = 3,
		size_min = 1.0, size_max = 1.12, shyness = 6.0, step_length = 0.10, roam = 5.0, spread = 1.5, look_time = 1.8, peck_chance = 0.4, flight_pace = 9.0, flight_high = 1.4, flap = 0.95})
	kind.add_skin(&"dipper", {&"beats": 10.0, &"tail_bob": 0.12, &"tail_speed": 1.2})
	return kind


static func _pipits() -> LifeKind:
	var kind: LifeKind = _set_up(GroundBirds.new(), {fine_until = 6.0, nearest = 6.0, furthest = 30.0, leave = 65.0, unseen_from = 38.0, most_rain = 0.6, most_wind = 11.0, most_snow = 1.1,
		size_min = 1.05, size_max = 1.18, shyness = 6.0, hops = false, step_length = 0.07, walk_pace = 0.5, roam = 7.0, spread = 5.0, peck_chance = 0.55, bounding = true, flight_high = 5.0})
	kind.add_skin(&"water_pipit", {&"beats": 11.0, &"tail_bob": 0.10, &"tail_speed": 1.6}, Vector4(1, 1, 0, 0))
	kind.add_skin(&"water_pipit_winter", {&"beats": 11.0, &"tail_bob": 0.10, &"tail_speed": 1.6}, Vector4(0, 0, 1, 1))
	return kind


static func _snow_finches() -> LifeKind:
	var kind: LifeKind = _set_up(GroundBirds.new(), {fine_until = 7.0, nearest = 6.0, furthest = 32.0, leave = 75.0, unseen_from = 44.0, most_rain = 0.5, most_wind = 12.0, most_snow = 1.1, least_warmth = -25.0,
		size_min = 1.0, size_max = 1.12, shyness = 4.0, step_length = 0.12, spread = 2.5, roam = 6.0, peck_chance = 0.7, bounding = true, flight_pace = 9.0})
	kind.add_skin(&"snow_finch", {&"beats": 10.0})
	return kind


## Trusts its coat and lets people come close; then it bursts away.
static func _ptarmigan() -> LifeKind:
	var kind: LifeKind = _set_up(GroundBirds.new(), {wings = &"pigeon", fine_until = 12.0, searches = 2, nearest = 10.0, furthest = 42.0, leave = 110.0, unseen_from = 70.0, most_rain = 0.8, most_wind = 14.0, most_snow = 1.1, least_warmth = -30.0,
		shyness = 4.5, hops = false, step_length = 0.12, walk_pace = 0.25, spread = 2.5, roam = 6.0, peck_chance = 0.5, look_time = 2.4, moves_on = 160.0, flight_pace = 12.0, flight_high = 2.5, flap = 0.9})
	kind.add_skin(&"ptarmigan", {&"beats": 8.0}, Vector4(0.6, 1, 0.6, 0))
	kind.add_skin(&"ptarmigan_winter", {&"beats": 8.0}, Vector4(0.4, 0, 0.4, 1))
	return kind


static func _black_grouse() -> LifeKind:
	var kind: LifeKind = _set_up(GroundBirds.new(), {wings = &"big", fine_until = 17.0, searches = 3, nearest = 20.0, furthest = 60.0, leave = 150.0, unseen_from = 95.0, most_rain = 0.7, most_wind = 11.0, most_snow = 1.1, least_warmth = -25.0,
		shyness = 14.0, hops = false, step_length = 0.17, walk_pace = 0.35, spread = 5.0, roam = 8.0, peck_chance = 0.45, look_time = 2.0, moves_on = 140.0, flight_pace = 13.0, flight_high = 5.0, flap = 0.8})
	kind.add_skin(&"black_cock", {&"beats": 7.0})
	kind.add_skin(&"grey_hen", {&"beats": 7.0}, Vector4.ONE * 0.6)
	return kind


static func _capercaillie() -> LifeKind:
	var kind: LifeKind = _set_up(GroundBirds.new(), {wings = &"big", fine_until = 22.0, searches = 3, nearest = 18.0, furthest = 52.0, leave = 130.0, unseen_from = 75.0, most_rain = 0.7, most_wind = 11.0, most_snow = 1.1, least_warmth = -25.0,
		shyness = 13.0, hops = false, step_length = 0.25, walk_pace = 0.35, spread = 6.0, roam = 9.0, peck_chance = 0.4, look_time = 2.6, moves_on = 200.0, flight_pace = 13.0, flight_high = 5.0, flap = 0.8})
	kind.add_skin(&"capercaillie_cock", {&"beats": 5.0})
	kind.add_skin(&"capercaillie_hen", {&"beats": 5.6}, Vector4.ONE * 0.8)
	return kind


## Sits on a ridge at night. Those in the woods are only heard, see tree_singers.gd.
static func _owl() -> LifeKind:
	var kind: LifeKind = _set_up(GroundBirds.new(), {wings = &"", fine_until = 14.0, searches = 2, nearest = 8.0, furthest = 48.0, leave = 110.0, unseen_from = 60.0, most_rain = 0.4, most_wind = 8.0, most_snow = 1.1, least_warmth = -20.0,
		shyness = 6.0, on_roofs = 1.0, sings = true, hops = false, look_time = 3.0, flight_pace = 7.0, flight_high = 3.0, flap = 0.6, voice = &"owl", voices = 3, voice_db = 0.0, call_pause = 45.0, perches = _perches})
	kind.add_skin(&"tawny_owl", {&"beats": 3.6})
	return kind


# --- Water ---------------------------------------------------------------------

static func _ducks() -> LifeKind:
	var kind: LifeKind = _set_up(WaterBirds.new(), {fine_until = 13.0, most_snow = 1.1, size_min = 1.0, size_max = 1.08, nearest = 7.0, furthest = 36.0, leave = 120.0, unseen_from = 85.0,
		slow_from = 45.0, every_frames = 2, most_wind = 9.0, most_rain = 0.9, couple = true, draught = 0.052})
	for id: StringName in [&"drake", &"duck"]:
		kind.add_skin(id, {&"beats": 7.4, &"lying_feet": Vector2(0.0, -0.045)})
	return kind


static func _family() -> LifeKind:
	var kind: LifeKind = _set_up(WaterBirds.new(), {fine_until = 11.0, size_min = 1.0, size_max = 1.08, nearest = 6.0, furthest = 26.0, leave = 110.0, unseen_from = 75.0,
		slow_from = 50.0, most_wind = 7.0, most_rain = 0.6, family = true, every_frames = 2, pace = 0.30, draught = 0.040, shyness = 5.0})
	kind.add_skin(&"duck", {&"beats": 7.4, &"lying_feet": Vector2(0.0, -0.045)})
	kind.add_skin(&"duckling", {&"lying_feet": Vector2(0.0, -0.013)})
	return kind


static func _coots() -> LifeKind:
	var kind: LifeKind = _set_up(WaterBirds.new(), {fine_until = 11.0, most_snow = 1.1, nearest = 8.0, furthest = 36.0, leave = 110.0, unseen_from = 75.0,
		slow_from = 60.0, most_wind = 9.0, most_rain = 0.9, dives = true, every_frames = 2, pace = 0.5, draught = 0.045, voice = &"coot", voices = 2})
	kind.add_skin(&"coot", {&"beats": 8.4, &"lying_feet": Vector2(0.0, -0.03)})
	return kind


static func _grebes() -> LifeKind:
	var kind: LifeKind = _set_up(WaterBirds.new(), {fine_until = 12.0, most_snow = 1.1, nearest = 10.0, furthest = 48.0, leave = 130.0, unseen_from = 90.0,
		slow_from = 60.0, most_wind = 9.0, most_rain = 0.9, dives = true, every_frames = 2, pace = 0.6, draught = 0.058, shyness = 9.0, voice = &"grebe"})
	kind.add_skin(&"grebe", {&"beats": 7.0, &"lying_feet": Vector2(0.0, -0.05)}, Vector4(1, 1, 0.3, 0))
	kind.add_skin(&"grebe_winter", {&"beats": 7.0, &"lying_feet": Vector2(0.0, -0.05)}, Vector4(0, 0, 0.7, 1))
	return kind


static func _trout() -> LifeKind:
	var kind: LifeKind = _set_up(Fish.new(), {every_frames = 2, most_snow = 1.1, fine_until = 6.0, nearest = 3.0, furthest = 18.0, leave = 45.0, unseen_from = 24.0, slow_from = 30.0,
		most_wind = 12.0, most_rain = 1.1, size_min = 1.0, size_max = 1.6, casts_shadow = true})
	kind.add_skin(&"trout")
	return kind


static func _minnows() -> LifeKind:
	var kind: LifeKind = _set_up(Fish.new(), {fine_until = 3.0, every_frames = 3, nearest = 2.5, furthest = 11.0, leave = 26.0, unseen_from = 13.0, slow_from = 16.0,
		most_wind = 12.0, most_rain = 1.1, size_min = 0.75, size_max = 1.2, shoal = true, pace = 0.18,
		depth_min = 0.18, depth_max = 0.7, shyness = 2.2})
	kind.add_skin(&"minnow")
	return kind


static func _frogs() -> LifeKind:
	var kind: LifeKind = _set_up(Frogs.new(), {fine_until = 6.0, searches = 3, nearest = 4.0, furthest = 20.0, leave = 34.0, unseen_from = 18.0, slow_from = 18.0,
		most_wind = 9.0, most_rain = 0.9, least_warmth = 1.0, most_snow = 0.2, size_min = 0.95, size_max = 1.25})
	kind.add_skin(&"frog")
	return kind


# --- In the air ----------------------------------------------------------------

static func _swallows() -> LifeKind:
	var kind: LifeKind = _set_up(Swallows.new(), {fine_until = 7.0, nearest = 10.0, furthest = 45.0, leave = 130.0, unseen_from = 70.0,
		slow_from = 80.0, most_wind = 6.5, most_rain = 0.2, least_warmth = 2.0, most_snow = 0.3, size_min = 1.15, size_max = 1.3})
	kind.add_skin(&"swallow", {&"beats": 7.5})
	return kind


static func _kites() -> LifeKind:
	var kind: LifeKind = _set_up(SkyCirclers.new(), {nearest = 45.0, furthest = 110.0, leave = 420.0, unseen_from = 230.0,
		slow_from = 260.0, most_wind = 6.5, most_rain = 0.15, most_snow = 1.1, fine_until = 40.0, size_min = 1.05, size_max = 1.2, high_min = 24.0, high_max = 48.0, casts_shadow = false})
	kind.add_skin(&"kite", {&"beats": 2.5})
	return kind


static func _choughs_in_the_air() -> LifeKind:
	var kind: LifeKind = _set_up(SkyCirclers.new(), {fine_until = 14.0, nearest = 15.0, furthest = 70.0, leave = 260.0, unseen_from = 150.0,
		slow_from = 160.0, most_wind = 9.0, most_rain = 0.4, most_snow = 1.1, casts_shadow = false, radius_min = 7.0, radius_max = 19.0,
		high_min = 9.0, high_max = 24.0, pace = 8.0, flapping = 0.30, voice = &"chough", voices = 2, voice_db = -2.0, call_pause = 9.0})
	kind.add_skin(&"chough", {&"beats": 4.7})
	return kind


## Two looks of its own, then the crow and the raven that chase it.
static func _eagle() -> LifeKind:
	var kind: LifeKind = _set_up(Raptors.new(), {own_looks = 2, nearest = 40.0, furthest = 130.0, leave = 620.0, unseen_from = 330.0, slow_from = 330.0, most_wind = 9.0, most_rain = 0.12, most_snow = 1.1,
		fine_until = 45.0, size_min = 0.96, size_max = 1.06, high_min = 20.0, high_max = 85.0, radius_min = 24.0, radius_max = 46.0, pace = 11.0, flapping = 0.06, least_clearance = 9.0, casts_shadow = false,
		mobbed = 0.45, voice = &"", call_pause = 60.0})
	for id: StringName in [&"golden_eagle", &"golden_eagle_young"]:
		kind.add_skin(id, {&"beats": 2.3})
	kind.add_skin(&"crow", {&"beats": 4.7})
	kind.add_skin(&"raven", {&"beats": 4.0})
	return kind


static func _bearded_vulture() -> LifeKind:
	var kind: LifeKind = _set_up(Raptors.new(), {nearest = 40.0, furthest = 120.0, leave = 700.0, unseen_from = 360.0, slow_from = 330.0, most_wind = 11.0, most_rain = 0.12, most_snow = 1.1,
		fine_until = 50.0, size_min = 0.98, size_max = 1.05, high_min = 14.0, high_max = 45.0, radius_min = 40.0, radius_max = 75.0, pace = 12.5, flapping = 0.03, least_clearance = 9.0, casts_shadow = false,
		mobbed = 0.0, voice = &""})
	kind.add_skin(&"bearded_vulture", {&"beats": 1.8})
	return kind


static func _buzzard() -> LifeKind:
	var kind: LifeKind = _set_up(Raptors.new(), {nearest = 40.0, furthest = 105.0, leave = 400.0, unseen_from = 220.0, slow_from = 240.0, most_wind = 7.5, most_rain = 0.15, most_snow = 1.1,
		fine_until = 32.0, high_min = 16.0, high_max = 52.0, radius_min = 14.0, radius_max = 28.0, pace = 7.5, flapping = 0.10, casts_shadow = false, mobbed = 0.5, mob_pace = 9.5, voice = &""})
	kind.add_skin(&"buzzard", {&"beats": 3.4})
	kind.add_skin(&"crow", {&"beats": 4.7})
	return kind


static func _kestrel() -> LifeKind:
	var kind: LifeKind = _set_up(Hoverers.new(), {nearest = 20.0, furthest = 70.0, leave = 240.0, unseen_from = 130.0, slow_from = 130.0, most_wind = 9.0, most_rain = 0.15, most_snow = 1.1,
		fine_until = 24.0, size_min = 1.0, size_max = 1.12, casts_shadow = false})
	kind.add_skin(&"kestrel", {&"beats": 6.4, &"tail_fan": 0.9})
	return kind


static func _gulls() -> LifeKind:
	var kind: LifeKind = _set_up(Gulls.new(), {fine_until = 16.0, nearest = 8.0, furthest = 60.0, leave = 210.0, unseen_from = 120.0, slow_from = 90.0, most_wind = 14.0, most_rain = 0.8, most_snow = 1.1,
		size_min = 1.0, size_max = 1.08, casts_shadow = true})
	kind.add_skin(&"gull_winter", {&"beats": 3.1}, Vector4(0.2, 0.15, 1, 1))
	kind.add_skin(&"gull_summer", {&"beats": 3.1}, Vector4(1, 1, 0, 0))
	return kind


# --- Four legs, and one foot -----------------------------------------------------

static func _hare() -> LifeKind:
	# Out at dawn, back at dusk; at noon it lies in its form.
	var kind: LifeKind = _set_up(ShyBeasts.new(), {size_min = 1.0, size_max = 1.1, most_snow = 1.1, fine_until = 20.0, nearest = 16.0, furthest = 42.0, leave = 130.0, unseen_from = 90.0,
		slow_from = 70.0, most_wind = 9.0, most_rain = 0.6, shyness = 11.0, alert = 22.0, walk_pace = 0.7, run_pace = 9.5, leap = 0.16, rise = 0.62, crouch = 0.75, doubles_back = true, ambles = true,
		 spread = 6.0, roam = 12.0})
	kind.add_skin(&"hare")
	return kind


static func _marmots() -> LifeKind:
	var kind: LifeKind = _set_up(ShyBeasts.new(), {fine_until = 28.0, nearest = 26.0, furthest = 48.0, leave = 125.0, unseen_from = 85.0,
		slow_from = 60.0, most_wind = 9.0, most_rain = 0.25, most_snow = 0.6, searches = 6, size_min = 0.9, size_max = 1.15, shyness = 17.0, alert = 30.0, walk_pace = 0.35, run_pace = 3.6,
		leap = 0.04, rise = 1.22, crouch = 0.25, roam = 6.0, spread = 5.0, burrow = true, voice = &"marmot"})
	kind.add_skin(&"marmot")
	return kind


static func _chamois() -> LifeKind:
	var kind: LifeKind = _set_up(ShyBeasts.new(), {nearest = 50.0, furthest = 110.0, leave = 290.0, unseen_from = 200.0,
		slow_from = 140.0, most_wind = 12.0, most_rain = 0.7, most_snow = 1.1, shyness = 38.0, alert = 65.0, walk_pace = 0.7, run_pace = 9.0,
		leap = 0.38, fine_until = 40.0, spread = 9.0, roam = 16.0})
	kind.add_skin(&"chamois", {}, Vector4(0.6, 1, 0.4, 0))
	kind.add_skin(&"chamois_winter", {}, Vector4(0.4, 0, 0.6, 1))
	return kind


## Calm on its rocks: it lets people come nearer than a chamois does.
static func _ibex() -> LifeKind:
	var kind: LifeKind = _set_up(ShyBeasts.new(), {nearest = 34.0, furthest = 95.0, leave = 260.0, unseen_from = 180.0,
		slow_from = 120.0, most_wind = 14.0, most_rain = 0.8, most_snow = 1.1, shyness = 15.0, alert = 34.0, walk_pace = 0.6, run_pace = 6.5,
		leap = 0.30, fine_until = 36.0, spread = 7.0, roam = 12.0})
	for id: StringName in [&"ibex_buck", &"ibex_goat"]:
		kind.add_skin(id)
	return kind


static func _roe() -> LifeKind:
	var kind: LifeKind = _set_up(ShyBeasts.new(), {nearest = 30.0, furthest = 75.0, leave = 200.0, unseen_from = 140.0,
		slow_from = 100.0, most_wind = 10.0, most_rain = 0.6, most_snow = 1.1, shyness = 26.0, alert = 46.0, walk_pace = 0.7, run_pace = 9.5,
		leap = 0.55, fine_until = 32.0, spread = 6.0, roam = 14.0})
	kind.add_skin(&"roe_buck", {}, Vector4(1, 1, 0.6, 0))
	kind.add_skin(&"roe_doe", {}, Vector4(1.3, 1.3, 0.7, 0))
	kind.add_skin(&"roe_winter", {}, Vector4(0, 0, 0.7, 1))
	return kind


static func _red_deer() -> LifeKind:
	var kind: LifeKind = _set_up(ShyBeasts.new(), {nearest = 45.0, furthest = 105.0, leave = 280.0, unseen_from = 190.0,
		slow_from = 130.0, most_wind = 10.0, most_rain = 0.7, most_snow = 1.1, shyness = 40.0, alert = 65.0, walk_pace = 0.9, run_pace = 10.0,
		leap = 0.45, fine_until = 45.0, spread = 9.0, roam = 18.0})
	kind.add_skin(&"stag", {}, Vector4(0, 0.5, 0.6, 0))
	kind.add_skin(&"hind", {}, Vector4(1, 1, 1, 0))
	kind.add_skin(&"stag_winter", {}, Vector4(0, 0, 0, 0.6))
	kind.add_skin(&"hind_winter", {}, Vector4(0, 0, 0, 1))
	return kind


static func _cat() -> LifeKind:
	var kind: LifeKind = _set_up(Cats.new(), {fine_until = 14.0, nearest = 5.0, furthest = 38.0, leave = 90.0, unseen_from = 80.0, 
		most_wind = 9.0, most_rain = 0.15, most_snow = 0.6})
	for id: StringName in [&"cat_tabby", &"cat_red", &"cat_tabby", &"cat_black"]:
		kind.add_skin(id)
	return kind


static func _snails() -> LifeKind:
	var kind: LifeKind = _set_up(Snails.new(), {fine_until = 5.0, nearest = 2.0, furthest = 10.0, leave = 18.0, unseen_from = 6.5, slow_from = 7.0, 
		most_wind = 9.0, most_rain = 1.1, least_warmth = 2.5, most_snow = 0.05, size_min = 1.0, size_max = 1.35, casts_shadow = false})
	kind.add_skin(&"snail")
	return kind


# --- More of the seasons ----------------------------------------------------------

static func _ladybirds(flowers: FlowerSpots) -> LifeKind:
	var kind: LifeKind = _set_up(FlowerVisitors.new(), {is_insect = true, flowers = flowers, nearest = 1.5, furthest = 5.0, leave = 11.0, unseen_from = 5.0,
		slow_from = 5.0, fine_until = 3.0, most_wind = 6.0, most_rain = 0.05, least_warmth = 7.0, most_snow = 0.05, size_min = 1.3, size_max = 1.6,
		casts_shadow = false, sit_min = 25.0, sit_max = 80.0, shyness = 0.0, opens_wings = false})
	kind.add_skin(&"ladybird")
	return kind


static func _grasshoppers() -> LifeKind:
	var kind: LifeKind = _set_up(Hoppers.new(), {is_insect = true, searches = 3, nearest = 1.5, furthest = 8.0, leave = 15.0, unseen_from = 6.0, slow_from = 7.0,
		fine_until = 4.0, most_wind = 8.0, most_rain = 0.05, least_warmth = 9.0, most_snow = 0.05, size_min = 1.2, size_max = 1.6, casts_shadow = false})
	kind.add_skin(&"grasshopper")
	return kind


static func _dragonflies() -> LifeKind:
	var kind: LifeKind = _set_up(Dragonflies.new(), {is_insect = true, searches = 4, nearest = 3.0, furthest = 16.0, leave = 30.0, unseen_from = 15.0, slow_from = 16.0,
		fine_until = 7.0, most_wind = 6.0, most_rain = 0.03, least_warmth = 10.0, most_snow = 0.05, size_min = 1.2, size_max = 1.5, casts_shadow = false})
	kind.add_skin(&"dragonfly")
	return kind


static func _robin() -> LifeKind:
	var kind: LifeKind = _set_up(GroundBirds.new(), {fine_until = 5.5, most_snow = 1.1, nearest = 4.0, furthest = 22.0, leave = 55.0, unseen_from = 32.0, 
		most_wind = 9.0, most_rain = 0.6, size_min = 1.08, size_max = 1.2, shyness = 3.0, step_length = 0.12, roam = 5.0, look_time = 1.6, peck_chance = 0.4, bounding = true,
		voice = &"robin", voices = 2, voice_db = -9.0, call_pause = 12.0})
	kind.add_skin(&"robin", {&"beats": 13.3, &"fluff": 0.0035, &"tail_bob": 0.10, &"tail_speed": 0.7})
	return kind


static func _tits() -> LifeKind:
	var kind: LifeKind = _set_up(GroundBirds.new(), {fine_until = 5.5, most_snow = 1.1, nearest = 5.0, furthest = 24.0, leave = 55.0, unseen_from = 34.0,
		most_wind = 9.0, most_rain = 0.4, size_min = 1.08, size_max = 1.2, shyness = 3.8, step_length = 0.11, roam = 5.0, look_time = 0.6, moves_on = 16.0, bounding = true,
		voice = &"tit", voices = 2, voice_db = -11.0, call_pause = 8.0, perches = _perches})
	kind.add_skin(&"great_tit", {&"beats": 11.7, &"fluff": 0.0025})
	return kind


static func _jays() -> LifeKind:
	var kind: LifeKind = _set_up(GroundBirds.new(), {most_snow = 1.1, nearest = 9.0, furthest = 34.0, leave = 90.0, unseen_from = 55.0,
		most_wind = 9.0, most_rain = 0.4, shyness = 8.0, step_length = 0.26, roam = 6.0, look_time = 1.3, flight_pace = 8.0, flight_high = 5.0, flap = 0.9, moves_on = 25.0, fine_until = 16.0,
		voice = &"jay", voices = 2, voice_db = -7.0, call_pause = 22.0})
	kind.add_skin(&"jay", {&"beats": 7.4})
	return kind


static func _starlings() -> LifeKind:
	var kind: LifeKind = _set_up(GroundBirds.new(), {fine_until = 7.0, nearest = 12.0, furthest = 42.0, leave = 120.0, unseen_from = 75.0, slow_from = 45.0,
		most_wind = 9.0, most_rain = 0.4, shyness = 9.0, hops = false, walk_pace = 0.55, peck_chance = 0.75, look_time = 0.5, spread = 5.0, roam = 9.0, moves_on = 22.0, flight_pace = 11.0,
		flight_high = 9.0, flap = 0.8, voice = &"starling", voices = 2, voice_db = -9.0, call_pause = 7.0})
	kind.add_skin(&"starling", {&"beats": 10.5})
	return kind


static func _starlings_in_the_air() -> LifeKind:
	var kind: LifeKind = _set_up(SkyCirclers.new(), {fine_until = 10.0, nearest = 25.0, furthest = 80.0, leave = 300.0, unseen_from = 170.0, slow_from = 90.0,
		most_wind = 8.0, most_rain = 0.2, casts_shadow = false, radius_min = 11.0, radius_max = 21.0, high_min = 18.0, high_max = 26.0, pace = 11.0, flapping = 0.85,
		together = true, voice = &"starling", voices = 2, voice_db = -5.0, call_pause = 12.0})
	kind.add_skin(&"starling", {&"beats": 10.5})
	return kind


static func _ravens() -> LifeKind:
	var kind: LifeKind = _set_up(GroundBirds.new(), {most_snow = 1.1, nearest = 15.0, furthest = 50.0, leave = 160.0, unseen_from = 100.0,
		slow_from = 80.0, most_wind = 14.0, most_rain = 0.7, shyness = 13.0, hops = false, walk_pace = 0.42, spread = 3.0, roam = 9.0, look_time = 2.0, flight_pace = 10.0, flight_high = 9.0, flap = 0.62,
		fine_until = 24.0, moves_on = 30.0, voice = &"raven", voices = 2, voice_db = -4.0, call_pause = 26.0})
	kind.add_skin(&"raven", {&"beats": 4.0})
	return kind


static func _stork() -> LifeKind:
	var kind: LifeKind = _set_up(GroundBirds.new(), {searches = 4, nearest = 22.0, furthest = 65.0, leave = 180.0, unseen_from = 120.0,
		slow_from = 90.0, most_wind = 8.0, most_rain = 0.4, shyness = 14.0, moves_on = 120.0, hops = false, walk_pace = 0.5, roam = 14.0, spread = 5.0, peck_chance = 0.45,
		look_time = 2.4, flight_pace = 9.0, flight_high = 9.0, flap = 0.5, fine_until = 28.0, voice = &"stork", voices = 1, voice_db = -5.0, call_pause = 80.0, on_roofs = 0.6, perches = _perches})
	kind.add_skin(&"stork", {&"beats": 2.7})
	return kind


## Swallows that fetch mud for their nests from the wet shore.
static func _mud_swallows() -> LifeKind:
	var kind: LifeKind = _set_up(GroundBirds.new(), {fine_until = 6.0, nearest = 6.0, furthest = 24.0, leave = 60.0, unseen_from = 34.0, 
		most_wind = 6.0, most_rain = 0.1, size_min = 1.08, size_max = 1.2, shyness = 4.5, hops = false, walk_pace = 0.12, roam = 1.2, spread = 0.7, peck_chance = 0.85, look_time = 0.5,
		moves_on = 9.0, flight_pace = 9.0, flight_high = 3.0})
	kind.add_skin(&"swallow", {&"beats": 8.0})
	return kind


static func _bats() -> LifeKind:
	var kind: LifeKind = _set_up(Swallows.new(), {fine_until = 6.0, nearest = 5.0, furthest = 26.0, leave = 60.0, unseen_from = 30.0, slow_from = 40.0,
		most_wind = 5.0, most_rain = 0.05, least_warmth = 5.0, most_snow = 0.1, size_min = 1.0, size_max = 1.2, casts_shadow = false, pace = 5.0, turn_speed = 4.5,
		hunting_radius = 13.0, low_share = 0.0, highest = 5.5, restless = 1.0, near_houses = true, voice = &"bat"})
	kind.add_skin(&"bat")
	return kind


static func _lizards() -> LifeKind:
	var kind: LifeKind = _set_up(SunSeekers.new(), {searches = 2, nearest = 2.0, furthest = 12.0, leave = 22.0, unseen_from = 9.0, slow_from = 10.0, fine_until = 6.0,
		most_wind = 6.0, most_rain = 0.02, most_cloud = 0.6, least_warmth = 8.0, most_snow = 0.05, size_min = 0.95, size_max = 1.15})
	kind.add_skin(&"lizard")
	return kind


static func _squirrels() -> LifeKind:
	var kind: LifeKind = _set_up(TrunkClimbers.new(), {fine_until = 9.0, most_snow = 1.1, searches = 5, nearest = 5.0, furthest = 26.0, leave = 60.0, unseen_from = 40.0, slow_from = 40.0,
		most_wind = 8.0, most_rain = 0.2, size_min = 1.0, size_max = 1.12})
	kind.add_skin(&"squirrel")
	return kind


static func _fox() -> LifeKind:
	var kind: LifeKind = _set_up(ShyBeasts.new(), {most_snow = 1.1, nearest = 18.0, furthest = 48.0, leave = 140.0, unseen_from = 95.0, slow_from = 80.0, 
		most_wind = 10.0, most_rain = 0.6, shyness = 14.0, alert = 26.0, walk_pace = 1.1, run_pace = 8.0, leap = 0.12, roam = 24.0, fine_until = 24.0, voice = &"fox"})
	kind.add_skin(&"fox")
	return kind


static func _hedgehog() -> LifeKind:
	var kind: LifeKind = _set_up(Herd.new(), {fine_until = 9.0, searches = 3, nearest = 4.0, furthest = 18.0, leave = 40.0, unseen_from = 20.0, slow_from = 24.0, 
		most_wind = 8.0, most_rain = 0.4, least_warmth = 3.0, most_snow = 0.1, walk_pace = 0.16, spread = 1.0, roam = 7.0, steps_aside = 0.9, notices = 2.5, lies = 0.0, chews = false,
		voice = &"hedgehog", voices = 1, voice_db = -14.0, call_pause = 25.0})
	kind.add_skin(&"hedgehog")
	return kind


# --- Of the house -------------------------------------------------------------------

static func _dog() -> LifeKind:
	var kind: LifeKind = _set_up(Herd.new(), {fine_until = 17.0, most_snow = 1.1, nearest = 6.0, furthest = 36.0, leave = 95.0, unseen_from = 75.0, slow_from = 50.0, 
		most_wind = 10.0, most_rain = 0.3, size_min = 0.94, size_max = 1.04, walk_pace = 0.95, spread = 2.0, roam = 9.0, steps_aside = 1.0, notices = 8.0, lies = 0.6, sits = 0.35, chews = false,
		solid = Vector2(0.26, 0.13), voice = &"dog", voices = 2, voice_db = -5.0, call_pause = 70.0})
	kind.add_skin(&"dog")
	return kind


static func _cows() -> LifeKind:
	var kind: LifeKind = _set_up(Herd.new(), {fine_until = 15.0, searches = 3, nearest = 12.0, furthest = 48.0, leave = 190.0, unseen_from = 130.0, slow_from = 80.0,
		most_wind = 9.0, most_rain = 0.5, most_snow = 0.25, size_min = 0.95, size_max = 1.05, walk_pace = 0.6, spread = 8.0, roam = 14.0, steps_aside = 1.9,
		notices = 8.0, lies = 0.3, solid = Vector2(0.62, 0.30), voice = &"cow", voices = 2, voice_db = 0.0, call_pause = 60.0})
	_set_up(kind, {leader_skin = 0, young_from = 7, licks = 0.12, bell = &"cowbell", chew_sound = &"cow_chew", breath_sound = &"cow_breath"})
	# Red ones most of all; no herd looks like one breed.
	for id: StringName in [&"cow_lead", &"cow_red", &"cow_dark", &"cow_red", &"cow_fawn", &"cow_pied", &"cow_striped", &"calf_red", &"calf_pied", &"calf_dark"]:
		kind.add_skin(id)
	return kind


static func _goats() -> LifeKind:
	var kind: LifeKind = _set_up(Herd.new(), {fine_until = 12.0, searches = 3, nearest = 9.0, furthest = 40.0, leave = 140.0, unseen_from = 100.0, slow_from = 60.0,
		most_wind = 9.0, most_rain = 0.4, most_snow = 0.25, size_min = 0.92, size_max = 1.05, walk_pace = 0.6, spread = 5.0, roam = 10.0, steps_aside = 1.6,
		notices = 9.0, lies = 0.25, solid = Vector2(0.30, 0.15), voice = &"goat", voices = 3, voice_db = -4.0, call_pause = 28.0, young_from = 4, licks = 0.05, chew_beat = 1.6})
	for id: StringName in [&"goat_chestnut", &"goat_white", &"goat_pied", &"goat_grey", &"kid_chestnut", &"kid_white"]:
		kind.add_skin(id)
	return kind


static func _geese() -> LifeKind:
	var kind: LifeKind = _set_up(GroundBirds.new(), {fine_until = 18.0, most_snow = 1.1, searches = 3, nearest = 8.0, furthest = 40.0, leave = 110.0, unseen_from = 75.0, 
		most_wind = 10.0, most_rain = 0.8, shyness = 1.8, hops = false, walk_pace = 0.35, spread = 2.6, roam = 6.0, peck_chance = 0.7, look_time = 1.6, flies = false,
		voice = &"goose", voices = 3, voice_db = -7.0, call_pause = 12.0})
	kind.add_skin(&"goose")
	kind.add_skin(&"goose_pied")
	return kind
