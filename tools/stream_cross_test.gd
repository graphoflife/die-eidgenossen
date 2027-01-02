extends Node
## Crosses the whole country as with F2 and Shift: a few seconds in many corners,
## with a leap from one to the next, so that it takes a minute. Begins at a place
## with a small square of its own. Is there land, wood, water and town
## everywhere, does zero come along, does the end of the country hold, does
## memory stay, does a journey begin while no place stands?

@export var start: StringName = &"aletsch_2025"
@export var year: int = 2025
@export var season: StringName = &"summer"
@export var hour: float = 12.0
@export var speed: float = 300.0
@export var seconds_each: float = 3.0
## Leaps from corner to corner; else the whole way is flown without a break (over ten minutes, for memory).
@export var leaps: bool = true
@export var over_ground: float = 160.0
## Main thread per frame for the stream itself, milliseconds; on a busy computer single frames take longer.
@export var most_ms: float = 3.0
@export var limit: float = 280.0
@export var pictures: String = ""
## At the end a journey begins while no place stands.
@export var travels: bool = false
## Swiss coordinates, in this order; the flight goes from each towards the next.
@export var corners: Array[Vector2] = [Vector2(783000, 152000), Vector2(760000, 190000), Vector2(747000, 240000), Vector2(700000, 262000), Vector2(612000, 262000), Vector2(560000, 210000), Vector2(505000, 120000), Vector2(545000, 134000), Vector2(620000, 95000), Vector2(715000, 80000), Vector2(650000, 180000)]

var _failures: int = 0
var _errors := ErrorCount.new()
var _player: Player
var _stream: WorldStream
var _spent := PackedFloat32Array()
var _frames := PackedFloat32Array()
var _holes: int = 0
var _under: int = 0


func _ready() -> void:
	OS.add_logger(_errors)
	Options.for_tools = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 50
	_watch()
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	WorldTime.use(year)
	Season.use(season)
	DayClock.set_hours(hour)
	DayClock.running = false
	Weather.auto_change = false
	Weather.jump_to(&"clear")
	if start == &"open":
		OpenShape.choose(corners[0])
	get_tree().change_scene_to_file(Journey.scene_of(start))
	await get_tree().create_timer(2.0).timeout
	_errors.take()
	_player = get_tree().get_first_node_in_group(&"player")
	_stream = Journey.stream
	_stream.is_on = true
	_stream.work.is_on = true
	Flying.toggle(_player)
	(_player.other_way as Flying).top_after = 1.6
	(_player.other_way as Flying).top_speed = speed
	var home: String = TerrainShape.place
	Input.action_press(&"jump")
	await get_tree().create_timer(1.5).timeout
	Input.action_release(&"jump")
	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	while _stream.state != WorldStream.State.AWAY:
		_steer(corners[1])
		await _frame()
	# Between two places one stands in none: that is called open. No other one has come in.
	_check(TerrainShape.place == &"open" and _stream.arrived == 0 and get_tree().current_scene != null, "out of %s without another place" % home)
	_check(_stream.land.far_land.fits_everywhere(), "the land is seen at every height")
	_errors_of("leaving")
	var before: float = OS.get_static_memory_usage() / 1048576.0
	if not leaps:
		await _fly_through()
	for i: int in (corners.size() - 1 if leaps else 0):
		await _corner(i)
		if i == 0:
			before = OS.get_static_memory_usage() / 1048576.0
	var now: float = OS.get_static_memory_usage() / 1048576.0
	_check(now - before < 150.0, "memory %.0f MB after the first corner, %.0f MB after the last" % [before, now])
	_check(_stream.land.moved_zero >= int(corners.size() * 0.5), "zero came along %d times" % _stream.land.moved_zero)
	await _end()
	print("      longest %.1f ms: %s" % [_stream.work.longest_ms, _stream.work.longest_parts])
	_spent.sort()
	_frames.sort()
	# Without a window one core does everything, see Ahead.add(): then the number says nothing.
	_check(not Ahead.side_by_side or _spent[int(_spent.size() * 0.995)] <= most_ms, "own work of the stream: usual %.2f ms, 99.5 %% below %.2f ms, longest %.1f ms" % [_spent[_spent.size() / 2.0], _spent[int(_spent.size() * 0.995)], _spent[-1]])
	print("      whole frames: usual %.0f ms, 99 %% below %.0f ms, longest %.0f ms" % [_frames[_frames.size() / 2.0], _frames[int(_frames.size() * 0.99)], _frames[-1]])
	if travels:
		await _travel()
	print("stream cross test: %d failure(s)" % _failures)
	Journey.farewell.quit(_failures)


func _watch() -> void:
	while Time.get_ticks_msec() < limit * 1000.0:
		await get_tree().process_frame
	print("FAIL  in time, state %d %s" % [Journey.stream.state, Journey.stream.doing])
	Journey.farewell.quit(1)


func _corner(i: int) -> void:
	var shape := TerrainShape.shared() as TrueShape
	var at: Vector2 = shape.from_swiss(corners[i])
	_holes = 0
	_under = 0
	_leap(Vector3(at.x, shape.height_at(at.x, at.y) + over_ground, at.y))
	var began: int = Time.get_ticks_msec()
	# The leap itself costs what no flight does.
	for frame: int in 3:
		await _frame()
	_stream.work.longest_ms = 0.0
	_last = 0
	while not _stream.land.squares.is_complete() or _stream.land.wide_towns.count() == 0:
		_steer(corners[i + 1])
		await _frame()
	var filled: float = (Time.get_ticks_msec() - began) / 1000.0
	_holes = 0
	began = Time.get_ticks_msec()
	while Time.get_ticks_msec() - began < seconds_each * 1000.0:
		_steer(corners[i + 1])
		await _frame()
		_holes += int(_stream.land.squares.holes() > 0)
	shape = TerrainShape.shared()
	var point: Vector3 = _player.global_position
	var here: Vector2 = shape.to_swiss(point.x, point.z)
	_check(_holes == 0 and _under == 0 and _stream.state == WorldStream.State.AWAY and point.length() < _stream.zero_after * 1.6 and _stream.land.wide_towns.houses() > 0 and _stream.land.wide_towns.empty_towns().is_empty(),
			"corner %d (%.0f, %.0f): %.0f m/s, land filled after %.1f s, %d towns with %d houses (empty: %s), frames with holes %d, under the ground %d" % [i, here.x / 1000.0, here.y / 1000.0, _player.velocity.length(), filled, _stream.land.wide_towns.count(), _stream.land.wide_towns.houses(), _stream.land.wide_towns.empty_towns(), _holes, _under])
	_errors_of("corner %d" % i)
	print("      longest %.1f ms: %s" % [_stream.work.longest_ms, _stream.work.longest_parts])
	_stream.work.longest_ms = 0.0
	if pictures != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/%s_%02d.jpg" % [pictures, season, i], 0.9)


## From the first corner to the last without a break.
func _fly_through() -> void:
	var shape := TerrainShape.shared() as TrueShape
	var at: Vector2 = shape.from_swiss(corners[0])
	_leap(Vector3(at.x, shape.height_at(at.x, at.y) + over_ground, at.y))
	# The squares only know after a frame where one is now.
	for frame: int in 3:
		_steer(corners[1])
		await _frame()
	while not _stream.land.squares.is_complete():
		_steer(corners[1])
		await _frame()
	_last = 0
	# Only the flight itself counts, not the leap to its beginning.
	_spent.clear()
	_frames.clear()
	_stream.work.longest_ms = 0.0
	var began: int = Time.get_ticks_msec()
	for i: int in range(1, corners.size()):
		_holes = 0
		_under = 0
		var frames: int = 0
		var furthest: float = 0.0
		var was: Vector3 = _player.global_position
		while true:
			shape = TerrainShape.shared()
			var here: Vector2 = shape.to_swiss(_player.global_position.x, _player.global_position.z)
			if here.distance_to(corners[i]) < speed * 3.0:
				break
			_steer(corners[i])
			var zeros: int = _stream.land.moved_zero
			was = _player.global_position
			var steps: int = Engine.get_physics_frames()
			await _frame()
			steps = Engine.get_physics_frames() - steps
			frames += 1
			if _stream.land.squares.holes() > 0:
				_holes += 1
				if _holes % 20 == 1:
					print("      %.1f s: %d squares of woods missing, the nearest %.0f m away, %d being planned" % [(Time.get_ticks_msec() - began) / 1000.0, _stream.land.squares.holes(), _stream.land.squares.nearest_hole(), _stream.land.squares._tasks.size()])
			if _stream.land.moved_zero == zeros:
				furthest = maxf(furthest, _player.global_position.distance_to(was) - speed * steps / Engine.physics_ticks_per_second)
		_check(_holes == 0 and _under == 0 and furthest < 2.0 and _stream.state == WorldStream.State.AWAY and _stream.land.wide_towns.empty_towns().is_empty(),
				"%4.0f s, way %d done: %d frames, with holes %d, under the ground %d, greatest jump %.1f m, %d houses, memory %.0f MB" % [(Time.get_ticks_msec() - began) / 1000.0, i, frames, _holes, _under, furthest, _stream.land.wide_towns.houses(), OS.get_static_memory_usage() / 1048576.0])
		_errors_of("way %d" % i)


func _leap(to: Vector3) -> void:
	var rig: Node3D = _player.get_node(^"CameraRig")
	_player.global_position = to
	rig.call(&"snap")


func _steer(towards: Vector2) -> void:
	var shape := TerrainShape.shared() as TrueShape
	var at: Vector3 = _player.global_position
	var way: Vector2 = towards - shape.to_swiss(at.x, at.z)
	var rig: Node3D = _player.get_node(^"CameraRig")
	rig.set("yaw", atan2(-way.x, way.y))
	var soon: Vector3 = at + _player.velocity * 1.5
	rig.set("pitch", clampf((maxf(shape.compute_height(soon.x, soon.z), shape.compute_height(at.x, at.z)) + over_ground - at.y) / 300.0, -0.6, 0.7))
	_under += int(at.y < shape.height_at(at.x, at.z))


## The end of all heights: held softly, no reload.
func _end() -> void:
	var shape := TerrainShape.shared() as TrueShape
	var west: Vector2 = shape.from_swiss(Vector2(AlpsLand.area().position.x + 6500.0, 25000))
	_leap(Vector3(west.x, 900.0, west.y))
	var least: float = INF
	# Twelve seconds of the game, not of the clock: a busy computer flies slower.
	var began: int = Engine.get_physics_frames()
	while Engine.get_physics_frames() - began < 12 * Engine.physics_ticks_per_second:
		_steer(Vector2(150000, 25000))
		await _frame()
		shape = TerrainShape.shared()
		least = minf(least, shape.to_swiss(_player.global_position.x, _player.global_position.z).x)
	var last: float = AlpsLand.area().position.x
	_check(least > last and least < last + 3500.0 and _stream.state == WorldStream.State.AWAY, "the end of the Alps holds, %.1f km before the last height" % ((least - last) / 1000.0))
	if pictures != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/%s_end.jpg" % [pictures, season], 0.9)
	_errors_of("the end")


func _travel() -> void:
	Input.action_release(&"move_forward")
	Input.action_release(&"run")
	Journey.visit(Vector2(660000, 197000))
	await get_tree().process_frame
	while Journey.is_busy():
		await get_tree().process_frame
	await get_tree().create_timer(0.5).timeout
	_check(Journey.last_way == &"flight" and not _stream.is_away() and TerrainShape.between == null, "a journey begins without a place and arrives (%s, %s)" % [Journey.last_way, TerrainShape.place])
	_errors_of("journey")


var _last: int = 0


func _frame() -> void:
	await get_tree().process_frame
	var now: int = Time.get_ticks_usec()
	if _last > 0:
		_frames.append((now - _last) / 1000.0)
		_spent.append(_stream.work.last_ms)
	_last = now


func _errors_of(what: String) -> void:
	var found: Array[String] = _errors.take()
	_check(found.is_empty(), "%s: no errors%s" % [what, "" if found.is_empty() else ": %d, first %s" % [found.size(), found[0]]])


func _check(good: bool, what: String) -> void:
	_failures += int(not good)
	print("%s  %s" % ["ok  " if good else "FAIL", what])
