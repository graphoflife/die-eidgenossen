extends Node
## Open tools/way_game_test.tscn and press F6, works headless. The way-finding game: the net is whole and holds every
## pass, a round goes on for ever and has words for each way in both languages; then the game itself: one is set down
## in the sky, right only at the goal, hint, net, end. With a window it takes pictures into .godot/ways_*.png.

@export var goals: int = 4000
@export var start_at := Vector2(664000, 207000)

var _failures: int = 0
var _player: Player
var _game: WayGame


func _ready() -> void:
	Options.for_tools = true
	HowTo.at_boards = false
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	WorldTime.use(2025)
	Season.use(&"summer")
	DayClock.set_hours(10.0)
	DayClock.running = false
	Weather.auto_change = false
	Weather.jump_to(&"clear")
	_net()
	_round()
	TranslationServer.set_locale("de")
	await _fly()
	print("way game test: %d failure(s)" % _failures)
	Journey.farewell.quit(1 if _failures > 0 else 0)


func _net() -> void:
	FlightNet.read()
	var seen: Dictionary[int, bool] = {0: true}
	var open: Array[int] = [0]
	while not open.is_empty():
		var one: int = open.pop_back()
		for way: FlightNet.Way in FlightNet.knots[one].ways:
			if not seen.has(way.other(one)):
				seen[way.other(one)] = true
				open.append(way.other(one))
	_check("net hangs together", seen.size() == FlightNet.knots.size(), "%d of %d knots" % [seen.size(), FlightNet.knots.size()])
	var there: Dictionary[Vector2i, bool] = {}
	for knot: FlightNet.Knot in FlightNet.knots:
		if knot.kind == FlightNet.Kind.PASS:
			there[Vector2i(knot.at)] = true
	var missing: Array[String] = []
	for line: Array in JSON.parse_string(FileAccess.get_file_as_string("res://data/land/names.json")):
		if line[1] == "s" and not there.has(Vector2i(int(line[3]), int(line[4]))):
			missing.append(line[0])
	_check("every pass is in", missing.is_empty() and there.size() > 300, "%d passes, missing %s" % [there.size(), missing.slice(0, 8)])


func _round() -> void:
	for language: String in ["de", "en"]:
		TranslationServer.set_locale(language)
		var run := WayRun.new(language == "de", 7)
		var three: int = 0
		var again: int = 0
		var kinds: Dictionary[FlightNet.Kind, int] = {}
		var passes: Dictionary[int, bool] = {}
		var last: Array[int] = []
		var bad: String = ""
		for i: int in goals:
			var words: String = run.words()
			if words.contains("ways.") or words.contains("%"):
				bad = words
			if i < 9:
				print("   ", words)
			again += int(run.goal in last)
			last.append(run.goal)
			if last.size() > 8:
				last.pop_front()
			var kind: FlightNet.Kind = FlightNet.knots[run.goal].kind
			kinds[kind] = kinds.get(kind, 0) + 1
			if kind == FlightNet.Kind.PASS:
				passes[run.goal] = true
			three += int(run.offers.size() == 3)
			run.choose(i % run.offers.size())
			run.flew(run.goal_at(), run.goal_at())
		_check("%s: words for each way" % language, bad == "", bad)
		_check("%s: %s" % [language, "nearly always three to choose from" if run.is_easy else "one is given"], three > goals * 0.95 if run.is_easy else three == 0, "%d of %d with three" % [three, goals])
		_check("%s: goes on, seldom back" % language, run.found == goals and again < goals * (0.35 if run.is_easy else 0.08), "%d of %d again, kinds %s, %d different passes" % [again, goals, kinds, passes.size()])


func _fly() -> void:
	OpenShape.choose(start_at)
	get_tree().change_scene_to_file(Journey.scene_of(&"open"))
	await _wait(3.0)
	_player = get_tree().get_first_node_in_group(&"player")
	Creative.give(_player, &"way_game")
	await _wait(0.3)
	_game = _find()
	_check("the creative page asks how hard", _game != null and Pause.menu != null and Pause.menu.page() is WayPage, "")
	# A jet that found no runway is in the air already: then it asks first where to begin.
	if _game.craft.flying:
		await _ui(&"ui_down")
		await _ui(&"ui_accept")
	await _picture("level")
	await _ui(&"ui_accept")
	_check("easy is taken", WayGame.was_easy and _game.state != WayGame.State.OFF and not get_tree().paused, "")
	var sheet: WaySheet = _game._sheet
	var told: Array[String] = [""]
	var seconds: float = await _until(func() -> bool:
		var stream: WorldStream = Journey.stream
		var now: String = "   stream %s '%s' settled %s busy %s veil %.1f" % [WorldStream.State.keys()[stream.state], stream.doing, stream.is_settled(), Journey.is_busy(), _game._veil]
		if now != told[0]:
			told[0] = now
			print("%.1f" % (Time.get_ticks_msec() / 1000.0), now, _player.global_position)
		return _game.state == WayGame.State.FLIES, 60.0)
	_check("set down in the sky", _game.state == WayGame.State.FLIES and _game.craft.above() > 200.0, "after %.1f s, %.0f m up, waited %.1f s for the land" % [seconds, _game.craft.above(), _game._waited])
	var run: WayRun = WayRun.now
	await _picture("start")
	await _until(func() -> bool: return Pause.menu != null, 5.0)
	_check("three goals to choose from", run.is_easy and run.offers.size() == 3 and Pause.menu != null and Pause.menu.page() is WayPage, "")
	await _wait(0.4)
	await _picture("choose")
	await _ui(&"ui_down")
	await _ui(&"ui_accept")
	_check("the second one is taken", run.way == run.offers[1], "")
	await _wait(3.0)
	_check("stays in the air, direction stands there", _game.craft.flying and sheet._words.text == run.words(), run.words())
	await _tap(&"remind")
	_check("hint counts and points", sheet.is_hinting() and run.hints == 1, "")
	await _wait(0.4)
	await _picture("hint")
	await _tap(&"equip")
	_check("tapped: the net comes", _game.lines != null, "")
	seconds = await _until(func() -> bool: return _game.lines.is_laid(), 20.0)
	_check("net lies there", _game.lines.is_laid(), "after %.1f s" % seconds)
	await _wait(3.0)
	await _picture("net")
	await _tap(&"names")
	await _wait(1.0)
	var names: PlaceNames = _player.other_way.get_children().filter(func(one: Node) -> bool: return one is PlaceNames)[0]
	_check("names go, the net stays", _game.lines != null and names.written().is_empty(), "%d names" % names.written().size())
	await _tap(&"names")
	await _wait(1.0)
	_check("names come back", not names.written().is_empty(), "%d names" % names.written().size())
	await _hold(&"remind")
	_check("held: the directions go", not sheet._card.visible and run.hints == 1, "")
	await _picture("quiet")
	await _hold(&"remind")
	_check("held again: they are back", sheet._words.text == run.words() and sheet._card.visible, "")
	var goal: int = run.goal
	_leap(run.goal_at() + Vector2(4000, 0))
	await _wait(0.4)
	_check("near is not there", run.goal == goal and run.found == 0, "")
	_leap(run.goal_at())
	await _wait(0.4)
	_check("found: praise and the next one", run.found == 1 and run.here == goal and sheet._praise.visible, sheet._praise.text)
	await _picture("found")
	await _until(func() -> bool: return Pause.menu != null, 15.0)
	# The page must have opened before it takes a press.
	await _wait(0.4)
	await _ui(&"ui_accept")
	await _until(func() -> bool: return Pause.menu == null, 3.0)
	_check("chosen again, one flies on", Pause.menu == null and run.way == run.offers[0], "")
	await _until(func() -> bool: return Pause.can_open(), 3.0)
	await _tap(&"equip")
	_check("tapped again: the net goes", _game.lines == null, "")
	await _hold(&"equip")
	await _wait(0.2)
	_check("held: it ends", WayRun.now == null and _game.state == WayGame.State.OFF and _game._sheet == null and not PlaceNames.is_quiet, "")
	await _hard()
	await _here()


## Nothing but the name of the goal, whatever one presses.
func _hard() -> void:
	WayGame.was_easy = false
	_game.begin()
	await _wait(0.4)
	await _picture("where")
	_check("in the air it asks first where to begin", Pause.menu != null and (Pause.menu.page() as WayPage)._title == "ways.where", "")
	await _ui(&"ui_down")
	await _ui(&"ui_accept")
	await _ui(&"ui_accept")
	await _until(func() -> bool: return _game.state == WayGame.State.FLIES, 40.0)
	var run: WayRun = WayRun.now
	_check("hard: begins", _game.state == WayGame.State.FLIES and not run.is_easy, "")
	await _wait(2.0)
	_check("hard: no choice, only the name", Pause.menu == null and _game._sheet._words.text == "Finde: %s" % FlightNet.title_of(run.goal), _game._sheet._words.text)
	for action: StringName in [&"remind", &"equip", &"names", &"peaks"]:
		await _tap(action)
	await _wait(1.0)
	var names: PlaceNames = _player.other_way.get_children().filter(func(one: Node) -> bool: return one is PlaceNames)[0]
	_check("hard: no hint, no net, no names", not _game._sheet.is_hinting() and run.hints == 0 and _game.lines == null and names.written().is_empty(), "%d names" % names.written().size())
	await _picture("hard")
	var goal: int = run.goal
	_leap(run.goal_at())
	await _wait(0.4)
	_check("hard: found, the next name", run.found == 1 and run.here == goal, _game._sheet._words.text)
	_game.end()


## Begun where one flies: nothing changes under one, the first goals lie around, and it works out of every way to be in the air.
func _here() -> void:
	for easy: bool in [false, true]:
		var what: String = "here, %s: " % ("easy" if easy else "hard")
		await _until(func() -> bool: return Pause.can_open(), 5.0)
		WayGame.was_easy = easy
		WayGame.was_here = true
		var craft: Aircraft = _game.craft
		Creative.give(_player, &"way_game")
		await _wait(0.4)
		_check(what + "the page leaves one in the same aircraft", is_instance_valid(craft) and _find() == _game and _game.craft == craft, "")
		var at: Vector2 = _swiss()
		await _ui(&"ui_accept")
		await _ui(&"ui_accept")
		await _wait(0.3)
		var run: WayRun = WayRun.now
		_check(what + "it begins at once, no cloud", run != null and run.is_easy == easy and _game.state == WayGame.State.FLIES and _game._veil == 0.0 and craft.is_physics_processing(), "")
		if run == null:
			return
		_check(what + "one is still where one was", _swiss().distance_to(at) < 1500.0, "%.0f m on" % _swiss().distance_to(at))
		_check(what + "the goals lie around", run.offers.size() == (3 if easy else 1) and run.offers.all(func(way: FlightNet.Way) -> bool: return way.km > 3.9 and way.km < 60.0), str(run.offers.map(func(way: FlightNet.Way) -> String: return "%s %.0f km" % [FlightNet.title_of(way.lower), way.km])))
		if easy:
			await _until(func() -> bool: return Pause.menu != null, 5.0)
			await _wait(0.4)
			await _picture("here_choose")
			await _ui(&"ui_accept")
			await _wait(0.4)
		_check(what + "the words are right", _game._sheet._words.text == run.words() and not run.words().contains("ways."), run.words())
		await _picture("here_" + ("easy" if easy else "hard"))
		var goal: int = run.goal
		_leap(run.goal_at())
		await _wait(0.4)
		_check(what + "found, and on from there", run.found == 1 and run.here == goal and run.way.other(goal) == run.goal, "")
		_game.end()
	# Out of free fall, with the wings on.
	Creative.give(_player, &"wingsuit")
	await _wait(0.5)
	var high: float = _player.global_position.y
	await _until(func() -> bool: return Pause.can_open(), 5.0)
	Creative.give(_player, &"way_game")
	await _wait(0.5)
	_game = _find()
	_check("falling: the page puts one into a jet up there and asks where", _game != null and _game.craft.flying and Pause.menu != null and (Pause.menu.page() as WayPage)._title == "ways.where", "from %.0f to %.0f m" % [high, _player.global_position.y])


func _swiss() -> Vector2:
	return (TerrainShape.shared() as TrueShape).to_swiss(_game.craft.global_position.x, _game.craft.global_position.z)


func _leap(swiss: Vector2) -> void:
	var shape := TerrainShape.shared() as TrueShape
	var flat: Vector2 = shape.from_swiss(swiss)
	var craft: Aircraft = _game.craft
	craft.global_position = Vector3(flat.x, maxf(craft.global_position.y, shape.land.height_at(swiss.x, swiss.y) + 600.0), flat.y)
	_player.global_position = craft.global_position
	_game._last = Vector2.INF


func _find() -> WayGame:
	for one: Node in _player.other_way.get_children() if _player.other_way != null else []:
		if one is WayGame:
			return one
	return null


func _send(action: StringName, down: bool) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = down
	Input.parse_input_event(event)


func _ui(action: StringName) -> void:
	_send(action, true)
	await get_tree().process_frame
	_send(action, false)
	await get_tree().create_timer(0.4, true).timeout


func _hold(action: StringName) -> void:
	_send(action, true)
	var began: int = Time.get_ticks_msec()
	# TapOrHold counts pictures of the game, and a busy computer makes few of them in a second.
	for i: int in 60:
		await get_tree().process_frame
	while Time.get_ticks_msec() - began < 1200:
		await get_tree().process_frame
	_send(action, false)
	await _wait(0.3)


func _tap(action: StringName) -> void:
	_send(action, true)
	await get_tree().process_frame
	_send(action, false)
	for i: int in 3:
		await get_tree().process_frame
	await _wait(0.1)


func _picture(what: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://.godot/ways_%s.png" % what)


func _until(done: Callable, most: float) -> float:
	var began: int = Time.get_ticks_msec()
	while not done.call() and Time.get_ticks_msec() - began < most * 1000.0:
		await get_tree().process_frame
	return (Time.get_ticks_msec() - began) / 1000.0


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _check(what: String, good: bool, more: String) -> void:
	_failures += 0 if good else 1
	print("%s  %s  %s  (%.0f s)" % ["ok  " if good else "FAIL", what, more, Time.get_ticks_msec() / 1000.0])
