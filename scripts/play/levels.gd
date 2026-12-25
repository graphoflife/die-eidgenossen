class_name Levels
extends RefCounted
## How easy a mechanic is: playful (usual), middle or real. One choice for all,
## and one for each mechanic if somebody wants that; both are kept in Options.
##
##     var blows: int = Levels.pick(&"felling", 3, 6, 14)

enum Kind {PLAYFUL, MIDDLE, REAL}


static func of(mechanic: StringName) -> Kind:
	return int(Options.play_levels.get(String(mechanic), Options.play_level)) as Kind


static func pick(mechanic: StringName, playful: Variant, middle: Variant, real: Variant) -> Variant:
	return [playful, middle, real][of(mechanic)]


static func choose(mechanic: StringName, kind: Kind) -> void:
	var now: Dictionary = Options.play_levels.duplicate()
	now[String(mechanic)] = int(kind)
	Options.choose(&"play_levels", now)


## This mechanic follows the choice for all again.
static func choose_as_all(mechanic: StringName) -> void:
	var now: Dictionary = Options.play_levels.duplicate()
	now.erase(String(mechanic))
	Options.choose(&"play_levels", now)


static func choose_all(kind: Kind) -> void:
	Options.choose(&"play_level", int(kind))
