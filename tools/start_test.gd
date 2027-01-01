extends Node
## One run of the start test: presses a button of the title so many seconds after the title has come,
## arrives, and leaves the place at the first moment the game allows it, back to the title for the
## next one. A thread of its own watches whether the game stands still.
## start_test.py starts it with few and with many cores; alone (F6) it runs `cases`.

## "button seconds": lab, first_lab (one says who one is before), valley, lucerne, entlebuch, map (opened, closed
## and opened again, then the lab), keys (the lab, and all keys are pressed on the way), quit (leaves
## the game after so many seconds), quit_way (the same, counted from the button of the lab), quit_there
## (so many seconds after arriving in the lab).
@export var cases: PackedStringArray = ["lab 1", "valley 5"]
## The game counts as hanging after so long without a picture.
@export var frozen_after: float = 30.0
## A journey counts as stuck after so long.
@export var stuck_after: float = 60.0

const KEYS: Array[StringName] = [&"fly", &"debug_panel", &"pause", &"map", &"debug_panel", &"interact", &"pause"]

var _beat: int = 0
var _longest: int = 0
var _set_off: int = 0
var _doing: String = "start"
var _watcher := Thread.new()
var _leaves: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Options.for_tools = true
	if OS.has_environment("START_TEST"):
		cases = OS.get_environment("START_TEST").split(",")
	_beat = Time.get_ticks_msec()
	_watcher.start(_watch)
	# Many programs at once make everything slower: stuck is something else than slow.
	var load_now: FileAccess = FileAccess.open("/proc/loadavg", FileAccess.READ)
	if load_now != null and float(load_now.get_line().get_slice(" ", 0)) > 12.0:
		stuck_after *= 2.5
	print("A journey may take %d s" % stuck_after)
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	get_tree().change_scene_to_file(Journey.TITLE_SCENE)
	for one: String in cases:
		await _title_is_there()
		await _run(one.get_slice(" ", 0), float(one.get_slice(" ", 1)))
		print("CASE ok    %s, longest standstill %d ms" % [one, _longest])
	_end()


func _title_is_there() -> void:
	while Journey.is_busy() or _menu() == null or not _menu().page() is MainPage:
		await get_tree().process_frame


func _run(button: String, seconds: float) -> void:
	_doing = "%s %s" % [button, seconds]
	print("CASE begin %s" % _doing)
	_longest = 0
	await _wait(seconds)
	_set_off = Time.get_ticks_msec()
	match button:
		"quit":
			get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
			await _wait(1000.0)
		"quit_way":
			_press("menu.practice")
			await _wait(seconds)
			get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
			await _wait(1000.0)
		"quit_there":
			_press("menu.practice")
			await _arrive(false)
			await _wait(seconds)
			get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
			await _wait(1000.0)
		"first_lab":
			var main := _menu().page() as MainPage
			_menu().open(PersonPage.new(main._practise))
			await _wait(1.0)
			_press("person.done")
		"valley":
			await _by_map("menu.missions", func(place: Dictionary) -> int:
				return 0 if place.has("card") and "closed_road" in str(place.card.id) else -1)
		"entlebuch":
			await _by_map("menu.map", func(place: Dictionary) -> int:
				return (place.versions as Array).find_custom(func(one: Dictionary) -> bool: return str(one.get("region", "")) == "entlebuch_1478"))
		"lucerne":
			await _by_map("menu.map", func(place: Dictionary) -> int:
				return (place.versions as Array).find_custom(func(one: Dictionary) -> bool: return str(one.get("region", "")) == "lucerne_1478"))
		"map":
			_press("menu.map")
			await _wait(0.4)
			_menu().back()
			_press("menu.map")
			await _map_is_open()
			await _wait(1.0)
			_menu().back()
			_press("menu.practice")
		_:
			_press("menu.practice")
	await _arrive(button == "keys")
	if button == "keys":
		# Whatever the keys have opened is closed again.
		if DebugPanel.is_open:
			await _key(&"debug_panel")
		await Pause.close()
	print("     arrived in %s by %s after %d s, longest standstill %d ms" % [TerrainShape.place, Journey.last_way, (Time.get_ticks_msec() - _set_off) / 1000, _longest])
	Journey.to_title()


func _by_map(line: String, version_of: Callable) -> void:
	_press(line)
	var page: MapPage = await _map_is_open()
	for i: int in page.places.size():
		var version: int = version_of.call(page.places[i])
		if version >= 0:
			page.choose(i)
			page.version = version
			page.go()
			return
	_fail("the place is not on the map")


func _map_is_open() -> MapPage:
	while (_menu().page() as MapPage).map == null:
		await get_tree().process_frame
	return _menu().page()


func _arrive(presses_keys: bool) -> void:
	var began: int = Time.get_ticks_msec()
	var next: int = 0
	# The button for the lab waits for the land first.
	while Journey.is_busy() or _menu() != null:
		await get_tree().process_frame
		var seconds: float = (Time.get_ticks_msec() - began) / 1000.0
		if seconds > stuck_after:
			_fail("did not arrive within %d s" % stuck_after)
		if presses_keys and seconds > next * 0.7:
			await _key(KEYS[next % KEYS.size()])
			next += 1


func _key(action: StringName) -> void:
	for down: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = down
		Input.parse_input_event(event)
		await get_tree().process_frame


func _menu() -> Menu:
	var scene: Node = get_tree().current_scene
	return scene.get(&"menu") as Menu if scene != null and scene.scene_file_path == Journey.TITLE_SCENE else null


## As if one clicked on this line of the page.
func _press(line: String) -> void:
	for choice: Node in _menu().page().find_children("*", "Button", true, false):
		if (choice as Button).text == line:
			(choice as Button).pressed.emit()
			return
	_fail("no line %s" % line)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout


## Whether the rest of the game ends in time, start_test.py sees.
func _exit_tree() -> void:
	_leaves = true
	_watcher.wait_to_finish()


func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_msec()
	_longest = maxi(_longest, now - _beat)
	_beat = now


func _fail(why: String) -> void:
	print("CASE FAIL  %s: %s" % [_doing, why])
	_end()


## At once, whatever still runs.
func _end() -> void:
	OS.kill(OS.get_process_id())


func _watch() -> void:
	while not _leaves:
		OS.delay_msec(100)
		if Time.get_ticks_msec() - _beat > frozen_after * 1000.0:
			_fail("no picture for %d s" % frozen_after)
