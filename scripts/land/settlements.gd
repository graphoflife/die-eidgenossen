class_name Settlements
extends RefCounted
## Towns and villages of the big map that nobody has modelled in the current
## year. data/settlements.json, one line each:
##   name, middle (Swiss coordinates), houses = [year, number] in order,
##   town = true for red roofs, wall = its towers in a row, plan = true if the
##   houses stand as in Plan1478 while that region is there, from and to as in
##   Regions, source.
## Places and numbers without a source are rough guesses, not looked up.

const FILE: String = "res://data/settlements.json"


static func valid() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for place: Dictionary in (load(FILE) as JSON).data:
		if WorldTime.holds(place) and houses_now(place) > 0:
			found.append(place)
	return found


static func middle_of(place: Dictionary) -> Vector2:
	return Vector2(place.middle[0], place.middle[1])


## Between two known years the number grows evenly.
static func houses_now(place: Dictionary) -> int:
	var known: Array = place.houses
	var year: int = WorldTime.year
	if year <= int(known[0][0]):
		return known[0][1]
	for i: int in range(1, known.size()):
		if year <= int(known[i][0]):
			return roundi(remap(year, known[i - 1][0], known[i][0], known[i - 1][1], known[i][1]))
	return known[-1][1]
