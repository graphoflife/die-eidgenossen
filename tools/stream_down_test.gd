extends Node
## F puts whoever flies on the ground within about a second, whatever the stream does just now:
## in a place, while the old one goes, between places, while the next one is being built, just
## before the change, in the very pictures of the change, and just after it. Counted in steps of the game and by the clock.

enum When {HOME, LEAVING, AWAY, BUILD, PUT_UP, CLEAR_UP, GONE, SWAP}

@export var cases: Array[When] = [When.HOME, When.LEAVING, When.AWAY]
@export var from := Vector2(647000, 199000)
@export var year: int = 1478
## Seconds of the game from F until the feet touch the ground.
@export var allowed: float = 1.6
## The same by the clock: a busy computer may lose a little more. Counts only with a window: without one the game stands while a place is built.
@export var by_clock: float = 2.5
@export var limit: float = 400.0

var _failures: int = 0
var _errors := ErrorCount.new()
var _way := Vector2(-1.0, 0.4)


func _ready() -> void:
	OS.add_logger(_errors)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_watch()
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	WorldTime.use(year)
	Season.use(&"summer")
	DayClock.set_hours(10.0)
	Weather.auto_change = false
	Weather.jump_to(&"clear")
	OpenShape.choose(from)
	get_tree().change_scene_to_file(Journey.scene_of(&"open"))
	await get_tree().create_timer(3.0).timeout
	_errors.take()
	for one: When in cases:
		await _case(one)
	print("stream down test: %d failure(s)" % _failures)
	Journey.farewell.quit(_failures)


func _case(when: When) -> void:
	var stream: WorldStream = Journey.stream
	var name_of: String = When.keys()[when]
	Flying.toggle(_now())
	await _press(&"jump", 3.0)
	var rig: Node3D = _now().get_node(^"CameraRig")
	rig.set("yaw", atan2(-_way.x, _way.y))
	rig.set("pitch", 0.0)
	if when != When.HOME:
		Input.action_press(&"run")
		Input.action_press(&"move_forward")
		if when == When.LEAVING:
			await _until(func() -> bool: return stream.state == WorldStream.State.LEAVING)
			await _frames(6)
		else:
			await _until(func() -> bool: return stream.state == WorldStream.State.AWAY)
		Input.action_release(&"run")
		Input.action_release(&"move_forward")
	if when != When.HOME:
		# The hills may have come up to the flight.
		Input.action_press(&"jump")
		await _until(func() -> bool: return _over() > 200.0)
		Input.action_release(&"jump")
	if when >= When.BUILD:
		# GONE: a place is being built, but the flier leaves it far behind and lands elsewhere.
		# Low enough for the next place to be built, still high above the ground.
		await _until(func() -> bool: return stream.state == WorldStream.State.COMING or not _sink_to(400.0))
		Input.action_release(&"sneak")
		var doing: String = ["build", "put up", "clear up", "build", "swap"][when - When.BUILD]
		await _until(func() -> bool: return stream.doing == doing)
	if when == When.GONE:
		var there: Vector2 = _swiss()
		Input.action_press(&"run")
		Input.action_press(&"move_forward")
		await _until(func() -> bool: return _swiss().distance_to(there) > 1600.0 and not _is_wet_ahead())
		Input.action_release(&"run")
		Input.action_release(&"move_forward")
		# Level flight meets hills on its way: F close above a slope would only be a hop.
		Input.action_press(&"jump")
		await _until(func() -> bool: return _over() > 200.0)
		Input.action_release(&"jump")
	print("      %s: F pressed at %.0f s, %s %s" % [name_of, Time.get_ticks_msec() / 1000.0, WorldStream.State.keys()[stream.state], stream.doing])
	var was: String = "%s %s" % [WorldStream.State.keys()[stream.state], stream.doing]
	var high: float = _over()
	Input.action_press(&"put_away")
	var began: int = Time.get_ticks_msec()
	var steps: int = Engine.get_physics_frames()
	await _frames(2)
	Input.action_release(&"put_away")
	await _until(func() -> bool: return _now().other_way == null and _now().is_on_floor())
	var took: float = float(Engine.get_physics_frames() - steps) / Engine.physics_ticks_per_second
	var clock: float = (Time.get_ticks_msec() - began) / 1000.0
	_check(high > 30.0 and _now().is_on_floor() and took < allowed and (clock < by_clock or not Ahead.side_by_side), "%s (%s): from %.0f m until the feet are on the ground in %.1f s of the game, %.1f s by the clock" % [name_of, was, high, took, clock])
	await _frames(20)
	# The place that comes in just now may put the feet down a hand above its ground.
	for i: int in 15:
		if not _now().is_on_floor():
			await _frames(1)
	_check(_now().is_on_floor() and absf(_over()) < 1.5, "%s: stands there (%.2f m over the land, floor %s, slope %.0f degrees, falls %.1f m/s, does %s)" % [name_of, _over(), _now().is_on_floor(), rad_to_deg(acos(TerrainShape.shared().normal_at(_now().global_position.x, _now().global_position.z).y)), _now().velocity.y, _now().other_way])
	var before: Vector2 = _swiss()
	await _press(&"move_forward", 1.5)
	_check(_swiss().distance_to(before) > 1.0, "%s: walks on at once, %.1f m" % [name_of, _swiss().distance_to(before)])
	# Then the place comes in around, or it is there.
	var landed: int = Time.get_ticks_msec()
	# Near the end of the old place the next one stands ready beside it.
	var is_ready := func() -> bool: return stream.state == WorldStream.State.COMING and stream.doing == "wait" and stream.land.shape.inner != null
	await _until(func() -> bool: return stream.state == WorldStream.State.HOME or stream.state == WorldStream.State.LEAVING or is_ready.call(), 90.0)
	await _frames(30)
	_check(_now().is_on_floor() and _over() > -1.0 and (stream.state == WorldStream.State.HOME or when == When.LEAVING), "%s: and still stands when the place is there, %.0f s later (%s %s, %.2f m over the land)" % [name_of, (Time.get_ticks_msec() - landed) / 1000.0, WorldStream.State.keys()[stream.state], stream.doing, _over()])
	var found: Array[String] = _errors.take()
	_check(found.is_empty(), "%s: no errors%s" % [name_of, "" if found.is_empty() else ": %d, first %s" % [found.size(), found[0]]])


## Down to this height over the ground; false once it is reached.
func _sink_to(high: float) -> bool:
	if _over() > high:
		Input.action_press(&"sneak")
		return true
	Input.action_release(&"sneak")
	return true


## In a lake one swims: that is stream_ground_test_lake.
func _is_wet_ahead() -> bool:
	var land: TrueShape = Journey.stream.land_now()
	for seconds: float in [0.0, 0.25, 0.5, 0.75, 1.0]:
		var at: Vector3 = _now().global_position + _now().velocity * seconds
		if land.is_wet(at.x, at.z):
			return true
	return false


func _until(reached: Callable, most: float = 45.0) -> void:
	var began: int = Time.get_ticks_msec()
	while not reached.call() and Time.get_ticks_msec() - began < most * 1000.0:
		await get_tree().physics_frame


func _frames(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


func _over() -> float:
	var at: Vector3 = _now().global_position
	return at.y - TerrainShape.shared().height_at(at.x, at.z)


func _press(action: StringName, seconds: float) -> void:
	Input.action_press(action)
	await get_tree().create_timer(seconds).timeout
	Input.action_release(action)


func _swiss() -> Vector2:
	var at: Vector3 = _now().global_position
	return (TerrainShape.shared() as TrueShape).to_swiss(at.x, at.z)


func _now() -> Player:
	if Journey.stream.is_away():
		return Journey.stream._player
	return get_tree().get_first_node_in_group(&"player")


func _watch() -> void:
	while Time.get_ticks_msec() < limit * 1000.0:
		await get_tree().process_frame
	print("FAIL  in time, state %d %s" % [Journey.stream.state, Journey.stream.doing])
	Journey.farewell.quit(1)


func _check(good: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if good else "FAIL", what])
	_failures += 0 if good else 1
