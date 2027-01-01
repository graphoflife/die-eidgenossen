extends Node
## Open tools/pad_test.tscn and press F6, works headless. The whole way with
## events of a controller and nothing else: title, settings, map, a place,
## walking, sitting, pause and back. Also looks for scripts that read keys or
## the mouse. No real controller takes part: how it feels is for a hand to say.

const OWN_FILE: String = "user://pad_test.cfg"
## Scripts that may read keys or the mouse themselves, and why.
const ALLOWED: Dictionary = {
	"ui/input_device.gd": "finds out which device is used",
	"ui/button_sign.gd": "draws the icons of keys",
	"ui/menu.gd": "keys bring a lost focus back; the controller does it in _process",
	"ui/menu_value.gd": "mouse on a row; stick and cross work through the focus",
	"ui/equip_strap.gd": "mouse and wheel; the stick is read as move_* and look_*",
	"talk/answer_row.gd": "the wheel; the stick is read as move_*",
	"ui/picture_grid.gd": "a click on a picture; the line beside it, a MenuValue, is changed by the controller",
	"ui/place_page.gd": "mouse on the map; the stick is read as move_* and look_*",
	"ui/figure_stage.gd": "the mouse turns the figure; the stick is read as look_*",
	"ui/swiss_map.gd": "mouse on the map; MapPage moves it with the stick",
	"ui/debug_panel.gd": "a tool of the maker for the mouse; the pointer over its map",
	"landscapes/landscape.gd": "keys 1-9 as a short cut; the lights stand in the pause menu",
	"hands/tray.gd": "the mouse leans against the slide; the stick is read as look_*",
	"player/camera_rig.gd": "mouse; the stick is read as look_*",
	"skills/fencing.gd": "mouse chooses the side; the stick is read as look_*",
	"hands/hand_hint.gd": "only finds out which device is used, stands in for ButtonSign",
	"player/moves/piste/alpine_skiing.gd": "only finds out which device is used",
	"music/playing.gd": "keys 1-9 and mouse; stick and trigger play as well",
}
## Actions without a button, and why.
const WITHOUT: Dictionary = {&"debug_panel": "the button of the map, held, see MapButton"}

var _failures: int = 0


func _ready() -> void:
	_buttons()
	_raw_keys()
	_faces()
	get_parent().remove_child.call_deferred(self)
	await get_tree().process_frame
	_run.call_deferred(Engine.get_main_loop() as SceneTree)


# --- On paper -----------------------------------------------------------------------

func _buttons() -> void:
	var without: Array[String] = []
	for action: StringName in InputMap.get_actions():
		if String(action).begins_with("ui_") and action not in [&"ui_accept", &"ui_cancel", &"ui_left", &"ui_right", &"ui_up", &"ui_down"] or WITHOUT.has(action):
			continue
		if not InputMap.action_get_events(action).any(func(event: InputEvent) -> bool: return event is InputEventJoypadButton or event is InputEventJoypadMotion):
			without.append(String(action))
	_check("every action has a button of the controller", without.is_empty(), str(without))


func _raw_keys() -> void:
	var raw := RegEx.create_from_string("is InputEvent(Key|Mouse)|as InputEvent(Key|Mouse)|is_key_pressed|is_physical_key_pressed|is_mouse_button_pressed|get_last_mouse|get_mouse_position|: InputEvent(Key|Mouse)")
	var found: Array[String] = []
	for path: String in _scripts("res://scripts"):
		var short: String = path.trim_prefix("res://scripts/")
		if not ALLOWED.has(short) and raw.search(FileAccess.get_file_as_string(path)) != null:
			found.append(short)
	_check("nothing else reads keys or the mouse", found.is_empty(), str(found))


func _faces() -> void:
	var wrong: Array[String] = []
	for pair: Array in [["Xbox Series Controller", Device.Face.LETTERS], ["PS5 Controller", Device.Face.SHAPES], ["DualSense Wireless Controller", Device.Face.SHAPES],
			["Nintendo Switch Pro Controller", Device.Face.PLACES], ["Generic USB Gamepad", Device.Face.PLACES]]:
		if Device.face_of(pair[0]) != pair[1]:
			wrong.append(pair[0])
	_check("each controller gets its own icons", wrong.is_empty(), str(wrong))


func _scripts(folder: String) -> Array[String]:
	var found: Array[String] = []
	for file: String in ResourceLoader.list_directory(folder):
		if file.ends_with("/"):
			found.append_array(_scripts(folder + "/" + file.trim_suffix("/")))
		elif file.ends_with(".gd"):
			found.append(folder + "/" + file)
	return found


# --- By hand ------------------------------------------------------------------------

func _run(tree: SceneTree) -> void:
	tree.root.add_child(self)
	process_mode = Node.PROCESS_MODE_ALWAYS
	Options.file_path = OWN_FILE
	Options.for_tools = true
	tree.change_scene_to_file(Journey.TITLE_SCENE)
	await _wait(0.5)
	await _tap(JOY_BUTTON_DPAD_DOWN)
	_check("the title answers to the controller", Device.kind == Device.Kind.PAD and _focus() != null, "")
	await _settings()
	while not LandLoader.is_done():
		await tree.process_frame
	await _map()
	await _walk()
	await _pause()
	await _lab()
	await _unplug()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(OWN_FILE))
	print("pad test: %d failure(s)" % _failures)
	tree.quit(_failures)


func _title() -> Menu:
	return get_tree().current_scene.get("menu")


## From the title to a value and back, with a held stick and a jittery one.
func _settings() -> void:
	await _down_to("menu.settings")
	await _tap(JOY_BUTTON_A)
	await _wait(0.3)
	_check("A opens the settings", _title().page() is SettingsPage, "")
	await _stick(JOY_AXIS_LEFT_Y, 1.0, 1.0)
	var rows: Array[Node] = _title().page().column.find_children("*", "MenuValue", true, false)
	var row: int = rows.find(_focus())
	_check("a held stick goes on through the lines", row >= 4 and row <= 10, "line %d after a second" % row)
	while (_focus() as MenuValue) == null or (_focus() as MenuValue).title != "set.look_speed":
		await _tap(JOY_BUTTON_DPAD_DOWN)
	var before: float = Options.look_speed
	for much: float in [0.7, 0.75, 0.8, 0.85, 0.9]:
		_axis(JOY_AXIS_LEFT_X, much)
		await get_tree().process_frame
	_axis(JOY_AXIS_LEFT_X, 0.0)
	await _wait(0.1)
	_check("one push of the stick is one step", is_equal_approx(Options.look_speed, before + 0.1), "%.1f to %.1f" % [before, Options.look_speed])
	await _down_to("set.controller")
	await _tap(JOY_BUTTON_A)
	await _wait(0.3)
	_check("the page of the controller opens", _title().page() is ControllerPage and _focus() != null, "")
	while (_focus() as MenuChoice) == null:
		await _tap(JOY_BUTTON_DPAD_DOWN)
	await _tap(JOY_BUTTON_A)
	await _wait(0.3)
	_check("all buttons on one page", _title().page() is ButtonsPage and _focus() != null, "")
	Options.choose(&"swap_sticks", true)
	var sign_of: Dictionary = ButtonSign.of(&"move_left", Device.Kind.PAD)[0]
	Options.choose(&"swap_sticks", false)
	_check("sticks can be swapped, icons too, and back", sign_of.text == "R" and ButtonSign.of(&"move_left", Device.Kind.PAD)[0].text == "L", "")
	for i: int in 3:
		await _tap(JOY_BUTTON_B)
		await _wait(0.3)
	_check("B leads back to the title", _title().page() is MainPage and _focus() != null, "")


func _map() -> void:
	await _tap(JOY_BUTTON_DPAD_UP)
	while (_focus() as MenuChoice).text != "menu.walk":
		await _tap(JOY_BUTTON_DPAD_UP)
	await _tap(JOY_BUTTON_A)
	await _wait(0.4)
	var page := _title().page() as MapPage
	while page.map == null:
		await get_tree().process_frame
	await _wait(1.5)
	var wide: float = page.map.get("_wide")
	await _hold(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _wait(0.8)
	_check("the trigger brings the land closer", page.map.get("_wide") < wide * 0.6, "%d to %d km" % [wide / 1000.0, page.map.get("_wide") / 1000.0])
	await _hold(JOY_AXIS_TRIGGER_LEFT, 0.4)
	var goal: int = -1
	for i: int in page.map.pins.size():
		if page.map.pins[i].versions[0].region == "ruetli_1291":
			goal = i
	var there: bool = await _steer(page.map, page.map.pins[goal].middle)
	await _wait(1.0)
	_check("the stick finds a place and stops there", there and page.map.pin_below() == goal and page.map.land_below().distance_to(page.map.pins[goal].middle) < 500.0, "")
	_check("and its name has the focus", (_focus() as MenuChoice).text == page.map.pins[goal].name, "")
	await _steer(page.map, Vector2(700000, 215000))
	await _tap(JOY_BUTTON_A)
	await _wait(0.3)
	_check("A chooses open land", page.chosen_place().name == "map.open_land" and (_focus() as MenuChoice).text == "menu.go", "")
	await _tap(JOY_BUTTON_B)
	await _wait(0.3)
	await _steer(page.map, page.map.pins[goal].middle)
	await _wait(0.8)
	await _tap(JOY_BUTTON_A)
	await _wait(0.3)
	_check("A chooses the place", page.chosen_place().get("name") == page.map.pins[goal].name and (_focus() as MenuChoice).text == "menu.go", "")
	await _tap(JOY_BUTTON_A)
	while Journey.is_busy():
		await get_tree().process_frame
	await _wait(0.5)
	_check("and leads there", TerrainShape.place == &"ruetli_1291", "")


## Pushes the stick towards a point until it lies in the ring.
func _steer(map: SwissMap, goal: Vector2) -> bool:
	for i: int in 900:
		var off: Vector2 = goal - map.land_below()
		if off.length() < map.get("_wide") * 0.008:
			break
		var way: Vector2 = Vector2(off.x, -off.y).normalized() * clampf(off.length() / (map.get("_wide") * 0.10), 0.35, 1.0)
		_axis(JOY_AXIS_LEFT_X, way.x)
		_axis(JOY_AXIS_LEFT_Y, way.y)
		await get_tree().process_frame
	_axis(JOY_AXIS_LEFT_X, 0.0)
	_axis(JOY_AXIS_LEFT_Y, 0.0)
	return goal.distance_to(map.land_below()) < map.get("_wide") * 0.02


func _walk() -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	var rig: Node3D = player.get_node("CameraRig")
	_to_level_ground(player)
	await _wait(1.0)
	var from: Vector3 = player.global_position
	_axis(JOY_AXIS_LEFT_Y, -1.0)
	await _wait(1.2)
	var walked: float = player.velocity.length()
	await _tap(JOY_BUTTON_LEFT_STICK)
	var fastest: float = 0.0
	for i: int in 90:
		await get_tree().physics_frame
		fastest = maxf(fastest, player.velocity.length())
	_check("the stick walks, one press of it runs", from.distance_to(player.global_position) > 1.0 and Input.is_action_pressed(&"run") and fastest > walked + 0.5, "%.1f, then %.1f m/s, run pressed: %s" % [walked, fastest, Input.is_action_pressed(&"run")])
	_axis(JOY_AXIS_LEFT_Y, 0.0)
	await _wait(0.6)
	_check("standing still ends the run", not Input.is_action_pressed(&"run"), "")
	var yaw: float = rig.get("yaw")
	await _stick(JOY_AXIS_RIGHT_X, 1.0, 0.4)
	_check("the other stick turns the view", absf(angle_difference(yaw, rig.get("yaw"))) > 0.2, "")
	await _tap(JOY_BUTTON_DPAD_DOWN)
	await _wait(1.5)
	_check("the cross sits him down", player.skill != null or player.other_way != null, str(Prompt.get("_words").text))
	await _tap(JOY_BUTTON_DPAD_DOWN)
	await _wait(3.0)
	await _tap(JOY_BUTTON_DPAD_RIGHT)
	await _hold(JOY_BUTTON_A, 0.0, 1.0)
	_check("the cross lets the maker fly", player.other_way is Flying, "")
	await _tap(JOY_BUTTON_DPAD_RIGHT)
	while not player.is_on_floor():
		await get_tree().process_frame


## The slope and the wood of the arrival are no place to compare speeds.
func _to_level_ground(player: Player) -> void:
	var shape: TerrainShape = TerrainShape.shared()
	for ring: int in range(1, 40):
		for step: int in ring * 6:
			var spot: Vector2 = Vector2.from_angle(step * TAU / (ring * 6.0)) * ring * 6.0
			var level: bool = true
			for ahead: int in range(-1, 6):
				var p: Vector2 = spot + Vector2(sin(player.rotation.y), cos(player.rotation.y)) * -ahead * 3.0
				level = level and shape.normal_at(p.x, p.y).y > 0.965 and not shape.is_wet(p.x, p.y, 0.5) and shape.building_distance(p.x, p.y) > 4.0
			if level:
				player.global_position = shape.on_ground(spot, 0.1)
				(player.get_node("CameraRig") as Node3D).set("yaw", player.rotation.y)
				(player.get_node("CameraRig")).call("snap")
				return


func _pause() -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	await _tap(JOY_BUTTON_START)
	await _wait(0.3)
	_check("Start stops the game", Pause.menu != null and get_tree().paused and _focus() != null, "")
	await _tap(JOY_BUTTON_A)
	var highest: float = 0.0
	for i: int in 20:
		await get_tree().physics_frame
		highest = maxf(highest, player.velocity.y)
	_check("A goes on and does not jump", not get_tree().paused and highest < 1.0, "%.1f m/s up" % highest)
	await _tap(JOY_BUTTON_START)
	await _wait(0.3)
	await _tap(JOY_BUTTON_B)
	await _wait(0.2)
	_check("B goes on and does not roll", not get_tree().paused and not player.moves.busy(), "")


func _lab() -> void:
	get_tree().change_scene_to_file(Journey.SCENES[&"lab"])
	while get_tree().get_first_node_in_group(&"lab") == null:
		await get_tree().process_frame
	await _wait(1.0)
	var light := get_tree().get_first_node_in_group(LabLight.GROUP) as LabLight
	for event: InputEvent in InputMap.action_get_events(&"lab_list"):
		if event is InputEventJoypadButton:
			await _tap((event as InputEventJoypadButton).button_index)
	await _wait(0.4)
	_check("lab: the list opens", Pause.menu != null and Pause.menu.page() is LabPage and _focus() != null, "")
	if Pause.menu == null:
		return
	await _down_to("menu.light")
	await _tap(JOY_BUTTON_A)
	await _wait(0.4)
	_check("lab: light and weather opens", Pause.menu.page() is LabSkyPage and (_focus() as MenuValue) != null and (_focus() as MenuValue).title == "map.weather", "")
	for i: int in LabSkyPage.WEATHERS.find(&"rain"):
		await _tap(JOY_BUTTON_DPAD_RIGHT)
	await _tap(JOY_BUTTON_DPAD_DOWN)
	for i: int in 2:
		await _tap(JOY_BUTTON_DPAD_RIGHT)
	await _tap(JOY_BUTTON_DPAD_DOWN)
	await _tap(JOY_BUTTON_DPAD_RIGHT)
	# Built on another core: that takes real time, however quickly frames go by.
	var since: int = Time.get_ticks_msec()
	while not light.is_open and Time.get_ticks_msec() - since < 30000:
		await get_tree().process_frame
	_check("lab: the cross chooses weather, hour and season", light.is_open and Weather.target_state == &"rain" and absf(DayClock.hours - LabSkyPage.hour_of(&"dusk")) < 1.0 and Season.current == &"autumn",
			"%s, %.1f h, %s, sky open: %s" % [Weather.target_state, DayClock.hours, Season.current, light.is_open])
	await _down_to("lab.light_back")
	await _tap(JOY_BUTTON_A)
	await _wait(0.3)
	_check("lab: and A brings the lab light back", not light.is_open and Weather.target_state == &"clear" and Season.current == &"summer", "")
	for i: int in 2:
		await _tap(JOY_BUTTON_B)
		await _wait(0.4)
	_check("lab: B leads back into the hall", Pause.menu == null and not get_tree().paused, "")


func _unplug() -> void:
	Input.joy_connection_changed.emit(0, false)
	await _wait(0.3)
	_check("without its controller the game stops and says so", get_tree().paused and Pause.menu != null and Device.kind == Device.Kind.KEYS, "")
	await _tap(JOY_BUTTON_DPAD_UP)
	await _down_to("menu.to_title")
	await _tap(JOY_BUTTON_A)
	await _wait(3.0)
	while Journey.is_busy():
		await get_tree().process_frame
	_check("and the controller leads back to the title", get_tree().current_scene.scene_file_path == Journey.TITLE_SCENE and not get_tree().paused, "")


# --- Fingers ------------------------------------------------------------------------

## By name, not by number: menus get new lines.
func _down_to(line: String) -> void:
	for i: int in 30:
		var now := _focus() as MenuChoice
		if now != null and now.text == line:
			return
		await _tap(JOY_BUTTON_DPAD_DOWN)
	_check("the menu has the line " + line, false, "")


func _focus() -> Control:
	return get_viewport().gui_get_focus_owner()


func _tap(button: JoyButton) -> void:
	await _hold(button, 0.0, 0.0)


## A trigger for so many seconds, or a button.
func _hold(what: int, seconds: float, button_seconds: float = -1.0) -> void:
	if button_seconds < 0.0:
		_axis(what as JoyAxis, 1.0)
		await _wait(seconds)
		_axis(what as JoyAxis, 0.0)
		return
	for down: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = what as JoyButton
		event.pressed = down
		event.pressure = 1.0 if down else 0.0
		Input.parse_input_event(event)
		if down and button_seconds > 0.0:
			await _wait(button_seconds)
		for i: int in 2:
			await get_tree().physics_frame
			await get_tree().process_frame


func _stick(axis: JoyAxis, much: float, seconds: float) -> void:
	_axis(axis, much)
	await _wait(seconds)
	_axis(axis, 0.0)
	await get_tree().process_frame


func _axis(axis: JoyAxis, much: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = much
	Input.parse_input_event(event)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _check(what: String, good: bool, details: String) -> void:
	print("%s  %s   %s" % ["ok  " if good else "FAIL", what, details])
	if not good:
		_failures += 1
