extends Node
## Lab and valley by the map, with real buttons: controller from the title to the lab, mouse from the lab
## to the valley, keys from the valley back to the lab. Works with --headless.

@export var limit: float = 170.0

var _failures: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	_watch()
	Options.file_path = "user://map_test_lab.cfg"
	Options.for_tools = true
	get_tree().change_scene_to_file(Journey.TITLE_SCENE)
	await _wait(0.5)
	while _menu() == null or _menu().page() == null:
		await get_tree().process_frame
	while _focus() == null:
		await _pad(JOY_BUTTON_DPAD_DOWN)
	await _to("menu.map", _pad.bind(JOY_BUTTON_DPAD_DOWN))
	await _pad(JOY_BUTTON_A)
	await _map_open()
	_check(_line_of("lab.title") != null and _line_of("map.valley") != null and _line_of("map.dev") != null, "lab, valley and practice ground are on the page")
	_check(_page()._list.is_ancestor_of(_focus()), "one begins on a place of Switzerland")
	_check(_is_in_sight("lab.title") and _is_in_sight("map.valley"), "both are in sight without scrolling")
	await _choose("lab.title", _pad.bind(JOY_BUTTON_DPAD_UP), _pad.bind(JOY_BUTTON_A), "controller")
	_check(TerrainShape.place == &"lab" and get_tree().current_scene.scene_file_path == Journey.scene_of(&"lab"), "controller, title: one stands in the lab")
	await _open_in_game(true)
	var line: MenuChoice = _line_of("map.valley")
	await _click(line)
	_check(_page().chosen_place().name == "map.valley", "mouse: the valley is chosen")
	await _click(_page()._go)
	await _arrive()
	_check(TerrainShape.place == &"valley" and get_tree().current_scene.scene_file_path == Journey.scene_of(&"valley"), "mouse, in the game: one stands in the valley")
	await _open_in_game(false)
	await _choose("lab.title", _key.bind(KEY_UP), _key.bind(KEY_ENTER), "keys")
	_check(TerrainShape.place == &"lab", "keys, in the game: one stands in the lab again")
	_end()


func _end() -> void:
	print("map test lab: %d failure(s)" % _failures)
	Journey.farewell.quit(_failures)


func _watch() -> void:
	await get_tree().create_timer(limit, true, false, true).timeout
	_check(false, "in time, now in %s" % TerrainShape.place)
	_end()


func _menu() -> Menu:
	if Pause.menu != null:
		return Pause.menu
	var here: Node = get_tree().current_scene
	return here.get("menu") if here != null else null


func _page() -> MapPage:
	return _menu().page() as MapPage


func _focus() -> Control:
	return get_viewport().gui_get_focus_owner()


## In the game the map of the place comes first; from there one goes on by mouse or by key.
func _open_in_game(by_mouse: bool) -> void:
	await _wait(1.0)
	Pause.open()
	await _wait(0.5)
	await _to("menu.map", _key.bind(KEY_DOWN))
	await _key(KEY_ENTER)
	await _wait(0.6)
	if _menu().page() is PlacePage:
		_look_at_names(_menu().page())
		if by_mouse:
			await _click(_menu().page().column.find_children("*", "MenuChoice", true, false)[0])
		else:
			await _key(KEY_E)
	await _map_open()


## No name on another, and from near by every lane in the picture has its name.
func _look_at_names(page: PlacePage) -> void:
	if TerrainShape.place != &"lab":
		return
	var boxes: Array = page.name_boxes().values()
	var on_others: int = 0
	for i: int in boxes.size():
		for k: int in i:
			on_others += int((boxes[i] as Rect2).intersects(boxes[k]))
	var inside: int = page._names.values().filter(func(at: Vector2) -> bool: return Rect2(Vector2.ZERO, page.size).has_point(page.to_picture(at))).size()
	_check(boxes.size() > 3 and on_others == 0, "map of the lab: no name lies on another (%d names, %d lanes in the picture)" % [boxes.size(), inside])
	_check(boxes.size() == inside, "map of the lab: every lane in the picture has its name")


func _map_open() -> void:
	while _page() == null or _page().map == null:
		await get_tree().process_frame
	await _wait(0.8)


## Presses until this line has the focus.
func _to(text: String, press: Callable) -> void:
	for i: int in 40:
		if _focus() is MenuChoice and (_focus() as MenuChoice).text == text:
			return
		await press.call()
	_check(false, "the line %s can be reached" % text)


func _choose(text: String, press: Callable, accept: Callable, called: String) -> void:
	await _to(text, press)
	await _wait(0.4)
	_check(_page().chosen_place().get("name", "") == text and _page()._panel.modulate.a > 0.5, "%s: %s is chosen, its text shows" % [called, text])
	await accept.call()
	await _wait(0.2)
	_check(_focus() == _page()._go, "%s: then the focus is on Go" % called)
	await accept.call()
	await _arrive()


func _arrive() -> void:
	await _wait(0.3)
	while Journey.is_busy():
		await get_tree().process_frame
	await _wait(0.5)


func _line_of(text: String) -> MenuChoice:
	for line: MenuChoice in _page()._lines:
		if line.text == text:
			return line
	return null


func _is_in_sight(text: String) -> bool:
	return get_viewport().get_visible_rect().encloses(_line_of(text).get_global_rect())


func _pad(button: JoyButton) -> void:
	for down: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = down
		Input.parse_input_event(event)
		await _wait(0.08)


func _key(key: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = down
		Input.parse_input_event(event)
		await _wait(0.08)


func _click(on: Control) -> void:
	var at: Vector2 = on.get_global_transform_with_canvas() * (on.size * 0.5)
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	get_viewport().push_input(motion, true)
	await _wait(0.1)
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = at
		event.global_position = at
		event.pressed = down
		get_viewport().push_input(event, true)
		await _wait(0.1)
	await _wait(0.3)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _check(good: bool, what: String) -> void:
	print(("ok    " if good else "FAIL  ") + what)
	_failures += int(not good)
