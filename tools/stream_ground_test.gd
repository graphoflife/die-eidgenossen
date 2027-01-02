extends Node
## Lands with F on land where no place stands yet, walks on at once, and goes on walking when the
## place comes in around the player. Several spots, one after the other. The scenes _town and _lake
## need a window: without one a place is built in one go and is there before anybody can land.

@export var from := Vector2(647000, 199000)
@export var year: int = 1478
## Flight towards, seconds with Shift or where to stop (Vector2), name, and anything more if it ends over a lake.
@export var legs: Array[Array] = [[Vector2(-1.0, 0.4), 14.0, "hills"]]
## Real seconds: without a window a place is built in one go, on a busy computer that takes over a minute.
@export var limit: float = 420.0

var _failures: int = 0
## The camera was so far from the player at most.
var _farthest: float = 0.0
## The same against the place of the physics, which is up to a step ahead of the picture.
var _farthest_step: float = 0.0
var _errors := ErrorCount.new()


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
	for leg: Array in legs:
		await _leg(leg)
	print("stream ground test: %d failure(s)" % _failures)
	Journey.farewell.quit()


func _leg(leg: Array) -> void:
	var stream: WorldStream = Journey.stream
	var name_of: String = leg[2]
	Flying.toggle(_now())
	var way: Vector2 = leg[0]
	await _press(&"jump", 4.0)
	_now().get_node(^"CameraRig").set("yaw", atan2(-way.x, way.y))
	_now().get_node(^"CameraRig").set("pitch", 0.0)
	Input.action_press(&"run")
	if leg[1] is Vector2:
		await _fly_to(leg[1])
	else:
		await _press(&"move_forward", leg[1])
	Input.action_release(&"run")
	var began: int = Time.get_ticks_msec()
	while stream.state != WorldStream.State.AWAY and stream.state != WorldStream.State.COMING and Time.get_ticks_msec() - began < 40000:
		await get_tree().physics_frame
	_check(stream.is_away() and stream.state != WorldStream.State.LEAVING, "%s: no place around" % name_of)
	var places: int = stream.arrived
	var over_water: bool = leg.size() > 3
	_farthest = 0.0
	_farthest_step = 0.0
	var where: Vector2 = _swiss()
	Input.action_press(&"put_away")
	for i: int in 2:
		await get_tree().physics_frame
	Input.action_release(&"put_away")
	began = Time.get_ticks_msec()
	while _now().other_way != null and Time.get_ticks_msec() - began < 40000:
		await get_tree().process_frame
	_check(_farthest < 12.0, "%s: the camera stays close on the way down, at most %.1f m (%.1f m from where the physics has them)" % [name_of, _farthest, _farthest_step])
	if over_water:
		await _swims(name_of, began, places)
		return
	var landed_at: float = _now().global_position.y - TerrainShape.shared().height_at(_now().global_position.x, _now().global_position.z)
	_check(_now().other_way == null and stream.arrived == places, "%s: stands on simple land after %.1f s, before a place is there" % [name_of, (Time.get_ticks_msec() - began) / 1000.0])
	# At the change the simple trees are gone, a moment before the place counts as there.
	if stream.land.squares != null:
		_ask_free(name_of, where)
	for i: int in 90:
		await get_tree().physics_frame
	var player: Player = _now()
	_check(player.is_on_floor(), "%s: feet on the ground (%s, falls %.1f m/s, slope %.0f degrees)" % [name_of, Moves.Kind.keys()[player.moves.kind], player.velocity.y,
			rad_to_deg(acos(TerrainShape.shared().normal_at(player.global_position.x, player.global_position.z).y))])
	_ask_all(player.global_position)
	# On foot until the place comes in, and some time after it.
	var least: float = INF
	var most: float = -INF
	var walked: float = 0.0
	var jump: float = 0.0
	var before: Vector2 = _swiss()
	var goes_on: int = 0
	Input.action_press(&"move_forward")
	began = Time.get_ticks_msec()
	while goes_on < 180 and Time.get_ticks_msec() - began < 110000:
		await get_tree().physics_frame
		player = _now()
		if player == null:
			continue
		var at: Vector3 = player.global_position
		var over: float = at.y - TerrainShape.shared().height_at(at.x, at.z)
		if player.is_on_floor():
			least = minf(least, over)
			most = maxf(most, over)
		var step: float = _swiss().distance_to(before)
		walked += step
		jump = maxf(jump, step)
		before = _swiss()
		if stream.state == WorldStream.State.HOME:
			goes_on += 1
	Input.action_release(&"move_forward")
	print("      at %s walked %.0f m, over the land %.2f to %.2f m, longest step %.2f m, ground late in %d frames, place %s" % [_swiss().round(), walked, least, most, jump, stream.land.ground.late if is_instance_valid(stream.land.ground) else 0, TerrainShape.place])
	_check(stream.arrived == places + 1 and stream.state == WorldStream.State.HOME, "%s: the place has come in around the player, %.0f s later" % [name_of, (Time.get_ticks_msec() - began) / 1000.0])
	var same: Player = _now()
	for i: int in 180:
		await get_tree().physics_frame
	_check(is_instance_valid(same) and same == _now() and stream.arrived == places + 1, "%s: and it stays the same place" % name_of)
	_check(walked > 5.0 and jump < 15.0, "%s: walks on, not thrown far" % name_of)
	_check(least > -1.0 and most < 3.0 and player.is_on_floor() and landed_at < 8.0, "%s: always on the ground" % name_of)
	_errors_of(name_of)


## Runs after everything else: the camera has moved too.
func _process(_delta: float) -> void:
	var eye: Camera3D = get_viewport().get_camera_3d()
	if eye != null and _now() != null and _now().is_ancestor_of(eye):
		# Against the body as it is drawn: the physics is a step ahead, 20 metres at this speed.
		_farthest = maxf(_farthest, eye.global_position.distance_to(Smooth.place(_now())))
		_farthest_step = maxf(_farthest_step, eye.global_position.distance_to(_now().global_position))


## Away from simple trees and houses?
func _ask_free(name_of: String, where: Vector2) -> void:
	var stream: WorldStream = Journey.stream
	var here := Vector2(_now().global_position.x, _now().global_position.z)
	var tree: float = INF
	for one: Vector2 in stream.land.squares.trees_near(here, 60.0):
		tree = minf(tree, one.distance_to(here))
	var wall: float = INF
	if is_instance_valid(stream.land.wide_towns):
		for house: Transform3D in stream.land.wide_towns.houses_near(here, 60.0):
			wall = minf(wall, StreamTowns.from_wall(house, here))
	_check(tree > 3.0 and wall > 2.0, "%s: in the open, next tree %.0f m, next wall %.0f m, moved %.0f m" % [name_of, tree, wall, _swiss().distance_to(where)])


## Whatever a walker or a wheel asks the land must have an answer here too.
func _ask_all(at: Vector3) -> void:
	var land: TerrainShape = TerrainShape.shared()
	for what: StringName in [&"height_at", &"water_level_at", &"water_depth_at", &"is_wet", &"normal_at", &"trodden_distance", &"building_distance", &"is_paved",
			&"is_still_water", &"current_at", &"bare_at", &"lime_at", &"way_ground", &"has_farm_life", &"outer_forest_at", &"compute_height"]:
		land.call(what, at.x, at.z)
	land.is_free(at.x, at.z, 1.0)
	land.on_ground(Vector2(at.x, at.z))
	land.running_water_near(at)
	land.forest_at(at.x, at.z, at.y)
	land.stony_at(at.y)
	land.growing_height(at.y)
	for what: StringName in [&"bell_position", &"sound_places", &"houses", &"barns", &"air", &"is_town", &"wind_share", &"has_valley_life", &"paths", &"footprints", &"places", &"crossings"]:
		land.call(what)


func _swiss() -> Vector2:
	var at: Vector3 = _now().global_position
	return (TerrainShape.shared() as TrueShape).to_swiss(at.x, at.z)


## Straight there, slower towards the end.
func _fly_to(goal: Vector2) -> void:
	Input.action_press(&"move_forward")
	while _swiss().distance_to(goal) > 25.0:
		var off: Vector2 = goal - _swiss()
		_now().get_node(^"CameraRig").set("yaw", atan2(-off.x, off.y))
		# Not so slow that a place opens below before one is there.
		if off.length() < 700.0:
			Input.action_release(&"run")
			if _now().other_way is Flying:
				(_now().other_way as Flying).speed = clampf(off.length() * 0.5, 55.0, 90.0)
		await get_tree().physics_frame
	Input.action_release(&"move_forward")
	(_now().other_way as Flying).speed = 14.0


func _press(action: StringName, seconds: float) -> void:
	Input.action_press(action)
	await get_tree().create_timer(seconds).timeout
	Input.action_release(action)


## While a place comes in there are two for a moment: the one in play counts.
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


## Down into a lake that is only painted: one swims there at once, and the real water comes in around.
func _swims(name_of: String, began: int, places: int) -> void:
	var stream: WorldStream = Journey.stream
	# In seconds of the game: without a window it stands while a place is built.
	var steps: int = 0
	while not _now().other_way is Swimmer and steps < 600:
		await get_tree().physics_frame
		steps += 1
	var took: float = float(steps) / Engine.physics_ticks_per_second
	_check(_now().other_way is Swimmer and took < 3.0 and stream.arrived == places, "%s: swims after %.1f s, before a place is there" % [name_of, took])
	var from: Vector2 = _swiss()
	await _press(&"move_forward", 2.0)
	_check(_swiss().distance_to(from) > 4.0 and _now().other_way is Swimmer, "%s: swims on, %.1f m" % [name_of, _swiss().distance_to(from)])
	from = _swiss()
	var out: int = 0
	var lowest: float = 0.0
	while stream.is_away() and Time.get_ticks_msec() - began < 90000:
		await get_tree().physics_frame
		out += int(not _now().other_way is Swimmer)
		var water: float = stream.land_now().water_level_at(_now().global_position.x, _now().global_position.z)
		lowest = minf(lowest, _now().global_position.y - water)
	print("      the place is there %.1f s after F" % ((Time.get_ticks_msec() - began) / 1000.0))
	for i: int in 60:
		await get_tree().physics_frame
	_check(not stream.is_away() and _now().other_way is Swimmer and out < 5 and _swiss().distance_to(from) < 3.0, "%s: still swims when the real water is there, %d steps not, moved %.1f m, at most %.1f m deep" % [name_of, out, _swiss().distance_to(from), -lowest])
	_errors_of(name_of)


func _errors_of(name_of: String) -> void:
	var found: Array[String] = _errors.take()
	_check(found.is_empty(), "%s: no errors%s" % [name_of, "" if found.is_empty() else ": %d, first %s" % [found.size(), found[0]]])
