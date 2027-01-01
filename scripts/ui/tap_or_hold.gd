class_name TapOrHold
extends Node
## One button with two meanings: a tap, or held for a moment. Nothing happens on pressing, only once it is clear which.

signal tapped
signal held

@export var holds: float = 0.6

var _action: StringName
var _for: float = -1.0
## Whoever this returns false for keeps the button for its usual meaning.
var _wants: Callable


func _init(action: StringName, wants: Callable) -> void:
	_action = action
	_wants = wants


func _input(event: InputEvent) -> void:
	if event.is_action_pressed(_action) and Pause.can_open() and _wants.call():
		_for = 0.0
		get_viewport().set_input_as_handled()
	elif event.is_action_released(_action) and _for >= 0.0:
		_for = -1.0
		tapped.emit()


func _process(delta: float) -> void:
	# Let go while a menu was open.
	if not Input.is_action_pressed(_action):
		_for = -1.0
	if _for < 0.0:
		return
	# One long picture is not a long press.
	_for += minf(delta, 0.05)
	if _for >= holds:
		_for = -1.0
		held.emit()
