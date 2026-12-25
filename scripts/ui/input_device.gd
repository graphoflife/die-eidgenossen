extends Node
## Autoload "Device". Knows which device was used last, so that every icon can
## show the button that is under the fingers right now.

signal changed(kind: Kind)
## The controller in use was unplugged or is empty; one came.
signal lost
signal found

enum Kind { KEYS, PAD }
## What stands on the buttons: A B X Y, the four shapes, or only where they are.
enum Face { LETTERS, SHAPES, PLACES }

const LETTERED: Array[String] = ["xbox", "x-box", "xinput", "microsoft", "steam"]
const SHAPED: Array[String] = ["ps3", "ps4", "ps5", "playstation", "sony", "dualsense", "dualshock"]

## A stick that rests badly, or a table that shakes, must not change the icons.
@export var stick_moves_from: float = 0.45
@export var mouse_moves_from: float = 3.0

var kind: Kind = Kind.KEYS
var face: Face = Face.LETTERS
## Which controller, for Input.
var number: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(HoldOrPress.new())
	Input.joy_connection_changed.connect(_on_plugged)
	# Godot itself gives menus no button of the gamepad for yes and back.
	for pair: Array in [[&"ui_accept", JOY_BUTTON_A], [&"ui_cancel", JOY_BUTTON_B]]:
		var button := InputEventJoypadButton.new()
		button.device = -1  # any gamepad
		button.button_index = pair[1]
		InputMap.action_add_event(pair[0], button)


func _input(event: InputEvent) -> void:
	hear(event)


## Also called by whoever takes an event away before it comes here.
func hear(event: InputEvent) -> void:
	if event is InputEventJoypadButton or event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > stick_moves_from:
		_use(Kind.PAD, event.device)
	elif event is InputEventKey or event is InputEventMouseButton \
			or event is InputEventMouseMotion and (event as InputEventMouseMotion).relative.length() > mouse_moves_from:
		_use(Kind.KEYS, 0)


func use(what: Kind) -> void:
	_use(what, 0)


func _use(what: Kind, which: int) -> void:
	var now_face: Face = face_of(Input.get_joy_name(which)) if what == Kind.PAD else face
	if what == Kind.PAD:
		number = which
	if what == kind and now_face == face:
		return
	kind = what
	face = now_face
	changed.emit(kind)


## Nintendo prints A and B the other way round, so there and on unknown ones
## the picture shows the place of the button.
static func face_of(pad_name: String) -> Face:
	var low: String = pad_name.to_lower()
	var says := func(word: String) -> bool: return low.contains(word)
	if low == "" or LETTERED.any(says):
		return Face.LETTERS
	return Face.SHAPES if SHAPED.any(says) else Face.PLACES


func _on_plugged(which: int, there: bool) -> void:
	if there:
		found.emit()
	elif kind == Kind.PAD and which == number:
		_use(Kind.KEYS, 0)
		lost.emit()
