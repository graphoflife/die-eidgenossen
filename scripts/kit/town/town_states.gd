class_name TownStates
extends RefCounted
## What has become of the houses of a town. A quest says it, KitTown reads it when it
## is built: a house changes between two loads, never before one's eyes.
##
## TownStates.change(&"valley", "cooper", "dead")
## Words: open, shuttered (away: shutters closed, no smoke, no light), dead (the same,
## the door nailed up, no flowers); for the house with the table laid, cleared, one.

const STATES: Array[String] = ["open", "shuttered", "dead"]

## usual; indoors = an empty street, but smoke and light; away = nobody at all.
const PEOPLE: Array[String] = ["usual", "indoors", "away"]

static var _now: Dictionary = {}
static var _people: Dictionary[StringName, String] = {}


static func change(place: StringName, house: String, state: String) -> void:
	if state not in STATES and state not in KitRoom.WAITING:
		push_error("a house cannot be \"%s\"" % state)
		return
	_now["%s/%s" % [place, house]] = state


## Whether the inhabitants may be out of doors. Counts at once; they walk home where one sees them.
static func people(place: StringName, state: String) -> void:
	if state not in PEOPLE:
		push_error("people cannot be \"%s\"" % state)
		return
	_people[place] = state


static func people_of(place: StringName) -> String:
	return _people.get(place, "usual")


## All houses and people as the recipe has them: when a quest is left or begins again.
static func forget() -> void:
	_now.clear()
	_people.clear()


## Puts it into the words of one building of the places file.
static func words(place: StringName, building: Dictionary) -> Dictionary:
	var wish: Dictionary = building.wish.duplicate()
	var state: String = _now.get("%s/%s" % [place, building.name], "")
	if state in KitRoom.WAITING:
		wish.room = state
	elif state != "":
		wish.state = state
	return wish
