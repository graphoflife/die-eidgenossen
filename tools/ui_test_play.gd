extends Node
## Open tools/ui_test_play.tscn and press F6, works headless. Goes off from the map
## as the player does, stops the game with keys and gamepad, changes the
## language in the pause and goes back to the title.

var _failures: int = 0


func _ready() -> void:
	Options.file_path = "user://ui_test_play.cfg"
	get_parent().remove_child.call_deferred(self)
	await get_tree().process_frame
	_run.call_deferred(Engine.get_main_loop() as SceneTree)


func _run(tree: SceneTree) -> void:
	tree.root.add_child(self)
	process_mode = Node.PROCESS_MODE_ALWAYS
	LandLoader.begin(&"ruetli_1291", 1291)
	var menu := Menu.new(Control.new())
	var ground := Node.new()
	tree.root.add_child(ground)
	tree.current_scene = ground
	ground.add_child(menu)
	var page := MapPage.new(MapPage.Kind.WALK)
	menu.open(page)
	while page.map == null or not LandLoader.is_done():
		await tree.process_frame
	for i: int in page.places.size():
		if page.places[i].versions[0].get("region", &"") == &"ruetli_1291":
			page.choose(i)
	page.season = &"autumn"
	page.hour = 16.0
	page.weather = &"rain"
	page.go()
	while Journey.is_busy():
		await tree.process_frame
	_check("the map leads to the place, season, hour and weather", TerrainShape.place == &"ruetli_1291" and Season.current == &"autumn" \
			and absf(DayClock.hours - 16.0) < 0.3 and Weather.weights.get(&"rain", 0.0) > 0.9, "%s %s %.1f %s" % [TerrainShape.place, Season.current, DayClock.hours, {rain = Weather.weights.get(&"rain", 0.0), target = Weather.target_state, way = Journey.last_way}])
	await _pause(_key(KEY_ESCAPE), _key(KEY_ESCAPE), "keys")
	await _pause(_pad(JOY_BUTTON_START), _pad(JOY_BUTTON_B), "gamepad")
	await _writing()
	await _card()
	Prompt.offer("Sit down")
	await _send(_key(KEY_ESCAPE))
	await _wait(0.4)
	await _go_to("menu.map")
	await _send(_key(KEY_ENTER))
	await _wait(0.6)
	_check("the map opens in the pause", Pause.menu.page() is PlacePage and tree.paused, "")
	await _send(_key(KEY_ESCAPE))
	await _wait(0.4)
	await _go_to("menu.howto")
	await _send(_key(KEY_ENTER))
	await _wait(0.4)
	_check("all cards can be read again in the pause", Pause.menu.page() is HowToListPage, "")
	await _send(_key(KEY_ESCAPE))
	await _wait(0.4)
	await _go_to("menu.settings")
	await _send(_key(KEY_ENTER))
	await _wait(0.4)
	_check("settings open in the pause", Pause.menu.page() is SettingsPage, "")
	await _send(_key(KEY_RIGHT))
	_check("the language changes in the pause", Words.is_swiss() and tr("Sit down") == "Hinsetzen", "")
	await _send(_key(KEY_LEFT))
	await _send(_key(KEY_ESCAPE))
	await _wait(0.4)
	_check("back leads to the pause, not into the game", Pause.menu != null and Pause.menu.page() is PausePage and tree.paused, "")
	await _go_to("menu.to_title")
	await _send(_key(KEY_ENTER))
	await _wait(1.0)
	while Journey.is_busy():
		await tree.process_frame
	await _landscape()
	Journey.to_title()
	await _wait(4.0)
	while Journey.is_busy():
		await tree.process_frame
	_check("back to the title, which needs no old Entlebuch", tree.current_scene.scene_file_path == Journey.TITLE_SCENE and not tree.paused and Pause.menu == null, tree.current_scene.scene_file_path)
	print("ui test play: %d failure(s)" % _failures)
	tree.quit(_failures)


## Down to this line of the menu, as a player does.
func _go_to(line: String) -> void:
	for i: int in 12:
		var now := get_viewport().gui_get_focus_owner() as MenuChoice
		if now != null and now.text == line:
			return
		await _send(_key(KEY_DOWN))
	_check("the menu has the line " + line, false, "")


## As a board of the practice world shows it.
func _card() -> void:
	var gone_on: Array[bool] = [false]
	var show_it := func() -> void:
		await HowTo.show(&"walking")
		gone_on[0] = true
	show_it.call()
	await _wait(0.4)
	_check("a card stops the game", Pause.menu != null and Pause.menu.page() is HowToPage and get_tree().paused and not gone_on[0], "")
	await _send(_key(KEY_ENTER))
	await _wait(0.4)
	_check("one button, and it goes on", Pause.menu == null and not get_tree().paused and gone_on[0], "")


## What stands on the picture while walking.
func _writing() -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	var bones: Skeleton3D = player.get_node("Body").get("_bones")
	var head: Vector3 = bones.global_transform * bones.get_bone_global_pose(FigureRig.HEAD).origin
	_check("he stands where he was put, on his feet", absf(head.y - player.global_position.y - 1.55) < 0.35, "head %.2f m above the ground" % (head.y - player.global_position.y))
	Prompt.clear()
	await _wait(0.5)
	_check("without a task nothing is written", _seen() == 0, "%d" % _seen())
	await _send(_key(KEY_TAB))
	await _wait(0.5)
	_check("asked for, it says where and when one is", (Prompt.get("_reminder") as Control).visible and Prompt.get("_where").text == Here.title() and Here.title() != "", Here.title())
	var camera: Camera3D = get_viewport().get_camera_3d()
	for way: float in [-2.0, 2.0]:
		Prompt.clear()
		for i: int in 20:
			Prompt.offer("Sit down", &"interact", camera.global_position + camera.global_basis.z * way)
			await get_tree().process_frame
		_check("a thing %s" % ("in view is offered" if way < 0.0 else "behind one is not"), (Prompt.get("_offer") as Control).visible == (way < 0.0), "")
	Prompt.clear()
	Prompt.learned.counts_always = true
	var jump: Array = [[&"whistle", "test hint"]]
	for i: int in Learned.ENOUGH:
		Prompt.hints(jump, 3.0)
		await get_tree().process_frame
		await _send(_key(KEY_H))
	Prompt.clear()
	Prompt.hints(jump, 3.0)
	await _wait(0.4)
	_check("a hint followed three times stays away", not (Prompt.get("_hint") as Control).visible, str(Options.known_uses))
	Prompt.learned.counts_always = false
	Options.known_uses = {}
	Prompt.clear()


func _seen() -> int:
	return ["_offer", "_spoken", "_hint", "_reminder"].filter(func(part: String) -> bool: return (Prompt.get(part) as Control).visible).size()


## The bench is chosen like a card of the map; its lights stand in the pause.
func _landscape() -> void:
	_check("back to the title from the pause", get_tree().current_scene.scene_file_path == Journey.TITLE_SCENE, "")
	for card: Dictionary in Cards.all(Cards.LANDSCAPES):
		if (card.get("moods", []) as Array).size() > 1:
			Journey.play(card)
			await Journey.started
			while Journey.is_busy():
				await get_tree().process_frame
			await _wait(1.0)
			await _send(_key(KEY_ESCAPE))
			await _wait(0.4)
			for i: int in 12:
				var line := get_viewport().gui_get_focus_owner() as MenuChoice
				if line != null and line.text == "menu.light":
					break
				await _send(_key(KEY_DOWN))
			await _send(_key(KEY_ENTER))
			await _wait(0.4)
			_check("%s: its lights stand in the pause" % card.id, Pause.menu.page() is LightPage, "")
			await _send(_key(KEY_DOWN))
			await _send(_key(KEY_ENTER))
			await _wait(3.0)
			_check("%s: another light is chosen" % card.id, Pause.menu == null and absf(DayClock.hours - float(card.moods[1].hour)) < 0.3, "%.1f" % DayClock.hours)
			return


func _pause(open: InputEvent, close: InputEvent, by: String) -> void:
	await _send(open)
	await _wait(0.4)
	_check("%s: the game stops" % by, Pause.menu != null and get_tree().paused and get_viewport().gui_get_focus_owner() != null, "")
	var hour: float = DayClock.hours
	await _wait(0.5)
	_check("%s: and time with it" % by, DayClock.hours == hour, "")
	await _send(close)
	await _wait(0.4)
	_check("%s: and goes on" % by, Pause.menu == null and not get_tree().paused and Prompt.visible, "")


func _key(code: Key) -> InputEvent:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	return event


func _pad(button: JoyButton) -> InputEvent:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	return event


func _send(event: InputEvent) -> void:
	for down: bool in [true, false]:
		var one: InputEvent = event.duplicate()
		one.set(&"pressed", down)
		Input.parse_input_event(one)
		await get_tree().process_frame
		await get_tree().process_frame


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _check(what: String, good: bool, details: String) -> void:
	print("%s  %s   %s" % ["ok  " if good else "FAIL", what, details])
	if not good:
		_failures += 1
