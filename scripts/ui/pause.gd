extends Node
## Autoload "Pause": Esc or Start stops the game and opens a small menu.

## The game goes on.
signal closed

var menu: Menu
var _mouse_before: Input.MouseMode


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Device.lost.connect(func() -> void:
		if can_open():
			open("pad.lost"))
	Device.found.connect(func() -> void: Prompt.tell("pad.found"))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"creative"):
		_creative(event)
		return
	if not event.is_action_pressed(&"pause"):
		return
	if menu != null:
		get_viewport().set_input_as_handled()
		close()
	elif can_open():
		get_viewport().set_input_as_handled()
		open()


## The same button opens and closes it. In the lab RB belongs to the list of lanes.
func _creative(event: InputEvent) -> void:
	if event is InputEventJoypadButton and LabLine.hall_of(get_tree()) != null or DebugPanel.is_open:
		return
	if menu != null:
		if menu.page() is CreativePage:
			get_viewport().set_input_as_handled()
			close()
	elif can_open() and CreativePage.can_open(get_tree()):
		get_viewport().set_input_as_handled()
		open("", CreativePage.new())


## Only where somebody walks about; the title has its own menu.
func can_open() -> bool:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	return player != null and player.can_process() and not Journey.is_busy() and not get_tree().paused


## first: this page instead of the usual one, see HowTo.
func open(why: String = "", first: MenuPage = null) -> void:
	Rumble.stop()
	_mouse_before = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
	Prompt.visible = false
	var ground := Control.new()
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var veil := ColorRect.new()
	veil.color = Color(Ink.DARK, 0.24)
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	ground.add_child(veil)
	ground.add_child(Ink.dusk_from_left(0.46, 0.72))
	menu = Menu.new(ground)
	menu.left.connect(close)
	add_child(menu)
	menu.open(first if first != null else PausePage.new(why))


func close() -> void:
	if menu == null:
		return
	menu.queue_free()
	menu = null
	# The button that closes the menu must not make him jump or roll as well.
	for i: int in 2:
		await get_tree().physics_frame
	await get_tree().process_frame
	get_tree().paused = false
	Prompt.visible = true
	Input.mouse_mode = _mouse_before
	closed.emit()
