extends Node
## Flies over the land as a player does with F2 and lists every frame over
## 33 ms and every hole in the land. First far and fast, then slower until a
## place comes in below, then on again, at last down to the ground and walks.

@export var from := Vector2(647000, 199000)
@export var towards := Vector2(664500, 210500)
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
		await _frame()
	_tell("down to the ground")
	_player = _now()
	_check(not Journey.stream.is_away() and _player.other_way == null, "stands on the ground")
	var shape: TrueShape = TerrainShape.shared()
	var at: Vector3 = _player.global_position
	for i: int in 60:
		await get_tree().physics_frame
	Input.action_press(&"move_forward")
	await get_tree().create_timer(1.0).timeout
	Input.action_release(&"move_forward")
	_check(_player.global_position.distance_to(at) > 0.5 and _player.global_position.y > shape.height_at(_player.global_position.x, _player.global_position.z) - 1.0, "and walks")
	_errors_of("at the end")
	print("      memory %.0f MB, video %.0f MB" % [OS.get_static_memory_usage() / 1048576.0, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
	print("stream test: %d failure(s)" % _failures)
	get_tree().quit(_failures)


## By the clock, not by game time: with --fixed-fps the game may run faster.
func _watch() -> void:
	while Time.get_ticks_msec() < limit * 1000.0:
		await get_tree().process_frame
	print("FAIL  in time, state %d %s" % [Journey.stream.state, Journey.stream.doing])
	get_tree().quit(1)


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
	var over: float = at.y - shape.height_at(at.x, at.z)
	_under += 1 if over < 0.0 else 0
	if steers:
		var rig: Node3D = _player.get_node(^"CameraRig")
		var way: Vector2 = towards - here
		rig.set("yaw", atan2(-way.x, way.y))
		var soon: Vector3 = at + _player.velocity * 2.0
		rig.set("pitch", clampf((maxf(shape.compute_height(soon.x, soon.z), shape.compute_height(at.x, at.z)) + over_ground - at.y) / 250.0, -0.6, 0.6))
	var squares: StreamSquares = Journey.stream._squares
	if Journey.stream.state == WorldStream.State.AWAY and squares != null and squares.holes() > 0:
		_holes += 1
		if _holes % 200 == 1:
			print("      hole: %d squares missing, %d planned, %d ready, %d there" % [squares.holes(), squares._tasks.size(), squares._done.size(), squares.count()])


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
			_long.append("%4.0f ms, own work %.0f, %s%s" % [ms, Ahead.own_ms() - _own, Journey.stream.doing, "/" + Journey.stream._loader.doing if is_instance_valid(Journey.stream._loader) else ""])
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
	_check(_under == 0, "%s: never under the ground" % what)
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
