extends Node
## Open tools/stream_jet_test.tscn and press F6. The jet crosses the country in one flight, low over the land:
## Lauberhorn, Matterhorn, Lucerne, Säntis, a quarter of an hour. Is the land always there, does no place open, does
## nothing jump, how long do pictures take? Without a window everything but the length of the pictures counts.

@export var start: StringName = &"lauberhorn_2026"
@export var year: int = 2026
@export var season: StringName = &"summer"
@export var hour: float = 11.0
## With the afterburner all the way.
@export var burns: bool = true
@export var over_ground: float = 100.0
## Swiss coordinates.
@export var names: Array[String] = ["Lauberhorn", "Matterhorn", "Lucerne", "Säntis"]
@export var stops: Array[Vector2] = [Vector2(638000, 159700), Vector2(617100, 91700), Vector2(666000, 211500), Vector2(744200, 234900)]
@export var limit: float = 1700.0
## A folder for pictures, one every so many seconds.
@export var pictures: String = ""
@export var picture_each: float = 12.0
## Tells every picture in which the stream itself works longer than this, milliseconds.
@export var tells_from: float = 20.0

var _failures: int = 0
var _errors := ErrorCount.new()
var _player: Player
var _jet: Jet
var _stream: WorldStream
var _frames := PackedFloat32Array()
var _last: int = 0
var _saved: float = 0.0
var _saves: int = 0
var _longest: float = 0.0


func _ready() -> void:
	OS.add_logger(_errors)
	Options.for_tools = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 50
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	WorldTime.use(year)
	Season.use(season)
	DayClock.set_hours(hour)
	DayClock.running = false
	Weather.auto_change = false
	Weather.jump_to(&"clear")
	_watch()
	get_tree().change_scene_to_file(Journey.scene_of(start))
	await get_tree().create_timer(3.0).timeout
	_errors.take()
	_player = get_tree().get_first_node_in_group(&"player")
	_stream = Journey.stream
	_stream.is_on = true
	_stream.work.is_on = true
	_take_off()
	for i: int in range(1, stops.size()):
		await _fly_to(i)
	_frames.sort()
	var long: int = 0
	for one: float in _frames:
		long += int(one > 33.4)
	print("      pictures: usual %.1f ms, 99 of 100 below %.1f, longest %.0f; %d of %d above 33 ms" % [_frames[_frames.size() >> 1], _frames[int(_frames.size() * 0.99)], _frames[-1], long, _frames.size()])
	print("      longest own work of the stream %.1f ms" % _longest)
	print("stream jet test: %d failure(s)" % _failures)
	Journey.farewell.quit(1 if _failures > 0 else 0)


func _watch() -> void:
	while Time.get_ticks_msec() < limit * 1000.0:
		await get_tree().process_frame
	print("FAIL  in time, state %d %s" % [Journey.stream.state, Journey.stream.doing])
	Journey.farewell.quit(1)


## In the air over the first place, as after a start.
func _take_off() -> void:
	_jet = Jet.new()
	_jet.kind = Aeroplane.Kind.EASY
	OwnJet.of(_player).take(_jet)
	_player.get_parent().add_child(_jet)
	var shape := TerrainShape.shared() as TrueShape
	var at: Vector3 = _player.global_position
	var way: Vector2 = stops[1] - shape.to_swiss(at.x, at.z)
	_jet.put_at(Vector3(at.x, shape.height_at(at.x, at.z) + 160.0, at.z), atan2(-way.x, way.y))
	_jet.flying = true
	_jet.pace = 200.0
	_player.go_by(_jet.taken_by())


func _fly_to(i: int) -> void:
	var holes: int = 0
	var nearest: float = INF
	var frames: int = 0
	var lowest: float = INF
	var overs: Array[float] = []
	var jump: float = 0.0
	var opened: int = _stream.arrived
	var began: int = Engine.get_physics_frames()
	while true:
		var shape := TerrainShape.shared() as TrueShape
		var at: Vector3 = _jet.global_position
		var way: Vector2 = stops[i] - shape.to_swiss(at.x, at.z)
		if way.length() < 1500.0:
			break
		_steer(atan2(-way.x, way.y), at, shape)
		var zeros: int = _stream.land.moved_zero
		var steps: int = Engine.get_physics_frames()
		await _frame()
		steps = Engine.get_physics_frames() - steps
		frames += 1
		if _stream.work.longest_ms > tells_from:
			# What takes long, where: the same place again and again, or only a busy computer?
			print("      %.0f ms of own work at %s: %s" % [_stream.work.longest_ms, shape.to_swiss(at.x, at.z).round(), _stream.work.longest_parts])
		_longest = maxf(_longest, _stream.work.longest_ms)
		_stream.work.longest_ms = 0.0
		if _stream.land.moved_zero == zeros:
			jump = maxf(jump, _jet.global_position.distance_to(at) - _jet.fastest * 1.05 * steps / Engine.physics_ticks_per_second)
		var over: float = _jet.above()
		lowest = minf(lowest, over)
		overs.append(over)
		if _stream.state == WorldStream.State.AWAY and _stream.land.squares.holes() > 0:
			holes += 1
			nearest = minf(nearest, _stream.land.squares.nearest_hole())
	overs.sort()
	_check("%s to %s" % [names[i - 1], names[i]], holes == 0 and lowest > 5.0 and jump < 3.0 and _stream.arrived == opened,
			"%.0f s, %d pictures, woods missing in %d (nearest %.0f m), over the land lowest %.0f, usual %.0f m, greatest jump %.1f m, places opened %d, ground late %d, memory %.0f MB" % [
			float(Engine.get_physics_frames() - began) / Engine.physics_ticks_per_second, frames, holes, nearest, lowest, overs[overs.size() >> 1], maxf(jump, 0.0), _stream.arrived - opened, _stream.land.ground.late if is_instance_valid(_stream.land.ground) else 0,
			OS.get_static_memory_usage() / 1048576.0])
	var said: Array = _errors.take()
	_check("no errors on the way", said.is_empty(), str(said.slice(0, 3)))


## As a player does it: the stick to the side one wants, a little down when high, up when low.
func _steer(yaw: float, at: Vector3, shape: TrueShape) -> void:
	var off: float = angle_difference(_jet.heading(), yaw)
	_hold(&"move_left", clampf(off * 2.0, 0.0, 1.0))
	_hold(&"move_right", clampf(-off * 2.0, 0.0, 1.0))
	var over: float = at.y - shape.height_at(at.x, at.z) - over_ground
	_hold(&"move_forward", clampf(over / 250.0, 0.0, 0.8))
	_hold(&"move_back", clampf(-over / 80.0, 0.0, 0.6))
	_hold(&"run", 1.0 if burns else 0.0)


func _hold(key: StringName, much: float) -> void:
	if much > 0.02:
		Input.action_press(key, much)
	else:
		Input.action_release(key)


func _frame() -> void:
	await get_tree().process_frame
	var now: int = Time.get_ticks_usec()
	if _last > 0:
		_frames.append((now - _last) / 1000.0)
	_last = now
	_saved += get_process_delta_time()
	if pictures != "" and _saved > picture_each:
		_saved = 0.0
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/jet_%03d.jpg" % [pictures, _saves], 0.9)
		_saves += 1
		_last = 0


func _check(what: String, good: bool, says: String) -> void:
	_failures += int(not good)
	print("%s  %s  %s" % ["ok  " if good else "FAIL", what, says])
