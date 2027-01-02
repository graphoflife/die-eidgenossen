extends Node
## Whistles for the small aeroplane on the big map, gets in, flies out of the place low over the
## land, lands where no place stands, and rolls on while the real one comes in. Needs a window for
## the order of things; without one the place is there at once.

@export var from := Vector2(645700, 198530)
@export var towards := Vector2(-1.0, 0.4)
@export var year: int = 1478
@export var flies_metres: float = 1250.0
@export var pictures: String = ""
@export var limit: float = 170.0

var _failures: int = 0
var _errors := ErrorCount.new()
var _farthest: float = 0.0
var _jump: float = 0.0
var _before := Vector2.INF
var _lowest: float = INF
var _number: int = 0
var _next: float = 0.0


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
	var own := OwnPlane.of(_now())
	await _whistle()
	_check(OwnHorse.of(_now()).horse != null and own.craft == null and not own.is_next and not OwnCar.of(_now()).is_next, "one whistle: the horse")
	await _whistle()
	_check(OwnCar.of(_now()).is_next and not own.is_next, "whistled again at once: the car")
	await _whistle()
	_check(own.is_next and own.is_coming() and not OwnCar.of(_now()).is_coming() and not OwnHorse.of(_now()).horse.is_coming(), "and once more: the aeroplane, nothing else")
	var began: int = Time.get_ticks_msec()
	while own.is_coming() and Time.get_ticks_msec() - began < 15000:
		await get_tree().physics_frame
	var plane: Aeroplane = own.craft
	var land: TerrainShape = TerrainShape.shared()
	for i: int in 30:
		await get_tree().physics_frame
	var at: Vector3 = plane.global_position
	print("      stands %.0f m away, slope %.0f degrees, %.2f m over the land" % [at.distance_to(_now().global_position), rad_to_deg(acos(land.normal_at(at.x, at.z).y)), at.y - land.height_at(at.x, at.z)])
	_check(not land.is_wet(at.x, at.z) and land.normal_at(at.x, at.z).y > 0.90 and absf(at.y - land.height_at(at.x, at.z)) < 0.4, "it stands on flat dry land")
	_now().go_by(plane.taken_by())
	await get_tree().create_timer(1.0).timeout
	var start: Vector2 = _swiss()
	Input.action_press(&"run")
	Input.action_press(&"move_forward")
	began = Time.get_ticks_msec()
	while not plane.flying and Time.get_ticks_msec() - began < 12000:
		await get_tree().physics_frame
	_check(plane.flying, "takes off after %.1f s" % ((Time.get_ticks_msec() - began) / 1000.0))
	Input.action_release(&"move_forward")
	_before = Vector2.INF
	_jump = 0.0
	# It got in from far away: the camera had to come after.
	_farthest = 0.0
	began = Time.get_ticks_msec()
	while _swiss().distance_to(start) < flies_metres and Time.get_ticks_msec() - began < 95000:
		await get_tree().physics_frame
		_steer(plane)
		_lowest = minf(_lowest, plane.above())
	Input.action_release(&"run")
	_all_up()
	_check(stream.is_away() and stream.arrived == 0, "flies on over the land, %.1f km in %.0f s, no place in the way" % [_swiss().distance_to(start) / 1000.0, (Time.get_ticks_msec() - began) / 1000.0])
	_check(_now().other_way is Piloting and _lowest > -0.5 and _jump < 15.0 and _farthest < 25.0, "never through the ground (%.1f m), no jump (%.1f m), camera at most %.1f m away" % [_lowest, _jump, _farthest])
	_errors_of("in flight")
	Input.action_press(&"move_forward")
	began = Time.get_ticks_msec()
	while plane.flying and Time.get_ticks_msec() - began < 45000:
		await get_tree().physics_frame
	_all_up()
	var here: Vector3 = plane.global_position
	_check(not plane.flying and _now().other_way is Piloting, "lands after %.1f s, %s, %.2f m over the land" % [(Time.get_ticks_msec() - began) / 1000.0, "on simple land" if stream.arrived == 0 else "in the place", plane.above()])
	began = Time.get_ticks_msec()
	# Rolled near the end of the place the next one is kept ready, as for a car.
	while (stream.arrived == 0 or stream.is_away() and stream.doing != "wait") and Time.get_ticks_msec() - began < 45000:
		await get_tree().physics_frame
	print("      %.0f m before the end of the place, state %s %s" % [SettingOut.to_end(plane.global_position, stream.land_now().half), WorldStream.State.keys()[stream.state], stream.doing])
	for i: int in 60:
		await get_tree().physics_frame
	_check(stream.arrived == 1 and is_instance_valid(plane) and _now().other_way is Piloting and (_now().other_way as Piloting).craft == plane and plane.driver == _now(), "the place comes in, still in the same aeroplane")
	_check(absf(plane.above()) < 0.6 and _jump < 15.0, "it stands on the ground of the place (%.2f m), moved %.1f m" % [plane.above(), here.distance_to(plane.global_position)])
	var touches: Array[String] = []
	for i: int in 16:
		var middle: Vector3 = plane.global_position + Vector3.UP * 2.8
		var ray := PhysicsRayQueryParameters3D.create(middle, middle + Vector3(cos(i * TAU / 16.0), 0, sin(i * TAU / 16.0)) * 4.5)
		ray.exclude = [plane.get_rid(), _now().get_rid()]
		var hit: Dictionary = _now().get_world_3d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty():
			touches.append("%s at %.1f m" % [hit.collider, middle.distance_to(hit.position)])
	_check(touches.is_empty(), "nothing stands in its wings %s" % [touches.slice(0, 2)])
	_errors_of("after the change")
	Input.action_press(&"interact")
	await get_tree().create_timer(0.2).timeout
	Input.action_release(&"interact")
	await get_tree().create_timer(1.5).timeout
	_check(_now().other_way == null and _now().is_on_floor(), "gets out and stands")
	print("stream plane test: %d failure(s)" % _failures)
	Journey.farewell.quit()


func _process(delta: float) -> void:
	var eye: Camera3D = get_viewport().get_camera_3d()
	if _now() == null or eye == null or not TerrainShape.shared() is TrueShape:
		return
	if _now().is_ancestor_of(eye):
		_farthest = maxf(_farthest, eye.global_position.distance_to(_now().global_position))
	if _before != Vector2.INF:
		_jump = maxf(_jump, _swiss().distance_to(_before) - 60.0 * delta)
	_before = _swiss()
	_next -= delta
	if pictures != "" and _next < 0.0:
		_next = 1.5
		var picture: Image = get_viewport().get_texture().get_image()
		picture.resize(960, 540)
		picture.save_jpg("%s_%03d.jpg" % [pictures, _number], 0.9)
		_number += 1


func _whistle() -> void:
	# Not from a timer: that comes after everybody has looked at the keys of this picture.
	await get_tree().physics_frame
	Input.action_press(&"whistle")
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release(&"whistle")
	await get_tree().create_timer(0.15).timeout


func _steer(plane: Aeroplane) -> void:
	var off: float = angle_difference(plane.heading(), atan2(-towards.x, -towards.y))
	_hold(&"move_left", off > 0.1)
	_hold(&"move_right", off < -0.1)
	_hold(&"move_back", plane.above() < 60.0)
	_hold(&"move_forward", plane.above() > 110.0)


func _hold(action: StringName, on: bool) -> void:
	if on:
		Input.action_press(action)
	else:
		Input.action_release(action)


func _all_up() -> void:
	for action: StringName in [&"move_left", &"move_right", &"move_back", &"move_forward"]:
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
	get_tree().quit(1)


func _errors_of(what: String) -> void:
	var found: Array[String] = _errors.take()
	_check(found.is_empty(), "%s: no errors%s" % [what, "" if found.is_empty() else ": %d, first %s" % [found.size(), found[0]]])


func _check(good: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if good else "FAIL", what])
	_failures += 0 if good else 1
