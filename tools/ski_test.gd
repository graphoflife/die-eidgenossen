extends Node
## Open one of the ski_test scenes and press F6. Modern skis on the practice
## piste of the test world: speed, grip, jumps, falls, a whole run by the pad.

@export var part: StringName = &"feel"

var _player: Player
var _rig: Node3D
var _yard: PisteYard
var _pilot := SkiPilot.new()
var _failures: int = 0
var _deepest: float = 0.0
var _fastest: float = 0.0


func _ready() -> void:
	var world: Node = (load("res://scenes/dev_world.tscn") as PackedScene).instantiate()
	add_child(world)
	_player = world.get_node("Player")
	_rig = _player.get_node("CameraRig")
	add_child(_pilot)
	_pilot.on = false
	await _wait(1.0)
	_yard = get_tree().get_first_node_in_group(&"piste_yard")
	Season.use(&"winter")
	Weather.jump_to(&"clear")
	await _wait(0.5)
	var parts: Dictionary = {&"feel": _test_feel, &"course": _test_course, &"falls": _test_falls, &"numbers": _test_numbers}
	await (parts[part] as Callable).call()
	print("ski test %s: %d failure(s)" % [part, _failures])
	get_tree().quit(1 if _failures > 0 else 0)


func _process(_delta: float) -> void:
	if _player == null:
		return
	_fastest = maxf(_fastest, _player.velocity.length())
	_deepest = maxf(_deepest, TerrainShape.shared().height_at(_player.global_position.x, _player.global_position.z) - _player.global_position.y)


# --- The mechanics alone, on an endless plane ------------------------------------------------

func _plane(grade: float) -> Callable:
	return func(_x: float, z: float) -> float: return -z * grade


func _bench(grade: float, kind: int, speed: float, race: bool = true) -> SkiRun:
	var r: SkiRun = AlpineSkiing.new(race).run if race else _free_run()
	r.height_of = _plane(grade)
	_layer = func(_x: float, _z: float) -> int: return kind
	SkiSnow.lay(_layer)
	r.place(Vector3(0, 0, 0), PI, Vector3(0, -grade, 1.0).normalized() * speed)
	return r


var _layer := Callable()


func _free_run() -> SkiRun:
	return AlpineSkiing.new(false).run


func _go(r: SkiRun, seconds: float) -> void:
	for i: int in int(seconds * 60.0):
		r.advance(1.0 / 60.0)
		if r.fell:
			return


func _clear() -> void:
	SkiSnow.take_away(_layer)


func _test_numbers() -> void:
	const G: int = SkiSnow.Kind.GROOMED
	var r: SkiRun = _bench(0.25, G, 10.0)
	_go(r, 60.0)
	var upright: float = r.speed() * 3.6
	_clear()
	r = _bench(0.25, G, 10.0)
	r.want_tuck = 1.0
	_go(r, 90.0)
	var tucked: float = r.speed() * 3.6
	_clear()
	_check("upright about 70-95 km/h on a slope of 25 %", upright > 70.0 and upright < 95.0, "%.0f km/h" % upright)
	_check("in the tuck 120-165 km/h", tucked > 120.0 and tucked < 165.0, "%.0f km/h" % tucked)

	# Two seconds straight, carved and drifting: what does the bend itself cost?
	var left: Array[float] = []
	for how: Vector2 in [Vector2(0.0, 0.0), Vector2(0.75, 0.0), Vector2(0.75, 0.5)]:
		r = _bench(0.0, G, 22.0)
		r.steer = how.x
		r.want_brake = how.y
		_go(r, 2.0)
		left.append(r.speed())
		_clear()
	_check("a carved bend keeps the speed, a drifted one eats it", left[1] > left[0] - 1.5 and left[2] < left[1] - 6.0, "22.0 -> %.1f straight, %.1f carved, %.1f drifted" % left)

	# Radius: no tighter than the ski's shape, wider with speed.
	var radii: Array[float] = []
	for v: float in [14.0, 30.0]:
		r = _bench(0.0, G, v)
		r.steer = 0.80
		_go(r, 0.8)
		var from: float = atan2(r.velocity.x, r.velocity.z)
		_go(r, 0.2)
		radii.append(r.speed() * 0.2 / maxf(absf(angle_difference(from, atan2(r.velocity.x, r.velocity.z))), 0.001))
		_clear()
	_check("the bend grows with the speed", radii[0] > 14.0 and radii[1] > radii[0] * 1.8, "%.0f m at 50 km/h, %.0f m at 108 km/h" % radii)

	# The limit: warning first, then the skid. Ice gives way where the piste holds.
	var held: Array[float] = []
	for kind: int in [G, SkiSnow.Kind.ICE]:
		var most: float = 0.0
		for i: int in range(4, 21):
			r = _bench(0.0, kind, 26.0)
			r.steer = i / 20.0
			var broke: bool = false
			for k: int in 72:
				r.advance(1.0 / 60.0)
				broke = broke or r.skidding > 0.5
			_clear()
			if not broke:
				most = i / 20.0
		held.append(most)
	_check("groomed snow holds more edge than ice", held[0] > held[1] + 0.12, "stick up to %.2f against %.2f" % held)
	r = _bench(0.0, G, 28.0)
	r.steer = 1.0
	var warned: float = -1.0
	var broke_at: float = -1.0
	for k: int in 240:
		r.advance(1.0 / 60.0)
		if warned < 0.0 and r.chatter > 0.4:
			warned = k / 60.0
		if broke_at < 0.0 and r.skidding > 0.5:
			broke_at = k / 60.0
	_clear()
	_check("one feels it before the edge breaks out", warned >= 0.0 and broke_at > warned + 0.12, "trembles at %.2f s, slips at %.2f s" % [warned, broke_at])
	_check("the skid costs speed", r.speed() < 24.0, "28 -> %.1f m/s" % r.speed())

	# Across a steep slope the edges hold.
	r = _bench(0.45, G, 0.0)
	r.place(Vector3.ZERO, PI * 0.5, Vector3(-12, 0, 0))
	r.steer = 0.0
	_go(r, 0.7)
	_check("stands on its edges across the slope", r.skidding < 0.5 and r.body.z < 5.0, "%.1f m lost in 0.7 s" % r.body.z)
	_clear()
	r = _bench(0.35, G, 25.0)
	r.want_brake = 1.0
	var began: float = r.body.z
	var secs: float = 0.0
	while r.speed() > 0.5 and secs < 20.0:
		r.advance(1.0 / 60.0)
		secs += 1.0 / 60.0
	_clear()
	_check("stops from 90 km/h", secs < 8.0, "after %.1f s and %.0f m" % [secs, r.body.z - began])

	# Over an edge at 100 km/h: with and without the pre-jump.
	var flights: Array[float] = []
	for tap: bool in [false, true]:
		r = _bench(0.0, G, 0.0)
		r.height_of = func(_x: float, z: float) -> float: return -0.05 * z if z < 60.0 else -3.0 - 0.42 * (z - 60.0) + 0.0
		r.place(Vector3.ZERO, PI, Vector3(0, -1.4, 28.0))
		var air: float = 0.0
		for k: int in 300:
			r.absorb = tap and r.body.z > 52.0 and r.body.z < 63.0
			r.advance(1.0 / 60.0)
			if r.flying:
				air = maxf(air, r.air_time)
			r.fell = false
		flights.append(air)
		_clear()
	_check("a pre-jump shortens the flight", flights[1] < flights[0] - 0.12, "%.2f s, with the pre-jump %.2f s" % flights)

	# 45 m/s over rolling ground: never under it, whatever the frame rate.
	for rate: float in [144.0, 60.0, 20.0]:
		r = _bench(0.0, G, 0.0)
		var land := func(x: float, z: float) -> float: return -z * 0.3 + 1.6 * sin(z * 0.09) + 0.4 * sin(x * 0.2 + z * 0.31)
		r.height_of = land
		r.place(Vector3.ZERO, PI, Vector3(0, -12, 43.0))
		r.want_tuck = 1.0
		var deep: float = 0.0
		var hits: int = 0
		for k: int in int(rate * 12.0):
			r.advance(1.0 / rate)
			deep = maxf(deep, land.call(r.body.x, r.body.z) - r.feet().y)
			if r.fell:
				hits += 1
				r.recover()
		_check("never through the ground at %d pictures a second" % rate, deep < 0.12, "%.2f m, %.0f km/h, %d hard landings" % [deep, r.speed() * 3.6, hits])
		_clear()

	var t0: int = Time.get_ticks_usec()
	r = _bench(0.25, G, 25.0)
	for k: int in 600:
		r.advance(1.0 / 60.0)
	print("      one picture of mechanics: %.0f microseconds" % ((Time.get_ticks_usec() - t0) / 600.0))
	_clear()


# --- In the world, with the keys --------------------------------------------------------------

func _test_feel() -> void:
	var skis: AlpineSkiing = await _ski(60.0, 14.0)
	Input.action_press(&"use")
	await _wait(1.0)
	_check("the tuck closes", skis.run.tuck > 0.8, "%.2f" % skis.run.tuck)
	_release()
	Input.action_press(&"move_right")
	await _until(func() -> bool: return absf(skis.run.edge) > 0.5, 2.0)
	_check("a key leans the skier into the bend", skis.run.edge > 0.5, "%.0f degrees" % rad_to_deg(skis.run.edge))
	await _wait(0.6)
	_check("and the way bends to the right", _player.velocity.x < -2.0, "%.1f m/s aside" % _player.velocity.x)
	_release()

	skis = await _ski(60.0, 12.0)
	Input.action_press(&"move_back")
	await _until(func() -> bool: return _player.velocity.length() < 0.5, 8.0)
	_check("S brakes to a stop", _player.velocity.length() < 0.6, "")
	await _wait(0.8)
	_release()
	await _wait(1.0)
	await _tap(&"put_away")
	_check("the skis come off", _player.other_way == null or _player.velocity.length() > 2.0, "%.1f m/s" % _player.velocity.length())
	_player.on_foot()
	_check("own clothes are back", _all_shown(), "")
	Input.action_press(&"move_forward")
	await _wait(1.0)
	_release()
	_check("and the player walks", _player.velocity.length() > 0.6, "%.1f m/s" % _player.velocity.length())

	# On the flat and uphill.
	skis = await _ski(462.0, 0.0)
	Input.action_press(&"move_forward")
	var closest: float = INF
	for i: int in 210:
		await get_tree().process_frame
		closest = minf(closest, _between_skis(skis))
	_check("the skis never cross while pushing", closest > 0.02, "%.2f m at the closest" % closest)
	_check("skates on the flat", _player.velocity.length() > 2.5, "%.1f m/s" % _player.velocity.length())
	_release()
	skis = await _ski(405.0, 0.0, 0.0)
	var high: float = _player.global_position.y
	Input.action_press(&"move_forward")
	await _wait(5.0)
	_release()
	_check("climbs with open skis", _player.global_position.y > high + 0.7, "%.1f m up" % (_player.global_position.y - high))

	# What skis, pose, effects and camera cost the processor.
	skis = await _ski(60.0, 16.0)
	var spent: int = Time.get_ticks_usec()
	for i: int in 200:
		skis._process(1.0 / 120.0)
	print("      skis, pose, effects: %.2f ms a picture" % ((Time.get_ticks_usec() - spent) / 200000.0))

	# Leap from standing legs.
	skis = await _ski(260.0, 12.0)
	var flown: Array[float] = [0.0]
	Input.action_press(&"jump")
	await _wait(0.7)
	Input.action_release(&"jump")
	await _until(func() -> bool:
		flown[0] = maxf(flown[0], skis.run.air_time if skis.run.flying else 0.0)
		return false, 1.2)
	_check("hold and let go: a leap", flown[0] > 0.2, "%.2f s" % flown[0])

	# On other snow: the old practice hill, no groomed piste.
	await _place(Vector2(70, -340), PI)
	skis = AlpineSkiing.new(false, SkiOutfit.Kind.JACKET)
	_player.go_by(skis)
	await _wait(4.0)
	_check("works on any snowy slope", _player.velocity.length() > 4.0 and skis.run.snow.kind != SkiSnow.Kind.GROOMED, "%.1f m/s, snow %d" % [_player.velocity.length(), skis.run.snow.kind])

	# No snow.
	Season.use(&"summer")
	await _wait(0.6)
	await _place(Vector2(70, -330), PI)
	_player.go_by(AlpineSkiing.new(false))
	await _wait(3.0)
	_check("grass holds the skis", _player.velocity.length() < 1.5, "%.1f m/s" % _player.velocity.length())
	Season.use(&"winter")
	_player.on_foot()


func _all_shown() -> bool:
	var skeleton: Skeleton3D
	for child: Node in _player.get_node("Body").get_children():
		if child is Skeleton3D:
			skeleton = child
	return (skeleton.get_child(0) as MeshInstance3D).visible


## How far apart the skis lie where they come closest, metres; negative = crossed.
func _between_skis(skis: AlpineSkiing) -> float:
	var ways: Array[Transform3D] = skis.pose.skis
	var right: Vector3 = OtherWay.heading(skis.run.yaw).cross(Vector3.UP)
	var least: float = INF
	for along: float in [PisteGear.BEHIND, 0.2, 0.0, -0.3, PisteGear.BEHIND - 1.0]:
		var off := Vector3(0, 0, along * skis.gear.long)
		least = minf(least, (ways[1] * off - ways[0] * off).dot(right))
	return least


func _test_course() -> void:
	# The whole run by pad events alone, gates and all.
	var result: Array = []
	_yard.race.finished.connect(func(s: float, missed: int, _best: bool) -> void: result.assign([s, missed]))
	var times: Array[float] = []
	for tuck: float in [0.0, 1.0]:
		result.clear()
		var skis: AlpineSkiing = await _ski(2.0, 0.0)
		var falls: Array[int] = [0]
		skis.did.connect(func(what: StringName) -> void: falls[0] += 1 if what == &"fell" else 0)
		SkiPilot.send(JOY_AXIS_LEFT_Y, -1.0)
		_drive(skis, tuck)
		await _until(func() -> bool: return _player.velocity.length() > 6.0, 8.0)
		SkiPilot.send(JOY_AXIS_LEFT_Y, 0.0)
		_deepest = 0.0
		_fastest = 0.0
		await _until(func() -> bool: return not result.is_empty(), 60.0)
		_pilot.on = false
		SkiPilot.let_go()
		_check("a run with tuck %.0f arrives" % tuck, not result.is_empty() and falls[0] == 0, "%s, %d falls, fastest %.0f km/h" % [str(result), falls[0], _fastest * 3.6])
		_check("on the snow, not in it", _deepest < 0.15, "%.2f m" % _deepest)
		_check("no gate missed", not result.is_empty() and result[1] == 0, "")
		times.append(result[0] if not result.is_empty() else 99.0)
	_check("the tuck is quicker", times[1] < times[0] - 1.0, "%.2f against %.2f s" % [times[1], times[0]])
	# Elsewhere in the middle of a race.
	var racer: AlpineSkiing = await _ski(10.0, 8.0)
	await _until(func() -> bool: return _yard.race.running, 5.0)
	_player.global_position = TerrainShape.shared().on_ground(Vector2(70, -330), 0.1)
	await _wait(0.3)
	_check("carried away: the clock stops, the skis go on", not _yard.race.running and _player.other_way == racer and _player.global_position.distance_to(TerrainShape.shared().on_ground(Vector2(70, -330))) < 6.0, "%s" % _player.global_position)
	_player.on_foot()
	await _wait(0.1)
	_check("the camera is as before", is_equal_approx(float(_rig.get("follow_speed")), 14.0) and _rig.get("breathes") == true and is_zero_approx(float(_rig.get("roll"))), "")


func _test_falls() -> void:
	# Into the net.
	var skis: AlpineSkiing = await _ski(110.0, 16.0)
	var fell: Array[bool] = [false]
	skis.did.connect(func(what: StringName) -> void: fell[0] = fell[0] or what == &"fell")
	var right: Vector2 = PisteRibbon.side_at(PisteSlope.middle, 118.0)
	_player.velocity = Vector3(-right.x, -0.3, -right.y + 0.4).normalized() * 16.0
	await _wait(1.6)
	var off: float = (Vector2(_player.global_position.x, _player.global_position.z) - PisteSlope.middle(_player.global_position.z - PisteSlope.TOP.y)).length()
	_check("the net catches", fell[0] and off < 19.5, "%.1f m from the middle" % off)
	await _until(func() -> bool: return skis.state == AlpineSkiing.State.RIDE, 8.0)
	_check("up again within seconds", skis.state == AlpineSkiing.State.RIDE and skis.skis_off == 0.0, "")

	# A fall at full speed on the steep part.
	skis = await _ski(95.0, 30.0)
	skis.fall()
	var secs: float = 0.0
	var from: Vector3 = _player.global_position
	_deepest = 0.0
	while skis.state != AlpineSkiing.State.RIDE and secs < 12.0:
		await get_tree().process_frame
		secs += get_process_delta_time()
	_check("a fall at 108 km/h ends", secs < 6.5, "skiing again after %.1f s, %.0f m" % [secs, from.distance_to(_player.global_position)])
	_check("lying on the snow", _deepest < 0.2, "%.2f m" % _deepest)

	# A wall at speed never lets through.
	var wall := StaticBody3D.new()
	BuildingParts.add_box(wall, Vector3.ZERO, Vector3(14, 8, 0.3))
	add_child(wall)
	wall.global_position = TerrainShape.shared().on_ground(PisteSlope.middle(260.0))
	skis = await _ski(225.0, 45.0)
	await _wait(3.0)
	_check("45 m/s against a thin wall", _player.global_position.z < wall.global_position.z, "%.1f m before it" % (wall.global_position.z - _player.global_position.z))
	wall.queue_free()

	# Skis off in the air and while falling.
	skis = await _ski(170.0, 26.0)
	await _until(func() -> bool: return skis.run.flying, 4.0)
	var flew: bool = skis.run.flying
	_player.on_foot()
	await _wait(1.5)
	_check("a clean end in the air", flew and _player.other_way == null and _all_shown() and absf(_player.global_position.y - TerrainShape.shared().height_at(_player.global_position.x, _player.global_position.z)) < 0.6, "")
	skis = await _ski(95.0, 24.0)
	skis.fall()
	await _wait(0.4)
	_player.go_by(AlpineSkiing.new(false, SkiOutfit.Kind.OWN))
	await _wait(0.3)
	_check("straight from a fall into other skis", _player.other_way is AlpineSkiing and (_player.other_way as AlpineSkiing).state == AlpineSkiing.State.RIDE and _all_shown(), "")


# --- Helpers ----------------------------------------------------------------------------------

func _drive(skis: AlpineSkiing, tuck: float) -> void:
	_pilot.way = skis
	_pilot.tuck = tuck
	_pilot.gates = [Vector2(0, 0)]
	for gate: PisteGate in _yard.race.gates:
		var down: float = gate.get_meta(&"down")
		var here := Vector2(gate.global_position.x, gate.global_position.z)
		_pilot.gates.append(Vector2(down, (here - PisteSlope.middle(down)).dot(PisteRibbon.side_at(PisteSlope.middle, down))))
	_pilot.gates.append(Vector2(440, 0))
	_pilot.on = true


func _ski(down: float, speed: float, yaw: float = PI) -> AlpineSkiing:
	await _place(PisteSlope.middle(down), yaw)
	var skis := AlpineSkiing.new(true)
	_player.velocity = OtherWay.heading(yaw) * speed
	_player.go_by(skis)
	_deepest = 0.0
	_fastest = 0.0
	return skis


func _place(at: Vector2, yaw: float) -> void:
	_release()
	_player.on_foot()
	_player.moves.stop()
	_player.velocity = Vector3.ZERO
	_player.global_position = TerrainShape.shared().on_ground(at, 0.05)
	(_player.get_node("Body") as Node3D).rotation.y = yaw
	_rig.set("yaw", yaw)
	_rig.call("snap")
	await _wait(0.2)
	_player.velocity = Vector3.ZERO


func _tap(action: StringName) -> void:
	await get_tree().process_frame
	Input.action_press(action)
	await get_tree().process_frame
	await get_tree().process_frame
	Input.action_release(action)
	await get_tree().process_frame


func _release() -> void:
	for action: StringName in [&"move_forward", &"move_back", &"move_left", &"move_right", &"run", &"jump", &"sneak", &"use", &"aim", &"interact"]:
		Input.action_release(action)


func _until(done: Callable, seconds: float) -> void:
	var left: float = seconds
	while left > 0.0 and not done.call():
		await get_tree().process_frame
		left -= get_process_delta_time()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _check(what: String, good: bool, details: String) -> void:
	if not good:
		_failures += 1
	print("%s  %s   %s" % ["ok  " if good else "FAIL", what, details])
