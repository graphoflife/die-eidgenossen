extends "res://tools/stream_plane_test.gd"
## Whistles for the helicopter on the big map, flies out of the place, hovers, sets down where no
## place stands, waits for the real one, takes off again and gets out. With `roof` it sets down on
## a roof of simple land instead, and must stand on the real one or beside it afterwards.
## Needs a window for the order of things.

@export var hovers_at: float = 60.0
@export var roof: bool = false
## Without calling it and taking off: the player sits in it near the edge of the place, high up.
@export var starts_in_air: bool = false


func _ready() -> void:
	OS.add_logger(_errors)
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000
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
	var stream: WorldStream = Journey.stream
	var own := OwnHelicopter.of(_now())
	var craft: Helicopter = await _in_the_air(own) if starts_in_air else await _called(own)
	var start: Vector2 = _swiss()
	var at: Vector3
	_before = Vector2.INF
	_jump = 0.0
	_farthest = 0.0
	Input.action_press(&"run")
	var began: int = Time.get_ticks_msec()
	while _swiss().distance_to(start) < flies_metres and Time.get_ticks_msec() - began < 80000:
		await get_tree().physics_frame
		_steer_to(craft)
		_lowest = minf(_lowest, craft.above())
	_all_up()
	_check(stream.is_away() and stream.arrived == 0, "flies on over the land, %.1f km in %.0f s, no place in the way" % [_swiss().distance_to(start) / 1000.0, (Time.get_ticks_msec() - began) / 1000.0])
	_check(_now().other_way is Piloting and _lowest > 2.0 and _jump < 15.0 and _farthest < 25.0, "never near the ground (%.1f m), no jump (%.1f m), camera at most %.1f m away" % [_lowest, _jump, _farthest])
	await get_tree().create_timer(3.0).timeout
	var hangs: Vector3 = craft.global_position
	await get_tree().create_timer(1.5).timeout
	_check(craft.flying and craft.speed < 1.0, "hangs still in the air: %.1f m in 1.5 s" % craft.global_position.distance_to(hangs))
	if roof:
		await _over_a_roof(craft)
	_errors_of("in flight")
	Input.action_press(&"sneak")
	began = Time.get_ticks_msec()
	await _until(func() -> bool: return not craft.flying, 60.0)
	_all_up()
	at = craft.global_position
	var high: float = at.y - stream.land_now().height_at(at.x, at.z)
	_check(not craft.flying and (not roof or high > Arriving.ROOF_FROM), "sets down after %.1f s, %s, %.2f m over the land" % [(Time.get_ticks_msec() - began) / 1000.0, "on simple land" if stream.arrived == 0 else "in the place", high])
	var on_simple: bool = stream.arrived == 0
	var here: Vector2 = _swiss()
	await _until(func() -> bool: return stream.arrived > 0 and not stream.is_away(), 100.0)
	await _steps(60)
	at = craft.global_position
	high = at.y - TerrainShape.shared().height_at(at.x, at.z)
	_check(stream.arrived == 1 and is_instance_valid(craft) and _now().other_way is Piloting and (_now().other_way as Piloting).craft == craft and craft.driver == _now(), "the place comes in, still in the same helicopter")
	_check(OwnHelicopter.of(_now()).craft == craft and OwnHelicopter.of(_now()).is_next, "and it still hears the whistle")
	_check(not craft.flying and absf(craft.above()) < 0.3 and _jump < 25.0, "it stands on %s (%.2f m over the land), moved %.1f m" % ["a roof" if high > Arriving.ROOF_FROM else "the ground", high, here.distance_to(_swiss())])
	# Set down between real trees is what the pilot wanted; only what comes in later must keep away.
	if on_simple:
		_check(_touches(craft).is_empty(), "nothing stands in its rotor %s" % [_touches(craft).slice(0, 2)])
	_errors_of("after the change")
	Input.action_press(&"jump")
	await _until(func() -> bool: return craft.flying and craft.above() > 5.0, 8.0)
	Input.action_release(&"jump")
	_check(craft.flying, "takes off again")
	Input.action_press(&"sneak")
	await _until(func() -> bool: return not craft.flying, 12.0)
	Input.action_release(&"sneak")
	Input.action_press(&"interact")
	await get_tree().create_timer(0.2).timeout
	Input.action_release(&"interact")
	await get_tree().create_timer(1.5).timeout
	_check(_now().other_way == null and _now().is_on_floor(), "gets out and stands")
	var from_here: Vector2 = _swiss()
	Input.action_press(&"move_back")
	await _steps(60)
	Input.action_release(&"move_back")
	_check(_swiss().distance_to(from_here) > 0.5, "and walks on, %.1f m" % _swiss().distance_to(from_here))
	print("stream helicopter test: %d failure(s)" % _failures)
	Journey.farewell.quit(_failures)


func _called(own: OwnHelicopter) -> Helicopter:
	for i: int in 4:
		await _whistle()
	_check(own.is_next and own.is_coming() and not OwnPlane.of(_now()).is_coming() and not is_instance_valid(OwnPlane.of(_now()).craft), "whistled four times: the helicopter, nothing else")
	await _until(func() -> bool: return not own.is_coming(), 15.0)
	var craft := own.craft as Helicopter
	await _steps(40)
	var land: TerrainShape = TerrainShape.shared()
	var at: Vector3 = craft.global_position
	_check(not craft.flying and not land.is_wet(at.x, at.z) and absf(at.y - land.height_at(at.x, at.z)) < 0.4, "it stands %.0f m away, slope %.0f degrees, %.2f m over the land" % [at.distance_to(_now().global_position), rad_to_deg(acos(land.normal_at(at.x, at.z).y)), at.y - land.height_at(at.x, at.z)])
	_now().go_by(craft.taken_by())
	await get_tree().create_timer(1.8).timeout
	Input.action_press(&"jump")
	await _until(func() -> bool: return craft.above() > hovers_at, 20.0)
	_check(craft.flying, "rises to %.0f m" % craft.above())
	return craft


func _in_the_air(own: OwnHelicopter) -> Helicopter:
	var craft := Helicopter.new()
	own.take(craft)
	_now().get_parent().add_child(craft)
	var at: Vector2 = towards.normalized() * 480.0
	craft.put_at(Vector3(at.x, TerrainShape.shared().height_at(at.x, at.y) + hovers_at, at.y), atan2(-towards.x, -towards.y))
	craft.turning = 1.0
	craft.flying = true
	_now().go_by(craft.taken_by())
	await get_tree().create_timer(1.0).timeout
	return craft


## Slowly over the nearest simple house; by hand that is a matter of a few seconds.
func _over_a_roof(craft: Helicopter) -> void:
	var stream: WorldStream = Journey.stream
	var at := Vector2(craft.global_position.x, craft.global_position.z)
	var best := Vector2.INF
	# The simple villages stand some seconds after the old place is gone.
	await _until(func() -> bool: return not stream.land.houses_near(at, 900.0).is_empty(), 25.0)
	for house: Transform3D in stream.land.houses_near(at, 900.0):
		var there := Vector2(house.origin.x, house.origin.z)
		if there.distance_to(at) < best.distance_to(at):
			best = there
	_check(best != Vector2.INF, "a house is near, %.0f m" % best.distance_to(at))
	if best == Vector2.INF:
		return
	craft.global_position = Vector3(best.x, stream.land.shape.height_at(best.x, best.y) + 45.0, best.y)
	await get_tree().create_timer(2.0).timeout
	_jump = 0.0


func _steer_to(craft: Helicopter) -> void:
	var off: float = angle_difference(craft.heading(), atan2(-towards.x, -towards.y))
	_hold(&"move_left", off > 0.1)
	_hold(&"move_right", off < -0.1)
	_hold(&"move_forward", absf(off) < 0.8)
	_hold(&"jump", craft.above() < hovers_at - 10.0)
	_hold(&"sneak", craft.above() > hovers_at + 60.0)


func _touches(craft: Aircraft) -> Array[String]:
	var found: Array[String] = []
	for i: int in 16:
		var middle: Vector3 = craft.global_position + Vector3.UP * 3.0
		var ray := PhysicsRayQueryParameters3D.create(middle, middle + Vector3(cos(i * TAU / 16.0), 0, sin(i * TAU / 16.0)) * 4.5)
		ray.exclude = [craft.get_rid(), _now().get_rid()]
		var hit: Dictionary = _now().get_world_3d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty():
			found.append("%s at %.1f m" % [hit.collider, middle.distance_to(hit.position)])
	return found


func _all_up() -> void:
	super()
	for action: StringName in [&"jump", &"sneak", &"run"]:
		Input.action_release(action)


func _until(reached: Callable, most: float) -> void:
	var began: int = Time.get_ticks_msec()
	while not reached.call() and Time.get_ticks_msec() - began < most * 1000.0:
		await get_tree().physics_frame


func _steps(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame
