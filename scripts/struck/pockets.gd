class_name Pockets
extends RefCounted
## What the player has picked up, by name and number. Lasts until the game is closed.

const NAMES: Dictionary[StringName, String] = {&"wood": "Wood", &"crystal": "Crystals"}

static var _held: Dictionary[StringName, int] = {}


static func add(id: StringName, count: int = 1) -> void:
	_held[id] = number(id) + count
	Prompt.tell("%s  %d" % [TranslationServer.translate(NAMES.get(id, String(id))), number(id)], 1.8)


static func number(id: StringName) -> int:
	return _held.get(id, 0)


static func forget() -> void:
	_held.clear()
