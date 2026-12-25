class_name MapButton
extends Node
## The map button. A tap opens the large map of the place, and closes it again.
## On the controller the same button, held, opens the panel of the maker.

const HOLD_SECONDS: float = 0.55

var _held: float = -1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	if _held < 0.0:
		return
	# Letting go counts first, and one slow frame is no holding.
	if not Input.is_action_pressed(&"map"):
		_held = -1.0
		_tap()
		return
	_held += minf(delta / maxf(Engine.time_scale, 0.01), 0.05)
	if _held > HOLD_SECONDS and Device.kind == Device.Kind.PAD and Pause.menu == null:
		_held = -1.0
		_send(&"debug_panel")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"map"):
		get_viewport().set_input_as_handled()
		_held = 0.0


func _tap() -> void:
	if Pause.menu != null:
		if Pause.menu.page() is PlacePage:
			Pause.close()
	elif Pause.can_open() and not DebugPanel.is_open and PlacePage.can_open():
		Pause.open("", PlacePage.new())


func _send(action: StringName) -> void:
	for down: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = down
		Input.parse_input_event(event)
