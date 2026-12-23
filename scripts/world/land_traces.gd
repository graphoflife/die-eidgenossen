class_name LandTraces
extends RefCounted
## What people have changed in the land for good: felled trees, logs, split
## rocks, emptied clefts. Lasts until the game is closed; there is no saved
## game yet. Only numbers and names, no nodes, so a saved game can take it as it is.

## Work of one place in one year.
class Work:
	var trees: Dictionary[Vector3i, Dictionary] = {}
	var rocks: Dictionary[Vector3i, Dictionary] = {}
	var logs: Array[Dictionary] = []


static var _places: Dictionary[String, Work] = {}


## The work done in the place that is open now. Ask when the place is built and
## keep the answer: while it closes, the next one may already be chosen.
static func here() -> Work:
	var id: String = "%s %d" % [TerrainShape.place, WorldTime.year]
	# Squares of the open land differ only in where they lie.
	var true_land := TerrainShape.shared() as TrueShape
	if true_land != null:
		id += " %d %d" % [roundi(true_land.zero.x), roundi(true_land.zero.y)]
	if not _places.has(id):
		_places[id] = Work.new()
	return _places[id]


## Decimetres: the same thing stands at the same spot each time.
static func spot(at: Vector3) -> Vector3i:
	return Vector3i((at * 10.0).round())


## Puts felled trees and logs back. A place calls it once its forest stands.
static func bring_back(parent: Node) -> void:
	var work: Work = here()
	for data: Dictionary in work.trees.values():
		parent.add_child(FallingTree.from_memory(data))
	for data: Dictionary in work.logs:
		parent.add_child(LogPiece.from_memory(data))
