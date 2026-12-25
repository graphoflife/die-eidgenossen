class_name TableThing
extends QuestThing
## "table": the laid table in the room of a house is laid for others, once a fact is known.
##   at       a point near it, like the door of the house
##   places   1 or 5
##   on       a fact

## The table of a house stands within this of its door, metres.
const WITHIN: float = 12.0
const LOOKS_EVERY: float = 0.3

var _next: float = 0.0
var _table: KitTable
var _before: int = 0


static func check(what: Dictionary, quest: Dictionary, c: PackageCheck) -> void:
	c.only(what, COMMON + (["places", "on"] as Array[String]))
	check_points(what, ["at"], quest, c)
	c.number(what, "places", 1, 5)
	c.one_of(what, "on", QuestFile.facts(quest))


## Rooms come and go with the player, so it looks again and again.
func _process(delta: float) -> void:
	_next -= delta
	if _next > 0.0:
		return
	_next = LOOKS_EVERY
	if not run.facts.has(thing.on):
		return
	var at: Vector3 = ground("at")
	for one: KitTable in get_tree().get_nodes_in_group(KitTable.GROUP):
		if one != _table and one.global_position.distance_to(at) < WITHIN:
			_table = one
			_before = one.places
			one.lay(int(thing.places))


func _exit_tree() -> void:
	if is_instance_valid(_table) and _table.is_inside_tree():
		_table.lay(_before)
