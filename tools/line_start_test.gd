extends Node
## Open tools/line_start_test.tscn and press F6. On a journey the line moves as soon as Switzerland is to be seen
## from above, and nobody waits on the ground for the way to be found. Works with --headless.
## `_build` needs a window: headless a place is built within one picture. Times are those of the clock, for that is what the player waits.

## LEAVING: over the border of the square while the old place still stands; AWAY: between places;
## BUILD: while the next place is being built below.
enum From {GROUND, LEAVING, AWAY, BUILD}

@export var from: StringName = &"entlebuch_1478"
@export var begins: From = From.GROUND
@export var to: StringName = &"stellisee_2025"
## Also waits for the arrival; else it ends when the line moves.
@export var whole: bool = false
## False: one sets off before the big map has been read.
@export var reads_big_map: bool = true
@export var year: int = 1478
## From the moment the clouds have opened to the line moving, seconds.
@export var most_wait: float = 0.3
## From the button to leaving the ground and to the moving line, seconds of the clock.
@export var most_on_ground: float = 1.5
@export var most_to_line: float = 5.0

var _failures: int = 0
var _errors := ErrorCount.new()
var _was_building: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	WorldTime.use(year)
	DayClock.set_hours(9.0)
	get_tree().change_scene_to_file(Journey.scene_of(from))
	# As after every arrival, see PlaceLoader; and whoever travels has opened the map.
	if reads_big_map:
		SwissLand.warm_up()
		while SwissLand.big_now() == null:
			await get_tree().process_frame
	await get_tree().create_timer(1.5).timeout
	Weather.auto_change = false
	OS.add_logger(_errors)
	if begins != From.GROUND:
		await _fly_out()
	await _go()
	var found: Array[String] = _errors.take()
	# The invisible screen of the tests has no mouse to catch.
	found = found.filter(func(what: String) -> bool: return not what.contains("NO GRAB"))
	_check(found.is_empty(), "no errors %s" % ("" if found.is_empty() else "%d, first %s" % [found.size(), found[0]]))
	print("line start test: %d failure(s)" % _failures)
	# The next place may still be in work on other cores.
	Journey.farewell.quit(_failures)


func _fly_out() -> void:
	var stream: WorldStream = Journey.stream
	Flying.toggle(_player())
	Input.action_press(&"jump")
	await get_tree().create_timer(2.5).timeout
	Input.action_release(&"jump")
	_player().get_node(^"CameraRig").set("yaw", PI * 0.5)
	_player().get_node(^"CameraRig").set("pitch", 0.0)
	Input.action_press(&"run")
	Input.action_press(&"move_forward")
	await _until(func() -> bool: return stream.state == (WorldStream.State.LEAVING if begins == From.LEAVING else WorldStream.State.AWAY) and (begins == From.LEAVING or stream.doing == ""))
	Input.action_release(&"run")
	Input.action_release(&"move_forward")
	Input.action_press(&"jump")
	await _until(func() -> bool: return _over() > 200.0)
	Input.action_release(&"jump")
	if begins == From.BUILD:
		Input.action_press(&"sneak")
		await _until(func() -> bool:
			if _over() < 300.0:
				Input.action_release(&"sneak")
			else:
				Input.action_press(&"sneak")
			return stream.state == WorldStream.State.COMING and stream.doing == "build")
		Input.action_release(&"sneak")
	_was_building = stream.doing == "build"
	print("      flying, stream %s %s, %.0f m over the ground" % [WorldStream.State.keys()[stream.state], stream.doing, _over()])


func _player() -> Player:
	return get_tree().get_first_node_in_group(&"player")


func _over() -> float:
	var at: Vector3 = _player().global_position
	return at.y - Journey.stream.land_now().height_at(at.x, at.z)


func _until(reached: Callable, most: float = 60.0) -> void:
	var began: int = Time.get_ticks_msec()
	while not reached.call() and Time.get_ticks_msec() - began < most * 1000.0:
		await get_tree().physics_frame


func _go() -> void:
	var began: int = Time.get_ticks_msec()
	Journey.travel(to)
	var seen: Dictionary = {}
	var open: float = -1.0
	var moves: float = -1.0
	var lifted: float = -1.0
	var pictures: int = 0
	var longest: float = 0.0
	var last: int = began
	var own: float = Ahead.own_ms()
	while Journey.is_busy():
		await get_tree().process_frame
		var now: int = Time.get_ticks_msec()
		var flight: Flight = Journey.flight
		if moves < 0.0:
			pictures += 1
			longest = maxf(longest, now - last)
			if now - last > 250:
				print("      a picture of %d ms, %d ms after the button (own work %d ms)" % [now - last, now - began, Ahead.own_ms() - own])
			own = Ahead.own_ms()
		last = now
		if not is_instance_valid(flight):
			continue
		seen = flight.clock
		if lifted < 0.0 and flight.stage > 0:
			lifted = (now - began) / 1000.0
		if open < 0.0 and flight.stage > 0 and flight._sky != null and flight._is_open_above():
			open = (now - began) / 1000.0
		if moves < 0.0 and flight._grown > 0.0005 and flight._line.visible:
			moves = (now - began) / 1000.0
			_judge(seen, lifted, open, moves, pictures, longest)
			if not whole:
				return
	_check(moves > 0.0 and TerrainShape.place == to and get_tree().current_scene.scene_file_path == Journey.scene_of(to), "%s: one arrives" % to)


## At once, for the rest of the journey may take long.
func _judge(seen: Dictionary, lifted: float, open: float, moves: float, pictures: int, longest: float) -> void:
	print("      %s: clock from the button, ms: %s" % [to, seen])
	print("      %s: by the clock: off the ground %.1f s, clouds open %.1f, line moves %.1f; %d pictures until then, longest %.0f ms" % [to, lifted, open, moves, pictures, longest])
	if begins == From.BUILD:
		_check(_was_building, "the next place was being built when the button was pressed")
	_check(open > 0.0 and moves - open < most_wait + longest / 1000.0, "%s: the line moves as soon as the clouds open" % to)
	_check(lifted > 0.0 and lifted < most_on_ground + longest / 1000.0, "%s: nobody waits on the ground" % to)
	# Headless the next place is built in one single picture, and the clock says nothing, see Ahead.side_by_side.
	var waited: float = moves if Ahead.side_by_side else Journey.flight._seconds
	_check(waited < most_to_line, "%s: the line moves %.1f s after the button" % [to, waited])


func _check(good: bool, what: String) -> void:
	print(("ok    " if good else "FAIL  ") + what)
	_failures += int(not good)
