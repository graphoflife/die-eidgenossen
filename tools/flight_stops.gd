class_name FlightStops
extends RefCounted
## All goals of a journey, read from the data: regions in each of their times,
## landscapes and missions, the moments of the chapel bridge, open land inside
## the finely measured squares and elsewhere, practice world, title. What is
## added to the data is in here by itself.

## Years an open spot is visited in.
const OPEN_YEARS: Array[int] = [1478, 2025]
const NEVER: int = 100000
## The way one leaves a place, by turns.
const LEAVING: Array[StringName] = [&"on foot", &"horse", &"skis", &"sledge", &"ladder", &"tray", &"sitting", &"ship", &"rowing boat"]
const SEASONS: Array[StringName] = [&"summer", &"autumn", &"winter", &"spring"]


## {id, kind, name, year, and what the kind needs}
static func all() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for region: Dictionary in Regions.all():
		var year: int = _year_of(region)
		found.append({id = "region " + String(region.id), kind = &"region", to = StringName(region.id), year = year, point = region.middle})
	for region: Dictionary in Regions.all():
		# The same spot in another time, where the data knows another one.
		for other: Dictionary in Regions.all():
			if other.id != region.id and (other.middle as Vector2).distance_to(region.middle) < 1000.0 and not WorldTime.holds(other, _year_of(region)):
				found.append({id = "from %s to its time %d" % [region.id, _year_of(other)], kind = &"year", to = StringName(region.id), year = _year_of(region), then = _year_of(other), point = region.middle})
	for folder: String in [Cards.LANDSCAPES, Cards.MISSIONS]:
		for card: Dictionary in Cards.all(folder):
			# A quest of a package may lie in the practice world, without a place on the map.
			if not card.has("middle"):
				continue
			found.append({id = "card " + String(card.id), kind = &"card", card = card, year = int(card.year), point = card.middle})
	for text: String in BridgeTimes.VISITS:
		found.append({id = "bridge " + text, kind = &"bridge", text = text, year = int(BridgeTimes.VISITS[text][0]), point = Plan1478.ZERO})
	for file: String in ResourceLoader.list_directory(SwissLand.FINE_FOLDER):
		if file.ends_with(".json"):
			var square: Dictionary = (load(SwissLand.FINE_FOLDER + file) as JSON).data
			var side: Vector2 = (load(SwissLand.FINE_FOLDER + String(square.picture)) as Image).get_size() * SwissLand.MIDDLE_STEP
			var at := Vector2(square.corner[0] + side.x * 0.5, square.corner[1] - side.y * 0.5)
			found.append({id = "open land " + file.get_basename(), kind = &"open", point = at, year = OPEN_YEARS[found.size() % 2]})
	# Far apart: the corners of the country.
	for spot: Array in [["Geneva", 500500, 119000], ["Basel", 612500, 268500], ["Chiasso", 722500, 78500], ["St Gallen", 746500, 253500], ["Muestair", 829000, 167500]]:
		found.append({id = "open land " + String(spot[0]), kind = &"open", point = Vector2(spot[1], spot[2]), year = OPEN_YEARS[found.size() % 2]})
	found.append({id = "walking on over a border", kind = &"border", point = Vector2(612500, 200500), year = 1478})
	for id: StringName in Journey.SCENES:
		found.append({id = "practice world" if id == &"dev" else String(id), kind = &"scene", to = id, year = 0, point = Vector2.INF})
	found.append({id = "title", kind = &"title", year = 0, point = Vector2.INF})
	return found


## Their own time: the year in the id, else one that is allowed.
static func _year_of(region: Dictionary) -> int:
	var tail: String = String(region.id).get_slice("_", String(region.id).get_slice_count("_") - 1)
	var year: int = int(tail) if tail.is_valid_int() else WorldTime.STORY_YEAR
	return clampi(year, int(region.get("from", -NEVER)), int(region.get("to", NEVER)))
