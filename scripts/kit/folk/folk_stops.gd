class_name FolkStops
extends RefCounted
## What people of a town do in the course of a day and where they stand while doing it.
## Only the layout tool asks this; the game reads the finished places.

## Days a recipe may name: from which hour, where.
const DAYS: Dictionary = {
	"trade": [[6.5, "work"], [12.0, "home"], [13.0, "work"], [18.0, "home"]],
	"trade_inn": [[7.0, "work"], [12.0, "home"], [13.0, "work"], [18.0, "inn"], [20.7, "home"]],
	"water": [[7.0, "well"], [10.5, "home"], [13.5, "door"], [16.0, "well"], [18.3, "home"]],
	"child": [[8.5, "play"], [12.0, "home"], [13.2, "play"], [18.0, "home"]],
	"bench": [[9.0, "bench"], [12.0, "home"], [14.0, "bench"], [18.0, "inn"], [20.5, "home"]],
	"cart": [[7.5, "cart_away"], [9.5, "cart_home"], [12.0, "home"], [13.2, "cart_away"], [15.2, "cart_home"], [18.0, "inn"], [20.8, "home"]],
	"door": [[7.5, "door"], [12.0, "home"], [13.5, "door"], [17.5, "home"]],
}
## Work beside the things of a yard: where in their frame (x along, z away from the house),
## which way one looks (degrees, 0 = towards the house), and the movement.
const WORK: Dictionary = {
	"baker": [Vector2(1.9, -0.62), 180.0, "knead"], "smithy": [Vector2(0.6, 0.80), 0.0, "hammer"],
	"weaver": [Vector2(0.2, 0.0), 0.0, "hang"], "cooper": [Vector2(0.22, -0.25), -90.0, "hammer"],
	"fisher": [Vector2(1.3, 0.55), 0.0, "hang"], "washing": [Vector2(0.4, 0.55), 0.0, "hang"]}
const GARDEN_EDGE: float = 0.30
## Places at the trough, in its frame.
const WELL: Array = [[Vector2(-0.55, 0.72), 0.0], [Vector2(0.35, -0.72), 180.0], [Vector2(0.75, 0.72), 0.0]]
## Feet of somebody on the round bench, from the trunk; hips are behind the feet.
const BENCH_FEET: float = 1.62
## So far inside the front door people are out of sight.
const HALL: float = 1.75
const PLAY_ROUND: float = 3.1
## Feet at the tables of an inn, from the middle of the room, and where they look; see InnFurniture.
const INN: Array = [[Vector2(-1.95, 1.98), 0.0], [Vector2(-1.85, -1.75), 0.0], [Vector2(-3.25, 1.98), 0.0], [Vector2(0.98, 0.45), 90.0], [Vector2(-3.15, -1.75), 0.0]]

var things: Array[Dictionary]
var buildings: Array[Dictionary]
var problems := PackedStringArray()
var _used: Dictionary = {}


func _init(all_buildings: Array[Dictionary], all_things: Array[Dictionary]) -> void:
	buildings = all_buildings
	things = all_things


## {act, at, facing} and sometimes seat (height of the floor), ring, from the word of a day.
func find(word: String, person: Dictionary) -> Dictionary:
	var home: Dictionary = building(person.home)
	match word:
		"home":
			return _home(person, home)
		"door":
			var first := Vector2(home.path[-1][0], home.path[-1][1])
			var before := Vector2(home.path[-2][0], home.path[-2][1])
			return {"act": "stand", "at": before.lerp(first, 0.55), "facing": home.facing + 180.0}
		"work":
			return _work(person)
		"well":
			return _by(_thing("trough", ""), WELL[_next("well") % WELL.size()], "wash")
		"bench":
			var tree: Dictionary = _thing("lime_tree", "")
			# Seats lie at every second side of the eight; the first look towards the square.
			var angle: float = float(tree.facing) + [180.0, 270.0, 90.0][_next("bench") % 3]
			var out := Vector2(sin(deg_to_rad(angle)), cos(deg_to_rad(angle)))
			return {"act": "sit", "at": _at(tree) + out * BENCH_FEET, "facing": angle + 180.0}
		"play":
			var ring: Array = []
			var tree: Dictionary = _thing("lime_tree", "")
			# Two children start opposite each other, in the morning and in the afternoon.
			var start: float = PI * _own("play", person.name)
			for i: int in 17:
				ring.append(_at(tree) + Vector2.from_angle(start + TAU * i / 16.0) * PLAY_ROUND)
			return {"act": "play", "at": ring[0], "facing": 0.0, "ring": ring}
		"cart_away", "cart_home":
			var to: Dictionary = building(person.get("cart_to", person.home) if word == "cart_away" else person.home)
			var end := Vector2(to.path[-1][0], to.path[-1][1])
			return {"act": "stand", "at": end, "facing": float(to.facing) + 180.0, "cart": true}
		"inn":
			return _inn()
	problems.append("no place \"%s\" for %s" % [word, person.name])
	return {}


## The last steps home: into a dark hall, or to a place in the room.
func home_end(person: Dictionary) -> Array:
	var home: Dictionary = building(person.home)
	var ahead := Vector2(sin(deg_to_rad(home.facing)), cos(deg_to_rad(home.facing)))
	var door := Vector2(home.door[0], home.door[2])
	if not home.has("room"):
		return [door - ahead * HALL] if home.has("hall") else []
	var inside := Vector2(home.room.inside[0], home.room.inside[2])
	var number: int = _own("home " + String(person.home), person.name)
	var goal: Vector2 = inside - ahead.orthogonal() * 0.9
	if home.room.has("stove"):
		var to: Array = home.room[["stove", "table"][number % 2]]
		goal = inside.lerp(Vector2(to[0], to[2]), [0.60, 0.35][number % 2])
	return [goal, inside]


func _home(person: Dictionary, home: Dictionary) -> Dictionary:
	var end: Array = home_end(person)
	var stop: Dictionary = {"act": "home", "at": end[0] if not end.is_empty() else Vector2(home.door[0], home.door[2]), "facing": home.facing + 180.0, "floor": home.floor}
	if home.has("room"):
		var to: Array = home.room.get(["stove", "table"][_own("home " + String(person.home), person.name) % 2], home.room.inside)
		var look: Vector2 = Vector2(to[0], to[2]) - (stop.at as Vector2)
		stop.facing = rad_to_deg(atan2(-look.x, -look.y))
		stop.floor = home.room.inside[1]
		stop.room = true
	return stop


func building(id: String) -> Dictionary:
	for one: Dictionary in buildings:
		if one.name == id:
			return one
	problems.append("no house " + id)
	return buildings[0]


func _work(person: Dictionary) -> Dictionary:
	var kind: String = person.get("work", person.home)
	if kind == "forge":
		var home: Dictionary = building(person.home)
		if not home.has("forge"):
			problems.append("%s has no open forge" % person.name)
			return {}
		var spots: Dictionary = home.forge
		return {"act": "hammer", "at": Vector2(spots.smith[0], spots.smith[2]), "gate": [Vector2(spots.gate[0], spots.gate[2]), Vector2(spots.inside[0], spots.inside[2])], "facing": float(home.facing) + 180.0, "floor": spots.smith[1]}
	var thing: Dictionary = _thing(kind, person.home)
	if thing.is_empty():
		problems.append("%s has no %s to work at" % [person.name, kind])
		return {}
	if WORK.has(kind):
		return _by(thing, [WORK[kind][0], WORK[kind][1]], WORK[kind][2])
	return _by(thing, [Vector2(0.4, float(thing.size[1]) * 0.5 + GARDEN_EDGE), 0.0], "weed")


func _inn() -> Dictionary:
	for one: Dictionary in buildings:
		if one.kind == "inn" and one.has("room"):
			var seat: Array = INN[_next("inn") % INN.size()]
			var turn: float = deg_to_rad(one.facing)
			var middle := Vector2(one.room.middle[0], one.room.middle[2])
			return {"act": "inn", "at": middle + (seat[0] as Vector2).rotated(-turn), "facing": float(one.facing) + float(seat[1]), "seat": one.room.middle[1]}
	problems.append("no inn to go to")
	return {}


func _by(thing: Dictionary, spot: Array, act: String) -> Dictionary:
	if thing.is_empty():
		problems.append("nothing there to " + act)
		return {}
	return {"act": act, "at": _at(thing) + (spot[0] as Vector2).rotated(-deg_to_rad(thing.facing)), "facing": float(thing.facing) + float(spot[1])}


func _thing(kind: String, home: String) -> Dictionary:
	for one: Dictionary in things:
		if one.kind == kind and (home == "" or one.by == home):
			return one
	return {}


func _at(thing: Dictionary) -> Vector2:
	return Vector2(thing.at[0], thing.at[1])


## The same number for the same person each time.
func _own(what: String, person: String) -> int:
	if not _used.has(what + "/" + person):
		_used[what + "/" + person] = _next(what)
	return _used[what + "/" + person]


func _next(what: String) -> int:
	_used[what] = int(_used.get(what, -1)) + 1
	return _used[what]
