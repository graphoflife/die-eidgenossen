class_name MapButton
extends Node
## The map button. A tap always opens a map with oneself in the middle, and closes it again: the large one of the
## place, or all of Switzerland for whoever sits in an aircraft or is between two places. During a journey it waits for its end.
## On the controller the same button, held, opens the panel of the maker.

const HOLD_SECONDS: float = 0.55

## A tap that came while nothing could be opened counts so long, seconds.
const WAITS: float = 6.0

var _held: float = -1.0
var _wanted_for: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	if _wanted_for > 0.0:
		_wanted_for -= delta
		if _can_open():
			_open()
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
		if Pause.menu.page() is PlacePage or Pause.menu.page() is MapPage:
			Pause.close()
	elif DebugPanel.is_open:
		# The maker's panel: the same button closes it again.
		if Device.kind == Device.Kind.PAD:
			_send(&"debug_panel")
	elif _can_open():
		_open()
	elif get_tree().get_first_node_in_group(&"player") != null:
		_wanted_for = 0.0 if _wanted_for > 0.0 else WAITS


func _can_open() -> bool:
	return Pause.menu == null and Pause.can_open() and not DebugPanel.is_open and not TerrainShape.is_loading


func _open() -> void:
	_wanted_for = 0.0
	var player := get_tree().get_first_node_in_group(&"player") as Player
	var flies: bool = player.other_way is Piloting or player.other_way is Flying or player.other_way is WingSuit
	var on_the_map: bool = TerrainShape.shared() is TrueShape
	Pause.open("", MapPage.new(MapPage.Kind.WALK) if not PlacePage.can_open(player) or flies and on_the_map else PlacePage.new())


func _send(action: StringName) -> void:
	for down: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = down
		Input.parse_input_event(event)
