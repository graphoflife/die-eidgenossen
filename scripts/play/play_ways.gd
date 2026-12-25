class_name PlayWays
extends RefCounted
## Versions of one mechanic that play differently, to compare: one word for each
## mechanic, kept in Options.play_ways. How easy it is, is another matter: Levels.
##
##     if PlayWays.of(&"running", &"quick") == &"acrobat":


static func of(mechanic: StringName, usual: StringName) -> StringName:
	return StringName(Options.play_ways.get(String(mechanic), usual))


static func choose(mechanic: StringName, way: StringName) -> void:
	var now: Dictionary = Options.play_ways.duplicate()
	now[String(mechanic)] = String(way)
	Options.choose(&"play_ways", now)
