extends Node
## Open tools/make_town.tscn and press F6 (or run it with --headless): lays out the town
## of a recipe and writes the file of its places. Run it again after changing recipe or land.

@export var place: StringName = &"valley"
@export_file("*.json") var recipe_file: String = "res://data/valley/town.json"
@export_file("*.json") var places_file: String = "res://data/valley/town_places.json"

const PATH_LONG: float = 4.5          ## metres of trodden ground before the lowest step


func _ready() -> void:
	TerrainShape.use(place)
	var shape: TerrainShape = TerrainShape.shared()
	var recipe: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(recipe_file))
	var layout := TownLayout.new()
	layout.land = func(at: Vector2) -> float: return shape.height_at(at.x, at.y)
	layout.water = func(at: Vector2) -> float: return shape.water_level_at(at.x, at.y)
	layout.point = ValleyPlan.point
	layout.line = ValleyPlan.line
	if shape is VillageShape:
		var village := shape as VillageShape
		layout.point = village.town_point
		layout.line = village.town_line
		layout.land = village.town_land
	layout.lay(recipe)
	var buildings: Array[Dictionary] = []
	for one: Array in layout.placed:
		buildings.append(_describe(one, layout))
	var things: Array[Dictionary] = []
	for one: Array in layout.placed:
		if float(one[1].get("yard", 0.0)) > 0.0:
			var size: Vector2 = one[4] - Vector2.ONE * 0.8
			things.append({"kind": "churchyard", "by": one[0], "at": _pair(one[2]), "facing": snappedf(one[3], 0.1), "size": _pair(size)})
	for one: Array in layout.things:
		var made: Dictionary = {"kind": one[0], "by": one[1], "at": _pair(one[2]), "facing": snappedf(one[3], 0.1), "size": _pair(one[4])}
		if one[0] == "smithy" and buildings.any(func(house: Dictionary) -> bool: return house.name == one[1] and house.has("forge")):
			made.anvil = false
		things.append(made)
	var doors: Array[Dictionary] = []
	for one: Dictionary in recipe.get("rock_doors", []):
		doors.append(_rock_door(one, shape))
	var ring: Array = []
	for i: int in 24:
		ring.append(_pair(layout.middle + Vector2.from_angle(TAU * i / 24.0) * layout.radius))
	var folk: Array[Dictionary] = _people(recipe, layout, {"buildings": buildings, "things": things})
	var about: String = "Written by tools/make_town.tscn from %s. Do not change by hand. Metres from the well: x east, z south; heights as in the game." % recipe_file.get_file()
	var file: FileAccess = FileAccess.open(places_file, FileAccess.WRITE)
	file.store_string(JSON.stringify({"about": about, "square": ring, "buildings": buildings, "things": things, "rock_doors": doors, "people": folk}, "\t") + "\n")
	file.close()
	for problem: String in layout.problems:
		print("PROBLEM ", problem)
	print("%d of %d buildings placed" % [buildings.size(), recipe.houses.size()])
	print("%d of %d things placed" % [layout.things.size(), recipe.get("things", []).size()])
	get_tree().quit(1 if layout.problems.size() > 0 else 0)


## Who lives here: every part of the day with its place and the way to it.
func _people(recipe: Dictionary, layout: TownLayout, places: Dictionary) -> Array[Dictionary]:
	var roads: Array = []
	for id: String in recipe.ways:
		roads.append([layout.line.call(id), recipe.ways[id]])
	for building: Dictionary in places.buildings:
		roads.append([TownPlaces._points(building.path), TownPlaces.PATH_WIDE])
	var routes := FolkRoutes.new(places, layout.middle, layout.land, layout.water, roads)
	var stops := FolkStops.new(places.buildings, places.things)
	var found: Array[Dictionary] = []
	for person: Dictionary in recipe.get("people", []):
		var day: Array[Dictionary] = []
		for part: Array in FolkStops.DAYS[person.day]:
			var stop: Dictionary = stops.find(part[1], person)
			if stop.is_empty():
				continue
			stop.from = part[0]
			day.append(stop)
		var home: Dictionary = stops.building(person.home).duplicate()
		home.end = stops.home_end(person)
		for i: int in day.size():
			day[i].way = _walk(routes, stops, day[i - 1], day[i], home).map(_pair)
			if day[i].act != "home":
				day[i].back = _walk(routes, stops, day[i], {"act": "home"}, home).map(_pair)
		for stop: Dictionary in day:
			stop.at = _pair(stop.at)
			stop.facing = snappedf(fposmod(stop.facing, 360.0), 0.1)
			if stop.has("gate"):
				stop.erase("gate")
			if stop.has("ring"):
				stop.ring = (stop.ring as Array).map(_pair)
		found.append({"name": person.name, "who": person.who, "trade": person.trade, "home": person.home, "seed": person.seed, "day": day})
	layout.problems.append_array(routes.problems)
	layout.problems.append_array(stops.problems)
	print("%d of %d people have a day" % [found.size(), recipe.get("people", []).size()])
	return found


## Out of a door by its steps, across the town, and in by the steps of another door.
func _walk(routes: FolkRoutes, stops: FolkStops, from: Dictionary, to: Dictionary, home: Dictionary) -> Array:
	if [from.act, to.act].has("home") and (from.has("gate") or to.has("gate")):
		# Along the landing, from the door to the gate of the same house.
		var along: Array = Array(home.end) + [Vector2(home.door[0], home.door[2])] + (from if from.has("gate") else to).gate + [(from if from.has("gate") else to).at]
		if from.has("gate"):
			along.reverse()
		return along
	var first: Array = _inside(stops, from, home)
	var last: Array = _inside(stops, to, home)
	last.reverse()
	var line: Array = first.slice(0, -1)
	line.append_array(Array(routes.between(first[-1], last[0])))
	line.append_array(last.slice(1))
	return line


## From a place to where the open town begins.
func _inside(stops: FolkStops, stop: Dictionary, home: Dictionary) -> Array:
	if stop.act == "home":
		return Array(home.end) + Array(TownPlaces._points([[home.door[0], home.door[2]]] + home.path.slice(0, -1)))
	if stop.act == "inn":
		var inn: Dictionary = stops.building("inn")
		return [stop.at, Vector2(inn.room.inside[0], inn.room.inside[2])] + Array(TownPlaces._points([[inn.door[0], inn.door[2]]] + inn.path.slice(0, -1)))
	return [stop.at]


## A door in a passage under the rock: as wide and high as the passage is there.
func _rock_door(one: Dictionary, shape: TerrainShape) -> Dictionary:
	var at := Vector2(one.at[0], one.at[1])
	for way: CoveredWay in (shape as ValleyShape).covered:
		if way.id == one.cave:
			var here: Vector4 = way.at(at)
			var out: Vector2 = (way.along(0.0)[0] as Vector2) - (way.along(1.0)[0] as Vector2)
			return {"name": one.name, "at": [_short(at.x), _short(shape.height_at(at.x, at.y)), _short(at.y)],
				"facing": snappedf(rad_to_deg(atan2(out.x, out.y)), 0.1), "opening": [_short(here.w * 2.0), _short(here.z - here.y)]}
	push_error("no passage " + String(one.cave))
	return {}


func _describe(one: Array, layout: TownLayout) -> Dictionary:
	var wish: Dictionary = one[1]
	var size: Vector2 = one[4] - Vector2.ONE * float(wish.get("yard", 0.0)) * 2.0
	var found: Dictionary = {"name": one[0], "kind": wish.kind, "at": _pair(one[2]), "facing": snappedf(one[3], 0.1), "wish": {}}
	for key: String in KitWish.WORDS:
		if wish.has(key):
			found.wish[key] = wish[key]
	if wish.has("smokeless"):
		found.smokeless = wish.smokeless
	if wish.has("closed"):
		found.closed = wish.closed
	# From the rounded numbers, as the game will read them.
	var at := Vector2(found.at[0], found.at[1])
	var facing: float = deg_to_rad(found.facing)
	var ahead := Vector2(sin(facing), cos(facing))
	var corners: PackedVector2Array
	var door: Vector3
	var path: Array = []
	if wish.kind == "chapel":
		corners = TownLayout.outline(at, facing, size)
		var level: float = -INF
		for corner: Vector2 in corners:
			level = maxf(level, layout.land.call(corner))
		found.floor = _short(level)
		door = Vector3(at.x + ahead.x * size.y * 0.5, level, at.y + ahead.y * size.y * 0.5)
		path = [Vector2(door.x, door.z)]
		found.room = _nave(at, facing, level)
	else:
		var house := KitHouse.new(KitWish.from(found.wish), at, facing, layout.land, layout.water)
		house.draw()
		corners = house.outline()
		found.floor = _short(house.foot.place.origin.y)
		door = house.door
		for step: Vector3 in house.foot.way_down:
			var on: Vector3 = house.foot.place * step
			path.append(Vector2(on.x, on.z))
		if house.room != null:
			found.room = _room(house)
		if house.has_hall():
			found.hall = true
		if house.has_forge():
			found.forge = _named(house.foot.place, house.forge_spots())
		if house.chimney != Vector3.ZERO:
			found.chimney = [_short(house.chimney.x), _short(house.chimney.y), _short(house.chimney.z)]
	found.outline = Array(corners).map(_pair)
	found.door = [_short(door.x), _short(door.y), _short(door.z)]
	path.append((path[-1] as Vector2) + ahead * PATH_LONG)
	var meets: Vector2 = layout.on_to_way(path[-1], one[0])
	if meets.distance_to(path[-1]) > 1.0:
		path.append(meets)
	found.path = path.map(_pair)
	return found


## Where things of a room stand, in the world, for stories.
func _room(house: KitHouse) -> Dictionary:
	var inside: Vector3 = house.room.size()
	var spots: Dictionary = house.room.spots()
	spots.inside = house.room.middle() + Vector3(house.room.door_at(), 0, inside.z * 0.5 - 1.0)
	if house.room.look.room == "inn":
		spots.middle = house.room.middle()
	var found: Dictionary = {"size": [_short(inside.x), _short(inside.y), _short(inside.z)]}
	found.merge(_named(house.foot.place, spots))
	return found


## The same for a chapel.
func _nave(at: Vector2, facing: float, level: float) -> Dictionary:
	var chapel := Chapel.new()
	var inside: Vector3 = chapel.inner_size()
	chapel.free()
	var stands := Transform3D(Basis(Vector3.UP, facing), Vector3(at.x, level + Chapel.BASE, at.y))
	var spots: Dictionary = KitNave.spots(inside)
	var found: Dictionary = {"size": [_short(inside.x), _short(inside.y + Chapel.VAULT), _short(inside.z)]}
	found.merge(_named(stands, spots))
	return found


func _named(place: Transform3D, spots: Dictionary) -> Dictionary:
	var found: Dictionary = {}
	for id: String in spots:
		var on: Vector3 = place * (spots[id] as Vector3)
		found[id] = [_short(on.x), _short(on.y), _short(on.z)]
	return found


static func _pair(at: Vector2) -> Array:
	return [_short(at.x), _short(at.y)]


static func _short(value: float) -> float:
	return snappedf(value, 0.01)
