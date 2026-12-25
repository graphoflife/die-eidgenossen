class_name LandTraces
extends RefCounted
## What people have changed in the land for good: felled trees, logs,
## burst rocks. Lasts until the game is closed; there is no saved
## game yet. Only numbers and names, no nodes, so a saved game can take it as it is.

## Work of one place in one year.
class Work:
	var trees: Dictionary[Vector3i, Dictionary] = {}
	var logs: Array[Dictionary] = []
	## By struck_tree.gd and struck_rock.gd: what blows have felled and burst.
	var felled: Dictionary[Vector3i, Dictionary] = {}
	var burst: Dictionary[Vector3i, bool] = {}


static var _places: Dictionary[String, Work] = {}
## Parts of a place may be built on several cores at once.
static var _lock := Mutex.new()


## The work done in the place that is open now. Ask when the place is built and
## keep the answer: while it closes, the next one may already be chosen.
static func here() -> Work:
	_lock.lock()
	var id: String = "%s %d" % [TerrainShape.place, WorldTime.year]
	# Squares of the open land differ only in where they lie.
	var true_land := TerrainShape.shared() as TrueShape
	if true_land != null:
		id += " %d %d" % [roundi(true_land.zero.x), roundi(true_land.zero.y)]
	if not _places.has(id):
		_places[id] = Work.new()
	var found: Work = _places[id]
	_lock.unlock()
	return found


## The land is untouched again. Open the place anew afterwards.
static func forget() -> void:
	_places.clear()


## Decimetres: the same thing stands at the same spot each time.
static func spot(at: Vector3) -> Vector3i:
	return Vector3i((at * 10.0).round())


## Puts felled trees and logs back. forest.gd calls it once it stands.
static func bring_back(parent: Node) -> void:
	var work: Work = here()
	for data: Dictionary in work.trees.values():
		parent.add_child(FallingTree.from_memory(data))
	for data: Dictionary in work.felled.values():
		var struck: StruckTree = StruckTree.from_memory(data)
		if struck != null:
			parent.add_child(struck)
	for data: Dictionary in work.logs:
		parent.add_child(LogPiece.from_memory(data))
