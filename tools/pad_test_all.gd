extends "res://tools/pad_test.gd"
## Open tools/pad_test_things.tscn, _pages, _ways, _start or _talk and press F6, works
## headless. With events of a controller alone: everything of the creative page is taken, driven or
## used and left again; every line of every page is reached with the cross, in the game and from the
## title; the way-finding flight; a talk with an answer.

@export_enum("things", "pages", "ways", "start", "talk") var part: String = "things"
@export_file("*.tscn") var place: String = "res://scenes/valley.tscn"
@export var spot := Vector2(-60, 6)
## Where boats find water.
@export var shore := Vector2.INF
## Only these, empty = all.
@export var only: Array[StringName] = []
@export var start_at := Vector2(664000, 207000)

var _player: Player


func _run(tree: SceneTree) -> void:
	tree.root.add_child(self)
	process_mode = Node.PROCESS_MODE_ALWAYS
	Options.file_path = OWN_FILE
	Options.for_tools = true
	HowTo.at_boards = false
	if part == "ways":
		WorldTime.use(2025)
		OpenShape.choose(start_at)
		place = Journey.scene_of(&"open")
	if part == "start":
		place = Journey.TITLE_SCENE
	tree.change_scene_to_file(place)
	await _wait(3.0)
	_player = tree.get_first_node_in_group(&"player")
	await _tap(JOY_BUTTON_LEFT_STICK)
	_check("the controller is used", Device.kind == Device.Kind.PAD, "")
	await call("_" + part)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(OWN_FILE))
	print("pad test, %s: %d failure(s)" % [part, _failures])
	tree.quit(_failures)


# --- Everything of the creative page --------------------------------------------------

func _things() -> void:
	for id: StringName in Creative.VEHICLES + Creative.WORN + Creative.WEAPONS + Creative.TOOLS:
		if not only.is_empty() and id not in only:
			continue
		var boat: bool = id in [&"motor_boat", &"rowing_boat"]
		if boat and shore == Vector2.INF:
			continue
		var at: Vector2 = shore if boat else spot
		_player.put_at(Vector3(at.x, _land(at) + 0.1, at.y), 0.6)
		await _wait(0.5)
		if not await _take(id):
			continue
		await _use(id)
		await _leave_it(id)


## RB, the cross to the line, A.
func _take(id: StringName) -> bool:
	await _tap(JOY_BUTTON_RIGHT_SHOULDER)
	await _wait(0.4)
	if Pause.menu == null or not Pause.menu.page() is CreativePage:
		_check("%s: RB opens the page" % id, false, "")
		return false
	var there: bool = await _cross_to(func(one: Control) -> bool: return one is MenuChoice and (one as MenuChoice).text == Creative.title(id))
	if not there:
		_check("%s: the cross finds it" % id, false, "")
		await _tap(JOY_BUTTON_B)
		await _wait(0.4)
		return false
	await _tap(JOY_BUTTON_A)
	await _wait(0.9)
	_check("%s: taken with A" % id, _has(id) and not get_tree().paused, "%s %s" % [_player.other_way, _player.skill])
	return _has(id)


func _use(id: StringName) -> void:
	var from: Vector3 = _player.global_position
	var yaw: float = _player.get_node(^"CameraRig").get("yaw")
	if id in [&"car", &"murmeli", &"motor_boat"]:
		_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
		await _wait(1.5)
		_axis(JOY_AXIS_LEFT_X, 0.6)
		await _wait(0.8)
		_axis(JOY_AXIS_LEFT_X, 0.0)
		_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
		_check("%s: the trigger drives, the stick steers" % id, _player.global_position.distance_to(from) > 4.0, "%.0f m, turned %.2f" % [_player.global_position.distance_to(from), angle_difference(yaw, _player.get_node(^"CameraRig").get("yaw"))])
		_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
		await _wait(0.8)
		_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	elif id in [&"helicopter", &"jet", &"aeroplane"]:
		await _aloft(id)
	elif id in Creative.WORN or id in [&"horse", &"rowing_boat"]:
		_axis(JOY_AXIS_LEFT_Y, -1.0)
		await _wait(2.0)
		_axis(JOY_AXIS_LEFT_Y, 0.0)
		_check("%s: the stick moves it" % id, _player.global_position.distance_to(from) > 1.0, "%.1f m" % _player.global_position.distance_to(from))
	elif id in Creative.WEAPONS or id in [&"axe", &"pickaxe", &"hook", &"hoist"]:
		var before: Skill = _player.skill
		_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
		await _wait(0.5)
		_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
		await _wait(0.8)
		_check("%s: the trigger uses it, it stays in hand" % id, _player.skill != null and before != null, "%s" % _player.skill)


func _aloft(id: StringName) -> void:
	var craft: Aircraft = (_player.other_way as Piloting).craft
	_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _wait(5.0 if id != &"helicopter" else 2.5)
	if not craft.flying or craft.above() < 20.0:
		_axis(JOY_AXIS_LEFT_Y, 1.0)
		await _wait(3.0)
	_axis(JOY_AXIS_LEFT_Y, 0.0)
	_check("%s: into the air" % id, craft.flying and craft.above() > 5.0, "%.0f m up" % craft.above())
	var heading: float = craft.heading()
	await _stick(JOY_AXIS_LEFT_X, 1.0, 1.5)
	_check("%s: the stick turns it" % id, absf(angle_difference(heading, craft.heading())) > 0.1, "%.2f" % angle_difference(heading, craft.heading()))
	await _tap(JOY_BUTTON_Y)
	var free: bool = (_player.other_way as Piloting).looks_freely
	await _tap(JOY_BUTTON_Y)
	_check("%s: Y looks around freely and back" % id, free and not (_player.other_way as Piloting).looks_freely, "")
	var names: bool = _names_on()
	await _tap(JOY_BUTTON_DPAD_DOWN)
	_check("%s: cross down turns the names" % id, _names_on() != names, "")
	await _tap(JOY_BUTTON_DPAD_DOWN)
	await _tap(JOY_BUTTON_DPAD_UP)
	await _tap(JOY_BUTTON_DPAD_RIGHT)
	_check("%s: the cross throws nobody out" % id, _player.other_way is Piloting, str(_player.other_way))
	await _tap(JOY_BUTTON_B)
	await _wait(1.0)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)


func _names_on() -> bool:
	return Options.place_names


func _leave_it(id: StringName) -> void:
	if id in Creative.VEHICLES:
		if _player.other_way is Piloting:
			(_player.other_way as Piloting).craft.speed = minf((_player.other_way as Piloting).craft.speed, 60.0)
		await _tap(JOY_BUTTON_X)
		await _wait(1.5)
	if _player.other_way is WingSuit:
		await _tap(JOY_BUTTON_A)
		await _wait(0.5)
		_axis(JOY_AXIS_LEFT_Y, -1.0)
		for i: int in 60 * 90:
			if not _player.other_way is WingSuit:
				break
			await get_tree().physics_frame
		_axis(JOY_AXIS_LEFT_Y, 0.0)
		await _wait(0.5)
	elif not id in Creative.VEHICLES:
		# Skis and sledge only come off when they stand nearly still: the stick back brakes.
		for i: int in 12 if id in Creative.WORN else 1:
			if id in Creative.WORN:
				await _stick(JOY_AXIS_LEFT_Y, 1.0, 0.8)
			await _tap(JOY_BUTTON_Y)
			await _wait(0.3 if id in Creative.WORN else 1.6)
			if _player.other_way == null and _player.skill == null:
				break
		if id in [&"lantern", &"plank"] and _player.hands.free_hands() < 2:
			await _tap(JOY_BUTTON_X)
			await _wait(1.0)
	var put_away: bool = _player.other_way == null and _player.skill == null and _player.hands.free_hands() == 2 and _player.get("_boat") == null
	# From the boat into the water.
	if id == &"motor_boat":
		put_away = not _player.other_way is Driving
	elif id == &"rowing_boat" and _player.get("_boat") != null:
		# Out in the lake there is no shore to step onto: one is told so and rows closer.
		put_away = (Prompt.get("_spoken") as Control).visible
		_player.put_at(_player.global_position)
	_check("%s: left again" % id, put_away, "%s %s, %d hands" % [_player.other_way, _player.skill, _player.hands.free_hands()])
	if not put_away:
		_player.put_away()
		_player.on_foot()


func _has(id: StringName) -> bool:
	var way: OtherWay = _player.other_way
	match id:
		&"horse": return way is Riding
		&"skis": return way is AlpineSkiing
		&"old_skis": return way is Skiing
		&"sledge": return way is Sledging
		&"wingsuit", &"parachute": return way is WingSuit
		&"rod": return _player.skill is QuickFishing or _player.skill is Fishing
		&"lantern", &"plank": return _player.hands.free_hands() < 2
		&"rowing_boat": return _player.get("_boat") != null
	if id in Creative.VEHICLES:
		return way is Driving and (way as Driving).what.driver == _player
	if id in Creative.INSTRUMENTS:
		return _player.skill is Playing
	return _player.gear.chosen == id and _player.gear.drawn


# --- Every page ------------------------------------------------------------------------

func _pages() -> void:
	_player.put_at(Vector3(spot.x, _land(spot) + 0.1, spot.y), 0.6)
	await _wait(0.5)
	await _tap(JOY_BUTTON_START)
	await _wait(0.4)
	await _page_and_below("pause", 0)
	await _tap(JOY_BUTTON_B)
	await _wait(0.5)
	_check("B closes the pause", Pause.menu == null and not get_tree().paused, "")
	await _tap(JOY_BUTTON_BACK)
	await _wait(0.6)
	_check("Back opens the map of the place", Pause.menu != null and Pause.menu.page() is PlacePage, "")
	await _tap(JOY_BUTTON_X)
	await _wait(0.6)
	_check("X leads on to the map of the country", Pause.menu != null and Pause.menu.page() is MapPage, "")
	await _tap(JOY_BUTTON_BACK)
	await _wait(0.5)
	_check("Back closes it", Pause.menu == null and not get_tree().paused, "")
	await _strap()
	await _maker()


## Is every line reached with the cross, and does A with B after it lead into each page and back?
func _page_and_below(title: String, deep: int) -> void:
	var page: MenuPage = _open_menu().page()
	if page is MapPage or page is PlacePage:
		return
	var wanted: Array[Node] = page.find_children("*", "Control", true, false).filter(func(one: Control) -> bool: return one.is_visible_in_tree() and one.get_focus_mode_with_override() == Control.FOCUS_ALL and not one is ScrollContainer and not (one is BaseButton and (one as BaseButton).disabled))
	var seen: Dictionary[Control, bool] = {}
	var open: Array[Control] = []
	if _focus() != null:
		open.append(_focus())
	while not open.is_empty():
		var one: Control = open.pop_back()
		if seen.has(one):
			continue
		seen[one] = true
		for side: Side in [SIDE_TOP, SIDE_BOTTOM, SIDE_LEFT, SIDE_RIGHT]:
			if one is MenuValue and side in [SIDE_LEFT, SIDE_RIGHT]:
				continue
			var next: Control = one.find_valid_focus_neighbor(side)
			if next != null and page.is_ancestor_of(next):
				open.append(next)
	var missed: Array = wanted.filter(func(one: Control) -> bool: return not seen.has(one)).map(func(one: Control) -> String: return str(one.get("text")) + str(one.get("title")))
	_check("%s: the cross reaches all %d lines" % [title, wanted.size()], not seen.is_empty() and missed.is_empty(), str(missed))
	if deep >= 2:
		return
	var tried: Array[String] = ["menu.go_on", "menu.to_title", "menu.back", "person.by_chance", "person.done", "clothes.done", "menu.quit", "menu.practice"]
	for line: Node in wanted.filter(func(one: Control) -> bool: return one is MenuChoice):
		if not is_instance_valid(line) or page is CreativePage or page is GearPage:
			continue
		var text: String = (line as MenuChoice).text
		if text in tried:
			continue
		tried.append(text)
		(line as MenuChoice).grab_focus()
		await _tap(JOY_BUTTON_A)
		await _wait(0.5)
		if _open_menu() == null:
			_check("%s > %s stays in the menu" % [title, text], false, "")
			return
		if _open_menu().page() == page:
			continue
		_check("%s > %s: something has the focus" % [title, text], _focus() != null or _open_menu().page().uses_stick(), "")
		await _page_and_below("%s > %s" % [title, text], deep + 1)
		if _open_menu().page() != page:
			await _tap(JOY_BUTTON_B)
			await _wait(0.5)
		if _open_menu() == null or _open_menu().page() != page:
			_check("%s > %s: B leads back" % [title, text], false, "")
			return


func _open_menu() -> Menu:
	return _title() if part == "start" else Pause.menu


func _start() -> void:
	while not LandLoader.is_done():
		await get_tree().process_frame
	await _page_and_below("title", 0)


## Up to somebody, X; X leads on; at a question the stick goes to the second answer, X gives it.
func _talk() -> void:
	var talking: Talking = _player.get_node(^"Talking")
	var heard: Array[int] = [0, 0, -1, 0]
	talking.began.connect(func(_who: Talker) -> void: heard[0] += 1)
	talking.said.connect(func(_line: Dictionary, _who: Talker) -> void: heard[1] += 1)
	talking.answered.connect(func(sign_of: StringName, line: Dictionary, _who: Talker) -> void:
		heard[2] = line.answers.find_custom(func(answer: Dictionary) -> bool: return StringName(answer.sign) == sign_of))
	talking.ended.connect(func(_who: Talker) -> void: heard[3] += 1)
	for one: Talker in get_tree().get_nodes_in_group(Talker.GROUP):
		if heard[2] >= 0:
			break
		if not is_instance_valid(one) or not one.can_talk():
			continue
		var ahead: Vector3 = one.figure.global_basis.z
		var to: Vector3 = one.figure.global_position + Vector3(ahead.x, 0, ahead.z).normalized() * 1.5
		var yaw: float = atan2(ahead.x, ahead.z)
		_player.put_at(to + Vector3.UP * 0.1, yaw)
		(_player.get_node(^"CameraRig") as Node3D).set(&"yaw", yaw)
		await _wait(0.6)
		if talking.nearest() == null:
			continue
		await _tap(JOY_BUTTON_X)
		for i: int in 40:
			if talking.who == null:
				break
			await _wait(0.5)
			if talking.get("_answers") != null:
				await _stick(JOY_AXIS_LEFT_Y, 1.0, 0.1)
				await _wait(0.5)
			await _tap(JOY_BUTTON_X)
	_check("talk: X begins it", heard[0] > 0, "%d talks" % heard[0])
	_check("talk: X leads on to the end", heard[1] > heard[0] and heard[3] == heard[0], "%d lines, %d ends" % [heard[1], heard[3]])
	_check("talk: the stick chooses the second answer, X gives it", heard[2] == 1, str(heard[2]))


func _strap() -> void:
	var before: StringName = _player.gear.chosen
	_button(JOY_BUTTON_LEFT_SHOULDER, true)
	await _wait(0.5)
	await _stick(JOY_AXIS_RIGHT_X, 1.0, 0.1)
	await _wait(0.2)
	_button(JOY_BUTTON_LEFT_SHOULDER, false)
	await _wait(0.6)
	_check("LB held and the stick: another thing in hand", _player.gear.chosen != before, "%s, then %s" % [before, _player.gear.chosen])
	await _tap(JOY_BUTTON_Y)
	await _wait(0.8)


## Back held: the panel of the maker, hour and weather with the cross.
func _maker() -> void:
	var panel: DebugPanel = get_tree().current_scene.get_node(^"DebugPanel")
	_button(JOY_BUTTON_BACK, true)
	await _wait(0.9)
	_button(JOY_BUTTON_BACK, false)
	await _wait(0.4)
	_check("Back held opens the panel of the maker", DebugPanel.is_open, "")
	_check("maker: something has the focus", _focus() != null and panel.is_ancestor_of(_focus()), "")
	if _focus() == null:
		return
	var at: Vector3 = _player.global_position
	await _cross_to(func(one: Control) -> bool: return one is HSlider)
	var hour: float = DayClock.hours
	for i: int in 6:
		await _tap(JOY_BUTTON_DPAD_RIGHT)
	_check("maker: the cross moves the hour", absf(DayClock.hours - hour) > 0.5, "%.1f to %.1f" % [hour, DayClock.hours])
	var rain: bool = await _cross_to(func(one: Control) -> bool: return one is Button and (one as Button).text == "Rain")
	_check("maker: the cross finds the rain", rain, "")
	await _tap(JOY_BUTTON_A)
	await _wait(0.3)
	_check("maker: A chooses the weather, the body stays", Weather.target_state == &"rain" and _player.global_position.distance_to(at) < 0.5, "%s, %.1f m" % [Weather.target_state, _player.global_position.distance_to(at)])
	await _tap(JOY_BUTTON_B)
	await _wait(0.4)
	_check("maker: B closes it", not DebugPanel.is_open and _focus() == null, "")
	at = _player.global_position
	await _stick(JOY_AXIS_LEFT_Y, -1.0, 1.0)
	_check("and one walks on", _player.global_position.distance_to(at) > 0.5, "")


# --- The way-finding flight -------------------------------------------------------------

func _ways() -> void:
	if not await _take_game():
		return
	var game: WayGame = _game()
	# A jet that found no runway is in the air already: then it asks first where to begin.
	if game.craft.flying:
		await _tap(JOY_BUTTON_DPAD_DOWN)
		await _tap(JOY_BUTTON_A)
		await _wait(0.4)
	await _tap(JOY_BUTTON_A)
	_check("easy is taken with A", WayGame.was_easy and game.state != WayGame.State.OFF and not get_tree().paused, "")
	await _until(func() -> bool: return game.state == WayGame.State.FLIES, 60.0)
	_check("set down in the sky", game.state == WayGame.State.FLIES, "")
	await _until(func() -> bool: return Pause.menu != null, 6.0)
	await _wait(0.4)
	_check("three goals", Pause.menu != null and Pause.menu.page() is WayPage, "")
	await _tap(JOY_BUTTON_DPAD_DOWN)
	await _tap(JOY_BUTTON_A)
	await _wait(0.5)
	var run: WayRun = WayRun.now
	_check("the cross and A choose the second", run.way == run.offers[1] and Pause.menu == null, "")
	await _until(func() -> bool: return Pause.can_open(), 3.0)
	await _tap(JOY_BUTTON_DPAD_LEFT)
	_check("cross left tapped: the hint", game._sheet.is_hinting() and run.hints == 1, "")
	await _long(JOY_BUTTON_DPAD_LEFT)
	_check("cross left held: the directions go", WayGame.hides_words and run.hints == 1, "")
	await _long(JOY_BUTTON_DPAD_LEFT)
	_check("held again: they are back", not WayGame.hides_words, "")
	await _tap(JOY_BUTTON_LEFT_SHOULDER)
	_check("LB tapped: the net", game.lines != null, "")
	_check("the strap with the things stays away", _player.other_way is Piloting and not _player.gear.drawn, "")
	await _tap(JOY_BUTTON_LEFT_SHOULDER)
	_check("LB again: no net", game.lines == null, "")
	var heading: float = game.craft.heading()
	await _stick(JOY_AXIS_LEFT_X, 1.0, 1.0)
	_check("one steers meanwhile", absf(angle_difference(heading, game.craft.heading())) > 0.05, "")
	await _tap(JOY_BUTTON_DPAD_RIGHT)
	await _wait(0.3)
	_check("cross right beside it throws nobody out", _player.other_way is Piloting and WayRun.now != null, str(_player.other_way))
	if not _player.other_way is Piloting:
		return
	await _tap(JOY_BUTTON_BACK)
	await _wait(1.0)
	_check("Back: the map over the flight", Pause.menu != null and Pause.menu.page() is MapPage, "")
	await _tap(JOY_BUTTON_BACK)
	await _wait(0.8)
	await _long(JOY_BUTTON_LEFT_SHOULDER)
	_check("LB held: it ends", WayRun.now == null and game.state == WayGame.State.OFF, "")
	await _long(JOY_BUTTON_LEFT_SHOULDER)
	await _wait(0.4)
	_check("LB held again: it asks where", Pause.menu != null and Pause.menu.page() is WayPage, "")
	await _tap(JOY_BUTTON_B)
	await _wait(0.5)
	_check("B: no game, one flies on", Pause.menu == null and game.state == WayGame.State.OFF and not get_tree().paused, "")
	await _long(JOY_BUTTON_LEFT_SHOULDER)
	await _wait(0.4)
	await _tap(JOY_BUTTON_A)
	await _wait(0.4)
	_check("A: here, where one flies; then how hard", WayGame.was_here and Pause.menu != null and Pause.menu.page() is WayPage, "")
	await _tap(JOY_BUTTON_DPAD_DOWN)
	await _tap(JOY_BUTTON_A)
	await _until(func() -> bool: return game.state == WayGame.State.FLIES, 5.0)
	_check("the hard one is chosen too", WayRun.now != null and not WayRun.now.is_easy, "")
	await _tap(JOY_BUTTON_LEFT_SHOULDER)
	await _tap(JOY_BUTTON_DPAD_LEFT)
	_check("hard: neither net nor hint", game.lines == null and WayRun.now.hints == 0, "")


func _take_game() -> bool:
	await _tap(JOY_BUTTON_RIGHT_SHOULDER)
	await _wait(0.5)
	if Pause.menu == null:
		_check("RB opens the creative page", false, "")
		return false
	var found: bool = await _cross_to(func(one: Control) -> bool: return one is MenuChoice and (one as MenuChoice).text == "creative.way_game")
	await _tap(JOY_BUTTON_A)
	await _wait(0.8)
	_check("the page gives the game and asks how hard", found and _game() != null and Pause.menu != null and Pause.menu.page() is WayPage, "")
	return _game() != null


func _game() -> WayGame:
	for one: Node in _player.other_way.get_children() if _player.other_way != null else []:
		if one is WayGame:
			return one
	return null


# --- Fingers ------------------------------------------------------------------------------

## Only the cross: down the column, then over to the next one.
## Finds the shortest way over the neighbours of the lines and goes it with real presses.
func _cross_to(is_it: Callable) -> bool:
	var sides: Dictionary[int, JoyButton] = {SIDE_TOP: JOY_BUTTON_DPAD_UP, SIDE_BOTTOM: JOY_BUTTON_DPAD_DOWN, SIDE_LEFT: JOY_BUTTON_DPAD_LEFT, SIDE_RIGHT: JOY_BUTTON_DPAD_RIGHT}
	var ways: Dictionary[Control, Array] = {_focus(): []}
	var open: Array[Control] = [_focus()]
	while not open.is_empty() and open[0] != null:
		var one: Control = open.pop_front()
		if is_it.call(one):
			for button: JoyButton in ways[one]:
				await _tap(button)
			return _focus() == one
		for side: int in sides:
			if (one is MenuValue or one is HSlider) and side in [SIDE_LEFT, SIDE_RIGHT]:
				continue
			var next: Control = one.find_valid_focus_neighbor(side as Side)
			if next != null and not ways.has(next):
				ways[next] = ways[one] + [sides[side]]
				open.append(next)
	return false


func _button(button: JoyButton, down: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = down
	event.pressure = 1.0 if down else 0.0
	Input.parse_input_event(event)


func _long(button: JoyButton) -> void:
	_button(button, true)
	await _wait(1.1)
	_button(button, false)
	await _wait(0.3)


func _until(done: Callable, most: float) -> void:
	var began: int = Time.get_ticks_msec()
	while not done.call() and Time.get_ticks_msec() - began < most * 1000.0:
		await get_tree().process_frame


func _land(at: Vector2) -> float:
	return TerrainShape.shared().height_at(at.x, at.y)
