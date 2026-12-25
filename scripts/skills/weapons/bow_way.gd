class_name BowWay
extends Resource
## Three ways of shooting that play differently, to compare. Kept in Options.bow_way.

@export var id: StringName = &"steady"
@export var title: String = "A: Steady aim"
@export var says: String = "The view comes closer; the arrow goes where the dot is."
## The view comes closer over the shoulder.
@export var zooms: bool = true
## The nearest one in view is meant; one only holds and lets go, also while running.
@export var chooses: bool = false
## A line of dots shows how the arrow will fall, instead of a help.
@export var shows_arc: bool = false
@export var draw: float = 1.0
@export var speed: float = 1.0
@export var strength: float = 1.0
## Throws people to the ground.
@export var fells: bool = false

const ALL: Array[StringName] = [&"steady", &"quick", &"strong"]

static var _made: Dictionary[StringName, BowWay] = {}


static func now() -> BowWay:
	return get_way(Options.bow_way)


static func get_way(which: StringName) -> BowWay:
	if not _made.has(which):
		_made[which] = _make(which)
	return _made[which]


static func choose(which: StringName) -> void:
	Options.choose(&"bow_way", which)


static func next() -> BowWay:
	choose(ALL[(ALL.find(Options.bow_way) + 1) % ALL.size()])
	return now()


static func _make(which: StringName) -> BowWay:
	var it := BowWay.new()
	match which:
		&"quick":
			it.id = which
			it.title = "B: Quick, from the hip"
			it.says = "Hold and let go, even running. The nearest one in view is meant."
			it.zooms = false
			it.chooses = true
			it.draw = 0.6
			it.strength = 0.8
		&"strong":
			it.id = which
			it.title = "C: Strong and slow"
			it.says = "Draw for long. The dots show how the arrow falls."
			it.shows_arc = true
			it.draw = 3.2
			it.speed = 0.62
			it.strength = 2.4
			it.fells = true
	return it
