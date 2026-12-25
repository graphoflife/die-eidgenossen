class_name Learned
extends Node
## Lives in Prompt. Counts how often somebody has done what a hint says; what
## has been done often enough is not said again, not even after a new start.
## The pause always shows everything.

## So often a hint is followed until it stays away.
const ENOUGH: int = 3
## A hint for something without a button, like looking around, counts as
## followed once it has stood so long, seconds.
const SEEN: float = 3.0

## Tests turn this on; tools want every hint, so there nothing is learned.
var counts_always: bool = false
var _watched: Array = []
var _stood: float = 0.0


## What of this somebody does not know yet.
func filter(pairs: Array) -> Array:
	if not _counts():
		return pairs
	return pairs.filter(func(pair: Array) -> bool: return times(pair) < ENOUGH)


func watch(pairs: Array) -> void:
	if pairs != _watched:
		_watched = pairs
		_stood = 0.0


static func times(pair: Array) -> int:
	return int(Options.known_uses.get(str(pair[1]), 0))


func _counts() -> bool:
	return Options.remembers or counts_always


func _process(delta: float) -> void:
	if not _counts() or _watched.is_empty() or get_tree().paused:
		return
	var before: float = _stood
	_stood += delta
	var uses: Dictionary = {}
	for pair: Array in _watched:
		var actions: Array = pair[0] if pair[0] is Array else [pair[0]]
		var has_button: bool = actions.any(func(id: StringName) -> bool: return InputMap.has_action(id))
		var done: bool = actions.any(func(id: StringName) -> bool: return InputMap.has_action(id) and Input.is_action_just_pressed(id)) if has_button else before < SEEN and _stood >= SEEN
		if done and times(pair) < ENOUGH:
			uses[str(pair[1])] = times(pair) + 1
	if not uses.is_empty():
		var all: Dictionary = Options.known_uses.duplicate()
		all.merge(uses, true)
		Options.keep(&"known_uses", all)
