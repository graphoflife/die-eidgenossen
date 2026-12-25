class_name FirstHints
extends Node
## The first steps: each hint waits until it is needed, goes away as soon as it
## has been done, and never comes back, not even after a new start.

## Seconds without doing it until the hint comes.
const WAIT: float = 2.5
## So long it stays if nobody follows it.
const SHOWN: float = 9.0
## In this order: name, what is asked, buttons and words.
const STEPS: Array[Array] = [
	[&"walk", [[[&"move_forward", &"move_left", &"move_back", &"move_right"], "foot.walk"], [&"mouse_move", "foot.look"]]],
	[&"run", [[&"run", "foot.run"], [&"jump", "foot.jump"]]],
	[&"rest", [[&"rest", "foot.rest_anywhere"]]],
]
## Metres one has walked before running is worth a word, and before sitting down is.
const AFTER: Dictionary = {&"walk": 0.0, &"run": 25.0, &"rest": 160.0}
const DONE_BY: Dictionary = {&"walk": [&"move_forward", &"move_left", &"move_back", &"move_right"], &"run": [&"run"], &"rest": [&"rest"]}

var _walked: float = 0.0
var _waited: float = 0.0
var _last := Vector3.INF


func _process(delta: float) -> void:
	var step: Array = _next()
	# Tools and tests that open a place directly want a clean picture.
	if not Options.remembers or step.is_empty() or Journey.is_busy():
		_waited = 0.0
		return
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player == null or not player.can_process() or player.skill != null or player.other_way != null:
		return
	if _last != Vector3.INF:
		_walked += minf(player.global_position.distance_to(_last), 1.0)
	_last = player.global_position
	var id: StringName = step[0]
	if _walked < AFTER[id]:
		return
	if (DONE_BY[id] as Array).any(func(action: StringName) -> bool: return Input.is_action_pressed(action)):
		_learned(id, _waited > WAIT)
		return
	var before: float = _waited
	_waited += delta
	if before <= WAIT and _waited > WAIT:
		Prompt.hints(step[1], SHOWN)
	elif _waited > WAIT + SHOWN:
		_learned(id, false)


func _next() -> Array:
	for step: Array in STEPS:
		if not Options.known_hints.has(step[0]):
			return step
	return []


func _learned(id: StringName, was_shown: bool) -> void:
	_waited = 0.0
	if was_shown:
		Prompt.end_hints()
	var known: PackedStringArray = Options.known_hints.duplicate()
	known.append(id)
	Options.choose(&"known_hints", known)
