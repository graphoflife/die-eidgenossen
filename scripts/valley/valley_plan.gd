class_name ValleyPlan
extends RefCounted
## Names and places of the valley, from data/valley/land.json. Everybody who puts
## something into the valley takes the points from here, never by copied numbers.

const FILE: JSON = preload("res://data/valley/land.json")


## Metres from the well: x east, y = z south.
static func point(id: String) -> Vector2:
	return _at(FILE.data.points[id])


static func points() -> Dictionary:
	return FILE.data.points


static func line(id: String) -> PackedVector2Array:
	return _line(FILE.data.lines[id])


## Passages under the rock, see CoveredWay.
static func caves() -> Dictionary:
	return FILE.data.caves


## Groups of great stones in the meadows by name: rows of [x, z, half width], see ValleyWayside.
static func boulders() -> Dictionary:
	return FILE.data.meadows.boulders


## Names of the "walls" or "hedges" in the meadows.
static func meadow_lines(kind: String) -> Array:
	return FILE.data.meadows[kind].keys()


static func meadow_line(kind: String, id: String) -> PackedVector2Array:
	return _line(FILE.data.meadows[kind][id])


## Outline of the level ground.
static func floor_ring() -> PackedVector2Array:
	return _line(FILE.data.floor)


static func _line(raw: Array) -> PackedVector2Array:
	var found := PackedVector2Array()
	for pair: Array in raw:
		found.append(_at(pair))
	return found


static func _at(pair: Array) -> Vector2:
	return Vector2(pair[0], pair[1])
