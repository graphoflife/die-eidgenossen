class_name QuestThing
extends Node3D
## Something a quest puts into its place: a tree, a bridge, a post. The kinds stand
## in things/, their names in QuestFile.thing_kinds. Each has
##   static check(thing, quest, check)   is it written well?
## It may tell the quest what the player has done, with run.learn(). What it looks
## like after that must follow from run.facts: it is built anew after every start.

const COMMON: Array[String] = ["kind", "at"]

var thing: Dictionary
var run: QuestRun


func point(field: String) -> Vector2:
	return QuestFile.vector(run.quest.points[thing[field]])


func ground(field: String, above: float = 0.0) -> Vector3:
	return TerrainShape.shared().on_ground(point(field), above)


## Turned so that -z points from `at` to `towards`.
func turn() -> Basis:
	var to: Vector2 = point("towards") - point("at")
	return Basis(Vector3.UP, atan2(-to.x, -to.y))


static func check_points(what: Dictionary, fields: Array[String], quest: Dictionary, c: PackageCheck) -> void:
	for field: String in fields:
		c.one_of(what, field, QuestFile.names(quest, "points"))
