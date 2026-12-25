class_name HoldOrPress
extends Node
## Lives inside Device. Who does not want to hold a button of the controller
## down presses it once: running goes on until one stands still, aiming until
## the next press. The skills notice nothing, the action simply stays pressed.

## Standing still for so long ends the run, seconds.
@export var still_seconds: float = 0.25

var _on: Dictionary[StringName, bool] = {}
var _still: float = 0.0


func _input(event: InputEvent) -> void:
	if not (event is InputEventJoypadButton or event is InputEventJoypadMotion):
		return
	for action: StringName in [&"run", &"aim"]:
		if not event.is_action(action):
			continue
		if event.is_action_pressed(action) and not _down.get(action, false):
			_down[action] = true
			if _is_wished(action) and not _on.get(action, false):
				_on[action] = true
				Input.action_press(action)
			else:
				_on[action] = false
		elif not event.is_action_pressed(action, true) and _down.get(action, false):
			_down[action] = false
			if _on.get(action, false):
				# Letting go of the button has also ended what was set here.
				Input.action_press(action)
			else:
				Input.action_release(action)


## Physically, by the hand.
var _down: Dictionary[StringName, bool] = {}


func _process(delta: float) -> void:
	_still = _still + delta if Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back").length() < 0.1 else 0.0
	if _on.get(&"run", false) and (_still > still_seconds or not _is_wished(&"run")):
		_let_go(&"run")
	if _on.get(&"aim", false) and not _is_wished(&"aim"):
		_let_go(&"aim")


func _let_go(action: StringName) -> void:
	_on[action] = false
	if not _down.get(action, false):
		Input.action_release(action)


## Aiming only stays where one aims: elsewhere the same button does things once.
func _is_wished(action: StringName) -> bool:
	if get_tree().paused:
		return _on.get(action, false)
	if action == &"run":
		# On a walk of the landscapes the same button does something once.
		return Options.run_press and Landscape.running() == null
	var player := get_tree().get_first_node_in_group(&"player") as Player
	return Options.aim_press and player != null and (player.skill is Archery or player.skill is Hunting)
