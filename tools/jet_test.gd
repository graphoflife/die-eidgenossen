extends Node
## Open tools/jet_test.tscn and press F6. The jet in the lab, both ways of steering: rises, holds its height, turns,
## rolls, loops, minds a mountain, breaks no sound in here but in the open its speeds are right, lands by itself.

const TIME_SCALE: float = 2.0

var _failures: int = 0
var _world: Node
var _player: Player
var _jet: Jet


func _ready() -> void:
	Options.for_tools = true
	HowTo.at_boards = false
	_world = (load("res://scenes/lab.tscn") as PackedScene).instantiate()
	_world.name = "Main"
	add_child(_world)
	_player = _world.get_node(^"Player")
	Engine.time_scale = TIME_SCALE
	Engine.physics_ticks_per_second = int(60 * TIME_SCALE)
	Engine.max_physics_steps_per_frame = 30
	await _wait(1.0)
	for kind: Aeroplane.Kind in [Aeroplane.Kind.EASY, Aeroplane.Kind.FEELING]:
		await _fly(kind, "A" if kind == Aeroplane.Kind.EASY else "B")
	await _mouse(Aeroplane.Kind.EASY, "A")
	await _mouse(Aeroplane.Kind.FEELING, "B")
	await _speeds()
	print("jet test: %d failure(s)" % _failures)
	Journey.farewell.quit(1 if _failures > 0 else 0)


func _fly(kind: Aeroplane.Kind, id: String) -> void:
	_new(kind, 1200.0)
	_jet.put_at(Vector3(260.0, 0.05, 40.0), PI * 0.5)
	_player.put_at(_jet.position + Vector3(0, 0.1, 2.0), PI * 0.5)
	_player.go_by(_jet.taken_by())
	await _wait(0.6)
	Input.action_press(&"move_forward")
	var seconds: float = await _until(func() -> bool: return _jet.flying, 6.0)
	_check("%s: rises by itself" % id, _jet.flying and seconds < 3.0, "after %.1f s, %.0f m" % [seconds, Vector2(_jet.position.x - 260.0, _jet.position.z - 40.0).length()])
	_check("%s: nobody is seen in it" % id, not (_player.get_node("Body") as Node3D).visible, "")
	Input.action_release(&"move_forward")
	Input.action_press(&"move_back")
	await _until(func() -> bool: return _jet.above() > 150.0, 8.0)
	Input.action_release(&"move_back")
	await _wait(2.0)
	var high: float = _jet.above()
	await _wait(3.0)
	_check("%s: holds its height when let go" % id, absf(_jet.above() - high) < 15.0, "%.0f m, then %.0f m, at %.0f km/h" % [high, _jet.above(), _jet.velocity.length() * 3.6])
	var yaw: float = _jet.heading()
	Input.action_press(&"move_right")
	# With feeling the stick rolls it: on its wing, and then it goes round by itself.
	await _wait(1.6 if kind == Aeroplane.Kind.EASY else 0.35)
	var turned: float = angle_difference(yaw, _jet.heading())
	var lies: float = _jet.bank
	Input.action_release(&"move_right")
	_check("%s: turns to the right on its wing" % id, lies < -0.3 and turned < (-0.4 if kind == Aeroplane.Kind.EASY else 0.0), "%.2f radians, bank %.2f" % [turned, lies])
	await _wait(1.6)
	_check("%s: lies level again" % id, absf(_jet.bank) < 0.15, "bank %.2f" % _jet.bank)
	await _tap(&"roll")
	await _wait(0.4)
	var half: float = (_jet.body as JetBody).seat_space().basis.y.y
	await _wait(1.0)
	_check("%s: rolls" % id, half < 0.3 and (_jet.body as JetBody).seat_space().basis.y.y > 0.9, "on its head in the middle: %.2f" % half)
	high = _jet.above()
	Input.action_press(&"move_back")
	await get_tree().physics_frame
	await _tap(&"roll")
	Input.action_release(&"move_back")
	await _wait(_jet.loop_seconds * 0.5)
	var top: float = _jet.above()
	var upside: float = _jet.frame.y.y
	await _wait(_jet.loop_seconds * 0.5 + 0.3)
	_check("%s: loops and comes out as high as it went in" % id, _jet.loops == 1 and top > high + 40.0 and upside < -0.5 and absf(_jet.above() - high) < 40.0, "%.0f, %.0f, %.0f m" % [high, top, _jet.above()])
	Input.action_press(&"sneak")
	seconds = await _until(func() -> bool: return not _jet.flying and _jet.speed < 2.0, 45.0)
	Input.action_release(&"sneak")
	_check("%s: with the brake held it lands by itself" % id, not _jet.flying and _jet.speed < 2.0 and _jet.driver == _player, "%.0f s, %.1f m over the floor" % [seconds, _jet.above()])
	_player.on_foot()
	_jet.queue_free()
	await _wait(0.4)


## The mouse alone: the nose goes where one looks; keys take over at once and give it back.
func _mouse(kind: Aeroplane.Kind, id: String) -> void:
	_new(kind, 60000.0)
	_jet.small_share = 1.0
	_jet.small_burns = _jet.burns
	_jet.put_at(Vector3(260.0, 600.0, 40.0), PI * 0.5)
	_jet.flying = true
	_jet.pace = 240.0
	_player.go_by(_jet.taken_by())
	var rig: Node3D = _player.get_node(^"CameraRig")
	rig.set("yaw", PI * 0.5)
	rig.set("pitch", -0.12)
	await _wait(1.0)
	_look_by(rig, Vector2(1.2, 0.0))
	var seconds: float = await _until(func() -> bool: return absf(angle_difference(_jet.heading(), rig.get("yaw"))) < 0.05, 8.0)
	var over: float = 0.0
	for i: int in 180:
		await get_tree().physics_frame
		over = maxf(over, absf(angle_difference(_jet.heading(), rig.get("yaw"))))
	_check("%s, mouse: turns to where one looks and stays there" % id, seconds < 4.5 and over < 0.09 and absf(_jet.bank) < 0.1, "70 degrees in %.1f s, then at most %.1f degrees beside it, bank %.2f" % [seconds, rad_to_deg(over), _jet.bank])
	await _tap(&"put_away")
	var went: float = _jet.heading()
	_look_by(rig, Vector2(1.6, 0.2))
	var looked: float = rig.get("yaw")
	await _wait(3.0)
	_check("%s, mouse: F lets one look around while it flies straight on" % id, absf(angle_difference(went, _jet.heading())) < 0.05 and absf(angle_difference(looked, rig.get("yaw"))) < 0.02, "heading %.3f, view %.3f beside" % [angle_difference(went, _jet.heading()), angle_difference(looked, rig.get("yaw"))])
	await _tap(&"put_away")
	seconds = await _until(func() -> bool: return absf(angle_difference(_jet.heading(), rig.get("yaw"))) < 0.1, 8.0)
	_check("%s, mouse: F again brings the view back, not the jet round" % id, seconds < 6.0 and absf(angle_difference(went, _jet.heading())) < 0.1, "after %.1f s, heading %.3f beside" % [seconds, angle_difference(went, _jet.heading())])
	rig.set("pitch", -0.12)
	await _wait(0.5)
	# The hall is too low to dive and climb for long; the floor is asked for in the other tests.
	Jet.minds_mountains = false
	_look_by(rig, Vector2(0.0, -0.3))
	await _wait(1.5)
	var dives := Vector2(_jet.dip, -(float(rig.get("pitch")) + 0.12) / 0.7)
	_look_by(rig, Vector2(0.0, 0.65))
	await _wait(2.0)
	var climbs := Vector2(_jet.dip, -(float(rig.get("pitch")) + 0.12) / 0.7)
	Jet.minds_mountains = true
	_check("%s, mouse: down and up, as steep as one looks" % id, absf(dives.x - dives.y) < 0.08 and absf(climbs.x - climbs.y) < 0.08, "%.2f of %.2f, then %.2f of %.2f" % [dives.x, dives.y, climbs.x, climbs.y])
	_look_by(rig, Vector2(0.0, -0.35))
	await _wait(1.0)
	var yaw: float = _jet.heading()
	Input.action_press(&"move_right")
	_look_by(rig, Vector2(0.5, 0.0))
	await _wait(0.5)
	var keys: bool = not _jet.aims and _jet.bank < -0.3
	Input.action_release(&"move_right")
	await _wait(0.3)
	var still: bool = not _jet.aims
	_look_by(rig, Vector2(0.1, 0.0))
	await _wait(0.2)
	_check("%s: keys take over at once, the next move of the mouse takes it back" % id, keys and still and _jet.aims, "turned %.2f by keys" % angle_difference(yaw, _jet.heading()))
	# The same with the right stick of a gamepad, through real events.
	yaw = _jet.heading()
	_stick(1.0)
	await _wait(1.0)
	_stick(0.0)
	seconds = await _until(func() -> bool: return absf(angle_difference(_jet.heading(), rig.get("yaw"))) < 0.05, 6.0)
	_check("%s: the right stick flies it too" % id, angle_difference(yaw, _jet.heading()) < -0.4 and seconds < 5.0, "%.0f degrees, there %.1f s after letting go" % [rad_to_deg(angle_difference(_jet.heading(), yaw)), seconds])
	_player.on_foot()
	_jet.queue_free()
	await _wait(0.3)


func _stick(side: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = JOY_AXIS_RIGHT_X
	event.axis_value = side
	Input.parse_input_event(event)


func _look_by(rig: Node3D, much: Vector2) -> void:
	rig.call("_turn", much)


## As in the open country, only that the floor is flat.
func _speeds() -> void:
	_new(Aeroplane.Kind.EASY, 60000.0)
	_jet.small_share = 1.0
	_jet.small_burns = _jet.burns
	_jet.put_at(Vector3(260.0, 300.0, 40.0), PI * 0.5)
	_jet.flying = true
	_jet.pace = 150.0
	_player.go_by(_jet.taken_by())
	await _wait(8.0)
	var usual: float = _jet.velocity.length() * 3.6
	var broke: Array[bool] = [false]
	_jet.happened.connect(func(what: StringName) -> void: broke[0] = broke[0] or what == &"sound_broken")
	Input.action_press(&"run")
	await _wait(9.0)
	var full: float = _jet.velocity.length() * 3.6
	Input.action_release(&"run")
	Input.action_press(&"sneak")
	_jet.lands_from = 0.0
	await _wait(9.0)
	var slow: float = _jet.velocity.length() * 3.6
	Input.action_release(&"sneak")
	_check("its speeds", absf(usual - 1000.0) < 30.0 and absf(full - 3000.0) < 60.0 and slow < 280.0 and broke[0], "%.0f, with the afterburner %.0f, braked %.0f km/h, ring of cloud: %s" % [usual, full, slow, broke[0]])
	_player.on_foot()


func _new(kind: Aeroplane.Kind, wide: float) -> void:
	_jet = Jet.new()
	_jet.kind = kind
	_jet.room = FlightRoom.of(Vector2(260.0, 40.0), Vector2(wide, wide), 800.0)
	_world.add_child(_jet)


# --- Helpers ----------------------------------------------------------------------

func _tap(key: StringName) -> void:
	Input.action_press(key)
	await _wait(0.06)
	Input.action_release(key)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, true).timeout


func _until(is_so: Callable, most: float) -> float:
	var steps: int = 0
	while not is_so.call() and steps < most * 60.0:
		await get_tree().physics_frame
		steps += 1
	return steps / 60.0


func _check(what: String, good: bool, says: String) -> void:
	_failures += int(not good)
	print("%s  %s  %s" % ["ok  " if good else "FAIL", what, says])
