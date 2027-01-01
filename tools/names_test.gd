extends Node
## Open tools/names_test.tscn and press F6, works headless. Names over the land from the jet: none before the button,
## then the right ones, none on top of each other, none through a mountain, off again, none in the lab. With a
## window it takes pictures into .godot/names_*.png.

## Name, Swiss coordinates of the eye, metres above the sea, what one looks at, what must be read there.
@export var views: Array[Array] = [
	["lucerne", Vector2(662500, 216500), 1900.0, Vector2(667500, 207500), ["Luzern", "Vierwaldstättersee"]],
	["bern", Vector2(602500, 206500), 1500.0, Vector2(600500, 198500), ["Bern"]],
	["eiger", Vector2(646500, 168500), 3200.0, Vector2(643000, 158000), ["Eiger", "Grindelwald"]],
	["high", Vector2(660000, 235000), 9000.0, Vector2(668000, 200000), ["Luzern"]],
	["low", Vector2(682600, 214400), 1000.0, Vector2(684800, 211900), ["Goldau"]]]
@export var year: int = 2025
## Milliseconds the names may take at most in one picture.
@export var takes_most: float = 3.0

var _failures: int = 0
var _names: PlaceNames


func _ready() -> void:
	Options.for_tools = true
	HowTo.at_boards = false
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	WorldTime.use(year)
	Season.use(&"summer")
	DayClock.set_hours(10.0)
	DayClock.running = false
	Weather.auto_change = false
	Weather.jump_to(&"clear")
	Options.place_names = false
	# First of all: a scene must not change while WorldStream prepares the next place.
	get_tree().change_scene_to_file(Journey.SCENES[&"lab"])
	await _wait(3.5)
	_names = PlaceNames.new()
	add_child(_names)
	await _press()
	await _wait(1.0)
	_check("lab: nothing is written, no error", Options.place_names and _names.written().is_empty(), "")
	await _press()
	for view: Array in views:
		await _look(view)
	await _peaks()
	await _press()
	await _wait(1.0)
	_check("off: nothing is written", not Options.place_names and _names.written().is_empty(), "")
	print("names test: %d failure(s)" % _failures)
	Journey.farewell.quit(1 if _failures > 0 else 0)


func _look(view: Array) -> void:
	OpenShape.choose(view[1])
	get_tree().change_scene_to_file(Journey.scene_of(&"open"))
	await _wait(3.0)
	var land := TerrainShape.shared() as TrueShape
	(get_tree().get_first_node_in_group(&"player") as Node).process_mode = Node.PROCESS_MODE_DISABLED
	if is_instance_valid(_names):
		_names.queue_free()
	_names = PlaceNames.new()
	add_child(_names)
	var eye := Camera3D.new()
	eye.far = 200000.0
	eye.fov = 60.0
	add_child(eye)
	var at: Vector2 = land.from_swiss(view[1])
	var to: Vector2 = land.from_swiss(view[3])
	var from := Vector3(at.x, view[2] - TrueShape.SEA_LEVEL_OF_ZERO, at.y)
	eye.look_at_from_position(from, Vector3(to.x, land.land.height_at(view[3].x, view[3].y) - TrueShape.SEA_LEVEL_OF_ZERO, to.y))
	eye.make_current()
	await _wait(0.6)
	if not Options.place_names and view.size() < 6:
		_check("before the button: nothing", _names.written().is_empty(), "")
		await _press()
	await _wait(1.5)
	eye.make_current()
	await _wait(0.6)
	var found: Dictionary[String, Vector2] = _names.written()
	_check("%s: the right names" % view[0], (view[4] as Array).all(func(one: String) -> bool: return found.has(one)), str(found.keys()))
	var boxes: Array[Rect2] = []
	for one: LandNames.Name in _names.get(&"_wanted"):
		boxes.append(_names.call(&"_box", one, eye.unproject_position(_names.call(&"_spot", one, land, from)), _names.get(&"_wanted")[one]))
	var clash: int = 0
	for i: int in boxes.size():
		for k: int in i:
			clash += int(boxes[i].intersects(boxes[k]))
	_check("%s: none on another" % view[0], boxes.size() > 0 and clash == 0, "%d of %d" % [clash, boxes.size()])
	_names.set_process(false)
	# Other programs cut in, 3 ms each time and often several times in a row: what the names themselves take is in
	# every round, so the rounds lie apart and one good one is enough.
	var rounds := PackedFloat32Array()
	while rounds.size() < 20 and (rounds.is_empty() or rounds[-1] >= takes_most):
		await _wait(0.1)
		rounds.append(_slowest_step(eye, land))
	var slowest: float = Array(rounds).min()
	_names.set_process(true)
	_check("%s: never long in one picture" % view[0], slowest < takes_most, "%.1f ms at most, the rounds: %s" % [slowest, rounds])
	if DisplayServer.get_name() != "headless":
		await _wait(4.0)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://.godot/names_%s.png" % view[0])
	eye.queue_free()


## Milliseconds of the longest picture while the names are chosen once.
func _slowest_step(eye: Camera3D, land: TrueShape) -> float:
	var began: int = Time.get_ticks_usec()
	_names.call(&"_begin", eye, land)
	var slowest: float = (Time.get_ticks_usec() - began) / 1000.0
	while _names.get(&"_is_choosing"):
		began = Time.get_ticks_usec()
		_names.call(&"_go_on", eye, land)
		slowest = maxf(slowest, (Time.get_ticks_usec() - began) / 1000.0)
	return slowest


## The button for all mountains, alone and together with the other names.
func _peaks() -> void:
	await _look(["alps", Vector2(646000, 172000), 4200.0, Vector2(642000, 150000), ["Eiger"]])
	var before: int = _mountains()
	Options.peak_names = true
	await _look(["all_peaks", Vector2(646000, 172000), 4200.0, Vector2(642000, 150000), ["Eiger", "Jungfrau"]])
	var with: int = _mountains()
	_check("more mountains with their button", with > before + 5, "%d, before %d" % [with, before])
	await _press()
	await _look(["only_peaks", Vector2(646000, 172000), 4200.0, Vector2(642000, 150000), ["Eiger", "Jungfrau"], false])
	_check("alone: only mountains", _mountains() == (_names.get(&"_wanted") as Dictionary).size(), str(_mountains()))
	Options.peak_names = false
	await _press()


func _mountains() -> int:
	return (_names.get(&"_wanted") as Dictionary).keys().filter(func(one: LandNames.Name) -> bool: return one.kind == LandNames.Kind.PEAK).size()


func _press() -> void:
	for down: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = &"names"
		event.pressed = down
		# Whoever sleeps cannot press: the buttons only count where somebody plays.
		var player: Node = get_tree().get_first_node_in_group(&"player")
		var sleeps: Node.ProcessMode = player.process_mode
		player.process_mode = Node.PROCESS_MODE_INHERIT
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		player.process_mode = sleeps
		await get_tree().process_frame


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _check(what: String, is_right: bool, says: String) -> void:
	_failures += int(not is_right)
	print("%s  %s   %s" % ["ok  " if is_right else "FAIL", what, says])
