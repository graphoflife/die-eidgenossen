class_name Findings
extends RefCounted
## What the checker found: kind, who made it, where. Places close together count once.

const SAME_PLACE: float = 2.0

## What a finding usually means, for people and helpers who did not write the checker.
const CAUSES: Dictionary[String, String] = {
	"gap in the wall": "the wall is missing here, or it does not reach the water",
	"step in the top": "two neighbouring pieces have different heights",
	"offset in the face": "two neighbouring pieces do not share their corners",
	"one does not stand on the wall": "collision and shape of the wall have different heights",
	"step in a street": "the floor jumps by more than 22 cm: a thing stands in the street, or a bridge or paving ends above the land",
	"invisible wall": "collision without a visible thing: the solid volume is larger than the shape",
	"one walks through": "a thing one sees has no collision, or a smaller one",
	"house floats, seen": "the wall ends above the land",
	"house floats, one walks below": "the collision of the house ends above the land",
	"front is sunk": "the land at a front corner lies higher than the doorstep",
	"door too high": "the doorstep lies high above the street and has no steps",
	"hangs in the air": "a solid volume without anything below it",
	"bumps on the way": "a walker on this street cannot go straight on",
	"stuck": "a walker cannot get past this place on either side",
	"trap": "one cannot get away from here in any direction",
}

var _places: Dictionary[String, Array] = {}
var _cells: Dictionary[String, bool] = {}


func add(kind: String, maker: String, at: Vector3, how_much: float = 0.0) -> void:
	var cell: String = "%s|%s|%d|%d" % [kind, maker, floori(at.x / SAME_PLACE), floori(at.z / SAME_PLACE)]
	if _cells.has(cell):
		return
	_cells[cell] = true
	var key: String = "%s  %s" % [kind, maker]
	if not _places.has(key):
		_places[key] = []
	_places[key].append([snappedf(at.x, 0.1), snappedf(at.z, 0.1), snappedf(at.y, 0.01), snappedf(how_much, 0.01)])


func count() -> int:
	return _cells.size()


func report(file: String) -> void:
	var keys: Array = _places.keys()
	keys.sort()
	print("places are given as [east, south, height, how much] in metres from the middle of the place")
	for key: String in keys:
		var worst: Array = _places[key].duplicate()
		worst.sort_custom(func(a: Array, b: Array) -> bool: return a[3] > b[3])
		print("%5d  %s   worst: %s" % [_places[key].size(), key, worst.slice(0, 3)])
		print("       cause: %s" % CAUSES.get(key.get_slice("  ", 0), "unknown"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.godot/check"))
	FileAccess.open("res://.godot/check/%s.json" % file, FileAccess.WRITE).store_string(JSON.stringify(_places))
