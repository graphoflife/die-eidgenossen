extends Node
## Flies over the land as a player does with F2 and lists every frame over
## 33 ms and every hole in the land. First far and fast, then slower until a
## place comes in below, then on again, at last down to the ground and walks.

## The simple ground, solid and drawn, is the same triangles of 8 m: on a round hill the feet are
## that far below the exact height without being under what one sees, metres (measured: 0.37).
@export var may_sink: float = 0.5
@export var from := Vector2(647000, 199000)
## No modelled place within 4 km of the way: near one, that one is built and no open place (see from_afar_beside_test).
@export var towards := Vector2(631000, 211500)
@export var year: int = 1478
@export var top_speed: float = 100.0
@export var over_ground: float = 110.0
@export var fast_seconds: float = 60.0
## The fast part ends so far before `towards` at the latest, metres: a quick computer would arrive there.
@export var stops_before: float = 6000.0
@export var limit_ms: float = 33.0
@export var pictures: bool = false
@export var limit: float = 270.0

const FOLDER: String = "res://.godot/flight/stream/"

var _failures: int = 0
var _errors := ErrorCount.new()
var _player: Player
var _frames: int = 0
var _long: Array[String] = []
var _longest: float = 0.0
var _last: int = 0
var _own: float = 0.0
var _seconds: float = 0.0
var _holes: int = 0
var _under: int = 0
var _deepest := Vector2(INF, INF)
## On the way down, radians.
@export var looks_up: float = 0.6
## Frames in which one looked through other eyes, or not as far as the place wants.
var _wrong_eye: int = 0
var _way: float = 0.0
var _before := Vector2.INF
var _next_picture: float = 0.0
var _number: int = 0


func _ready() -> void:
	OS.add_logger(_errors)
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -50
	if pictures:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FOLDER))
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
	_player = get_tree().get_first_node_in_group(&"player")
	_puff()
	Journey.stream.is_on = true
	Flying.toggle(_player)
	(_player.other_way as Flying).top_speed = top_speed
	Input.action_press(&"jump")
	await get_tree().create_timer(4.0).timeout
	Input.action_release(&"jump")
	await _fly("far and fast", fast_seconds, true)
	_check(Journey.stream.arrived == 0, "no place opens on the way")
	_errors_of("far and fast")
	await _fly("slower, until a place stands below", 90.0, false, 1)
	_check(Journey.stream.arrived == 1 and Journey.stream.state == WorldStream.State.HOME, "a place stands below (%s)" % TerrainShape.place)
	_errors_of("a place comes in")
	for one: Array in Journey.stream.slow_parts:
		print("      part %s: %.0f ms, own work %.0f" % one)
	# Past the first aim, or a quick computer arrives there and circles.
	towards += towards - from
	await _fly("on again", 25.0, true)
	_check(Journey.stream.is_away(), "on the way again")
	_errors_of("on again")
	Input.action_press(&"put_away")
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release(&"put_away")
	var began: int = Time.get_ticks_msec()
	while (Journey.stream.is_away() or _now().other_way != null) and Time.get_ticks_msec() - began < 90000:
		_look(false)
		# Looking up the eye hangs just over the ground, where finer land would swallow it.
		_player.get_node(^"CameraRig").set("pitch", looks_up)
		await _frame()
	_tell("down to the ground")
	_player = _now()
	_check(not Journey.stream.is_away() and _player.other_way == null, "stands on the ground")
	var shape: TrueShape = TerrainShape.shared()
	var before: Player = _player
	for i: int in 60:
		await get_tree().physics_frame
	# Once down, the place must not change again under one's feet.
	_check(is_instance_valid(before) and before == _now(), "it stays the same place")
	_player = _now()
	shape = TerrainShape.shared()
	var at: Vector3 = _player.global_position
	# In steps of the game: one long picture would swallow a timer. A trunk may stand in one way, not in all.
	for way: StringName in [&"move_forward", &"move_left", &"move_back", &"move_right"]:
		Input.action_press(way)
		for i: int in 60:
			await get_tree().physics_frame
		Input.action_release(way)
		if _player.global_position.distance_to(at) > 0.5:
			break
		print("      something stands in the way (%s), wall %s" % [way, _player.is_on_wall()])
	var over: float = _player.global_position.y - shape.height_at(_player.global_position.x, _player.global_position.z)
	_check(_player.global_position.distance_to(at) > 0.5 and over > -1.0, "and walks: %.1f m, %.2f m over the land, %s" % [_player.global_position.distance_to(at), over, Moves.Kind.keys()[_player.moves.kind]])
	_errors_of("at the end")
	print("      memory %.0f MB, video %.0f MB" % [OS.get_static_memory_usage() / 1048576.0, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
	print("stream test: %d failure(s)" % _failures)
	Journey.farewell.quit(_failures)


## Dust that ends by itself while the old place is cleared away: the rest must go all the same.
func _puff() -> void:
	var busy := Busy.new()
	busy.puff = Node3D.new()
	_player.get_parent().add_child(busy)
	_player.get_parent().add_child(busy.puff)


## By the clock, not by game time: with --fixed-fps the game may run faster.
func _watch() -> void:
	while Time.get_ticks_msec() < limit * 1000.0:
		await get_tree().process_frame
	print("FAIL  in time, state %d %s" % [Journey.stream.state, Journey.stream.doing])
	Journey.farewell.quit(1)


func _now() -> Player:
	return get_tree().get_first_node_in_group(&"player")


## places: ends early when so many have come in.
func _fly(what: String, seconds: float, fast: bool, places: int = 1000) -> void:
	_seconds = 0.0
	Input.action_press(&"move_forward")
	if fast:
		Input.action_press(&"run")
	else:
		Input.action_release(&"run")
	while _seconds < seconds and Journey.stream.arrived < places and not (fast and Journey.stream.arrived == 0 and _before.distance_to(towards) < stops_before):
		_look(true)
		await _frame()
	_tell(what)


## The camera looks where the way goes and keeps the height over the land.
func _look(steers: bool) -> void:
	_player = _now()
	var shape: TrueShape = TerrainShape.shared() as TrueShape
	if _player == null or shape == null:
		return
	if _player.other_way is Flying:
		(_player.other_way as Flying).top_speed = top_speed
	var at: Vector3 = _player.global_position
	var here: Vector2 = shape.to_swiss(at.x, at.z)
	var eye: Camera3D = get_viewport().get_camera_3d()
	_wrong_eye += int(eye == null or not _player.is_ancestor_of(eye) and not Journey.stream._player.is_ancestor_of(eye) or eye.far < shape.view_distance())
	if _before != Vector2.INF:
		_way += here.distance_to(_before)
		if here.distance_to(_before) > 60.0:
			_long.append("JUMP of %.0f m, %s" % [here.distance_to(_before), Journey.stream.doing])
	_before = here
	# Feet and eyes against the land that is there to see: during the change the numbers of the next one hold already.
	var who: Player = Journey.stream._player if Journey.stream.is_away() else _player
	var land: TrueShape = Journey.stream.land_now()
	var feet: float = who.global_position.y - _seen_at(land, who.global_position)
	var eyes: float = eye.global_position.y - _seen_at(land, eye.global_position) if eye != null else 0.0
	_deepest = Vector2(minf(_deepest.x, feet), minf(_deepest.y, eyes))
	var is_under: bool = feet < -may_sink or eyes < 0.0 and _ground_above(eye)
	_under += int(is_under)
	if is_under and _under % 20 == 1:
		print("      under: %s/%s, feet %.2f and eyes %.2f m over the land that is seen, waited for %.2f" % [WorldStream.State.keys()[Journey.stream.state], Journey.stream.doing, feet, eyes, who.global_position.y - ((land as StreamShape).compute_height(who.global_position.x, who.global_position.z, true) if land is StreamShape else 0.0)])
	if steers:
		var rig: Node3D = _player.get_node(^"CameraRig")
		var way: Vector2 = towards - here
		rig.set("yaw", atan2(-way.x, way.y))
		var soon: Vector3 = at + _player.velocity * 2.0
		rig.set("pitch", clampf((maxf(shape.compute_height(soon.x, soon.z), shape.compute_height(at.x, at.z)) + over_ground - at.y) / 250.0, -0.6, 0.6))
	var squares: StreamSquares = Journey.stream.land.squares
	if Journey.stream.state == WorldStream.State.AWAY and squares != null and squares.holes() > 0:
		_holes += 1
		if _holes % 200 == 1:
			print("      hole: %d squares missing, %d planned, %d ready, %d there" % [squares.holes(), squares._tasks.size(), squares._done.size(), squares.count()])


## The simple land is drawn as triangles: what is seen, not the curve between their corners.
func _seen_at(land: TrueShape, at: Vector3) -> float:
	return (land as StreamShape).drawn_at(at.x, at.z) if land is StreamShape else land.height_at(at.x, at.z)


func _frame() -> void:
	if pictures:
		await RenderingServer.frame_post_draw
	else:
		await get_tree().process_frame
	var now: int = Time.get_ticks_usec()
	var ms: float = (now - _last) / 1000.0
	if _last > 0:
		_frames += 1
		_seconds += ms / 1000.0
		_longest = maxf(_longest, ms)
		if ms > limit_ms:
			_long.append("%4.0f ms, own work %.0f, %s%s" % [ms, Ahead.own_ms() - _own, Journey.stream.doing, "/" + Journey.stream.next.loader.doing if Journey.stream.next != null else ""])
	_last = now
	_own = Ahead.own_ms()
	if pictures and _seconds >= _next_picture:
		_next_picture = _seconds + 4.0
		get_viewport().get_texture().get_image().save_jpg(FOLDER + "%03d.jpg" % _number, 0.85)
		_number += 1
		_last = 0


func _tell(what: String) -> void:
	print("PART  %s: %.1f km in %.0f s, %d frames, %d over %.0f ms, longest %.0f ms, frames with holes %d, under the ground %d" % [what, _way / 1000.0, _seconds, _frames, _long.size(), limit_ms, _longest, _holes, _under])
	_long.sort()
	_long.reverse()
	for line: String in _long.slice(0, 14):
		print("      " + line)
	_check(_under == 0, "%s: never under the ground (feet %.2f, eyes %.2f m over it at least)" % [what, _deepest.x, _deepest.y])
	_deepest = Vector2(INF, INF)
	_check(_wrong_eye == 0, "%s: always the right camera, and it sees far (%d frames not)" % [what, _wrong_eye])
	_check(not _long.any(func(line: String) -> bool: return line.begins_with("JUMP")), "%s: no jump" % what)
	_long.clear()
	_frames = 0
	_longest = 0.0
	_holes = 0
	_under = 0
	_wrong_eye = 0
	_way = 0.0
	_seconds = 0.0
	_next_picture = 0.0


func _errors_of(what: String) -> void:
	var found: Array[String] = _errors.take()
	_check(found.is_empty(), "%s: no errors%s" % [what, "" if found.is_empty() else ": %d, first %s" % [found.size(), found[0]]])


func _check(good: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if good else "FAIL", what])
	_failures += 0 if good else 1


## The simple ground is made of triangles of 8 m and lies up to half a metre beside the exact height.
## So whether the eyes are really under the ground that is seen is asked of the ground itself.
func _ground_above(eye: Camera3D) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(eye.global_position, eye.global_position + Vector3.UP * 3.0)
	ray.hit_back_faces = true
	ray.exclude = [_player.get_rid()]
	var hit: Dictionary = eye.get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		print("      above the eyes: %s, %.2f m" % [hit.collider.name, hit.position.y - eye.global_position.y])
	return not hit.is_empty()


## Holds up the clearing for some pictures; meanwhile the puff behind it ends.
class Busy extends Node3D:
	var puff: Node3D
	var _asked: int = 0

	func is_idle() -> bool:
		_asked += 1
		if _asked == 1:
			puff.queue_free()
		return _asked > 5
