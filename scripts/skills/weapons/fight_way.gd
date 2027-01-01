class_name FightWay
extends Resource
## Three ways of fighting that play differently, to compare. Weapons, people
## and all that can be hit stay the same. Kept in Options.fight_way.

@export var id: StringName = &"guard"
@export var title: String = "A: Guard and step"
@export var says: String = "Look at one, guard, step aside at the last moment."
## The right button looks at one and guards; otherwise it is a quick dash out of the way.
@export var guards: bool = true
## Jump with the guard up is a step aside, and at the last moment all becomes slow.
@export var steps: bool = true
@export var slows: bool = true
## How far one goes by oneself towards the one who is meant, metres, and how fast.
@export var leap: float = 1.7
@export var leap_speed: float = 6.0
## Cosine of the angle in which somebody is looked for.
@export var looks_wide: float = 0.45
## Times what WieldWeapon says: length of a blow, bite, how far it throws, how wide it swings.
@export var beat: float = 1.0
@export var bite: float = 1.0
@export var push: float = 1.0
@export var wide: float = 1.0
@export var reach: float = 1.0
@export var stop: float = 1.0
## Number of blows in a row; the last one throws people to the ground.
@export var row: int = 3
@export var last_fells: bool = false
@export var each_fells: bool = false
## Speed of the legs while striking and guarding.
@export var pace_striking: float = 1.3
@export var pace_guarding: float = 2.7

const ALL: Array[StringName] = [&"guard", &"free", &"heavy"]

static var _made: Dictionary[StringName, FightWay] = {}


static func now() -> FightWay:
	return get_way(Options.fight_way)


static func get_way(which: StringName) -> FightWay:
	if not _made.has(which):
		_made[which] = _make(which)
	return _made[which]


static func choose(which: StringName) -> void:
	Options.choose(&"fight_way", which)


static func next() -> FightWay:
	choose(ALL[(ALL.find(Options.fight_way) + 1) % ALL.size()])
	return now()


static func _make(which: StringName) -> FightWay:
	var it := FightWay.new()
	match which:
		&"free":
			it.id = which
			it.title = "B: Fast and free"
			it.says = "Point at the next one and strike: you leap there."
			it.guards = false
			it.steps = false
			# 6.5 m and nearly half a circle turned one to people far away.
			it.leap = 3.0
			it.leap_speed = 14.0
			it.looks_wide = 0.5
			it.beat = 0.85
			it.push = 1.5
			it.wide = 1.5
			it.stop = 0.85
			it.row = 4
			it.last_fells = true
			it.pace_striking = 3.4
		&"heavy":
			it.id = which
			it.title = "C: Heavy"
			it.says = "Few blows, but each one throws down everybody in its way."
			it.wide = 1.65
			it.reach = 1.35
			it.steps = false
			it.slows = false
			it.leap = 2.4
			it.leap_speed = 7.0
			it.beat = 1.7
			it.bite = 2.0
			it.push = 1.9
			it.stop = 1.7
			it.row = 2
			it.each_fells = true
			it.pace_striking = 1.2
			it.pace_guarding = 1.7
	return it
