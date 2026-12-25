class_name SheetPlan
extends RefCounted
## What stands on the test ground of the building kit: the same house in eight
## places, and each parameter from low to high. Change the wishes here and look again:
## PLACE=kit with the picture tools, shots sheet_place_1..8 and sheet_row_1..8.

const APART: float = 200.0
const FLAT: float = 20.0
## Wishes all houses share; the place decides the rest.
const RECIPE: Dictionary = {"century": 15}
const PLACES: Array[String] = ["flat", "slope", "water", "street", "corner", "hamlet", "alp", "square"]
const PARAMETERS: Array[String] = ["century", "wealth", "age", "size", "density", "mood", "region", "kind"]
const VALUES: Dictionary = {
	"century": [13, 15, 17, 19], "wealth": [0.0, 0.33, 0.67, 1.0], "age": [0.0, 0.33, 0.67, 1.0], "size": [0.0, 0.33, 0.67, 1.0],
	"density": [0.0, 0.33, 0.67, 1.0], "mood": ["warm", "cool", "pale", "bold"], "region": ["alps", "hills", "lowland", "town"], "kind": ["inn", "farm", "smithy", "mill"]}


## Middle of one of the eight places.
static func middle_of(index: int) -> Vector2:
	return Vector2((index % 4 - 1.5) * APART, -330.0 + 190.0 * float(index >= 4))


## Middle of one row of houses of the second sheet.
static func row_of(index: int) -> Vector2:
	return Vector2((index % 4 - 1.5) * APART, 120.0 + 160.0 * float(index >= 4))


## All houses: [wish, middle, facing in degrees, covered sides].
static func houses() -> Array[Array]:
	var found: Array[Array] = []
	for i: int in PLACES.size():
		for house: Array in _of_place(PLACES[i]):
			var words: Dictionary = RECIPE.duplicate()
			words.merge(house[0], true)
			found.append([words, middle_of(i) + (house[1] as Vector2), house[2], house[3] if house.size() > 3 else []])
	for i: int in PARAMETERS.size():
		for k: int in 4:
			# The same luck in the whole row, so that only the parameter differs.
			var words: Dictionary = {"century": 15, "luck": 4100 + i * 7}
			words[PARAMETERS[i]] = VALUES[PARAMETERS[i]][k]
			found.append([words, row_of(i) + Vector2((k - 1.5) * 17.5, 0), 0.0, []])
	return found


static func _of_place(place: String) -> Array[Array]:
	match place:
		"flat":
			return [[{}, Vector2.ZERO, 12.0]]
		"slope":
			return [[{}, Vector2.ZERO, 0.0]]
		"water":
			return [[{}, Vector2(0, -3), 90.0]]
		"street":
			return _street()
		"corner":
			return [[{"density": 0.7, "region": "town", "kind": "shop"}, Vector2(-7, -7), 0.0], [{"density": 0.7, "region": "town"}, Vector2(-15.2, -7.5), 0.0, [3]], [{"density": 0.7, "region": "town"}, Vector2(-7.4, -18), 90.0], [{"density": 0.7, "region": "town"}, Vector2(9, -8), -90.0]]
		"hamlet":
			return [[{"kind": "farm"}, Vector2(-15, -4), 30.0], [{}, Vector2(6, -13), -10.0], [{"kind": "barn"}, Vector2(22, 1), -60.0], [{"kind": "hut"}, Vector2(4, 9), 170.0]]
		"alp":
			return [[{"region": "alps"}, Vector2(-7, 0), 10.0], [{"region": "alps", "kind": "barn"}, Vector2(9, -7), -15.0], [{"region": "alps", "kind": "hut"}, Vector2(13, 10), 5.0]]
		"square":
			return [[{"kind": "inn"}, Vector2(0, -19), 0.0], [{"kind": "smithy"}, Vector2(-19, -9), 65.0], [{"kind": "shop"}, Vector2(18, -10), -60.0], [{}, Vector2(-21, 9), 95.0], [{}, Vector2(21, 8), -92.0]]
	return []


static func _street() -> Array[Array]:
	var row: Array[Array] = []
	for side: float in [-1.0, 1.0]:
		for i: int in 5:
			var words: Dictionary = {"density": 1.0, "region": "town", "kind": "shop" if (i + int(side)) % 3 == 0 else "house", "size": 0.45, "luck": 7001 + i * 13 + int(side) * 91}
			# The gaps between the houses are closed, the ends of the row are not.
			var covered: Array = [2, 3]
			if i == 0:
				covered = [2 if side < 0.0 else 3]
			elif i == 4:
				covered = [3 if side < 0.0 else 2]
			row.append([words, Vector2(side * 7.4, (i - 2) * 6.6), -90.0 * side, covered])
	return row


## Height of the test ground.
static func height(x: float, z: float) -> float:
	var high: float = FLAT
	for i: int in PLACES.size():
		var at: Vector2 = Vector2(x, z) - middle_of(i)
		var here: float = smoothstep(88.0, 52.0, at.length())
		if here <= 0.0:
			continue
		var lift: float = 0.0
		match PLACES[i]:
			"slope":
				lift = clampf(-at.y, -34.0, 40.0) * 0.42
			"water":
				lift = -5.0 * smoothstep(-0.5, 9.0, at.x + 1.2 * sin(at.y * 0.12))
			"corner":
				lift = -at.y * 0.10 - at.x * 0.05
			"hamlet":
				lift = 2.6 * sin(at.x * 0.07 + 0.6) * cos(at.y * 0.06) - at.y * 0.06
			"alp":
				lift = clampf(-at.y, -40.0, 60.0) * 0.30 + 1.6 * sin(at.x * 0.09)
			"square":
				lift = -at.y * 0.05
		high += lift * here
	return high


## Bare and paved ground: metres to it.
static func bare(x: float, z: float) -> float:
	var nearest: float = 9.0
	var street: Vector2 = Vector2(x, z) - middle_of(3)
	nearest = minf(nearest, (street.abs() - Vector2(3.4, 24.0)).max(Vector2.ZERO).length())
	var corner: Vector2 = Vector2(x, z) - middle_of(4)
	nearest = minf(nearest, ((corner - Vector2(0, 2)).abs() - Vector2(26.0, 2.6)).max(Vector2.ZERO).length())
	nearest = minf(nearest, ((corner - Vector2(1.6, -12)).abs() - Vector2(2.4, 14.0)).max(Vector2.ZERO).length())
	nearest = minf(nearest, maxf((Vector2(x, z) - middle_of(7) + Vector2(0, 1)).length() - 12.5, 0.0))
	return nearest
