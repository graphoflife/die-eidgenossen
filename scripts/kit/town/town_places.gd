class_name TownPlaces
extends RefCounted
## Reads a file of places that tools/make_town.tscn wrote: where each house of a town
## stands, its floor, its door. The land, quests and the town itself take it from here.

const PATH_WIDE: float = 0.8          ## half width of the trodden ground before a door
const BESIDE: float = 0.6             ## bare ground along the walls

var square := PackedVector2Array()
var buildings: Array = []
## Yards, gardens and the things of trades: kind, by, at, facing, size.
var things: Array = []
## Doors in passages under the rock: name, at (x, y, z), facing, opening.
var rock_doors: Array = []

## The inhabitants and their day, see FolkCrowd.
var people: Array = []

var _outlines: Array[PackedVector2Array] = []
var _grounds: Array[PackedVector2Array] = []
var _paths: Array[PackedVector2Array] = []


func _init(file: String) -> void:
	if not FileAccess.file_exists(file):
		return
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(file))
	square = _points(data.square)
	buildings = data.buildings
	things = data.get("things", [])
	rock_doors = data.get("rock_doors", [])
	people = data.get("people", [])
	for thing: Dictionary in things:
		if thing.kind != "churchyard":
			_grounds.append(TownLayout.outline(Vector2(thing.at[0], thing.at[1]), deg_to_rad(thing.facing), Vector2(thing.size[0], thing.size[1])))
	for building: Dictionary in buildings:
		_outlines.append(_points(building.outline))
		_paths.append(_points(building.path))


func find(id: String) -> Dictionary:
	for building: Dictionary in buildings:
		if building.name == id:
			return building
	return {}


## Metres to the nearest house, door path or the square, 0 inside.
## Whoever only asks within some metres gets his answer sooner; more than that comes back as that.
func distance(at: Vector2, within: float = INF) -> float:
	var nearest: float = within if square.is_empty() else minf(TownLayout.to_outline(square, at), within)
	for i: int in _outlines.size():
		# Far away the exact distance does not matter.
		if at.distance_to(_outlines[i][0]) - 30.0 > nearest:
			continue
		nearest = minf(nearest, maxf(TownLayout.to_outline(_outlines[i], at) - BESIDE, 0.0))
		nearest = minf(nearest, maxf(TownLayout.nearest_on(_paths[i], at).distance_to(at) - PATH_WIDE, 0.0))
	for ground: PackedVector2Array in _grounds:
		if at.distance_to(ground[0]) - 12.0 < nearest:
			nearest = minf(nearest, TownLayout.to_outline(ground, at))
	return nearest


static func _points(raw: Array) -> PackedVector2Array:
	var found := PackedVector2Array()
	for pair: Array in raw:
		found.append(Vector2(pair[0], pair[1]))
	return found
