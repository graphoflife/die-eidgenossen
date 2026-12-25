extends Node
## Travels like a player and looks at it: pictures in a row (.godot/flight/), the
## frame times of each stage and what loading took. Runs in a real window.

@export var from: StringName = &"entlebuch_1478"
@export var ways: Array[StringName] = [&"lucerne_1478"]
@export var hour: float = 9.0
## No ways: only a picture of the place opened directly, for who comes from there.
@export var as_if_from: StringName = &""
@export var weather: StringName = &"clear"
@export var season: StringName = &"spring"
## Pictures cost time; off for measuring.
@export var pictures: bool = true
@export var limit: float = 135.0

const FOLDER: String = "res://.godot/flight/"
## stage and share of its way at which a picture is taken.
const MOMENTS: Array = [[0, 0.8], [1, 0.25], [1, 0.40], [1, 0.50], [1, 0.555], [1, 0.60], [1, 0.64], [1, 0.70], [1, 0.85], [2, 0.05], [2, 0.33], [2, 0.70], [2, 1.0], [3, 0.25], [3, 0.34], [3, 0.38], [3, 0.42], [3, 0.48], [3, 0.56], [3, 0.66], [3, 0.76], [3, 0.95]]

var _frames := PackedFloat32Array()
var _last: int = 0
var _stage: int = 0
var _own: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FOLDER))
	_limit()
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	WorldTime.use(1478)
	Season.use(season)
	DayClock.set_hours(hour)
	Weather.jump_to(weather)
	Journey.came_from = as_if_from
	get_tree().change_scene_to_file(Journey.scene_of(from))
	await get_tree().create_timer(3.0).timeout
	if ways.is_empty():
		get_viewport().get_texture().get_image().save_jpg(FOLDER + "direct.jpg", 0.88)
	for i: int in ways.size():
		await _go(i, ways[i])
	get_tree().quit()


func _go(turn: int, to: StringName) -> void:
	print("FLIGHT to %s after %.0f s, memory before %d MB, video %d MB" % [to, Time.get_ticks_msec() / 1000.0, OS.get_static_memory_usage() / 1048576.0, _video()])
	var began: int = Time.get_ticks_msec()
	Journey.travel(to)
	await get_tree().process_frame
	var flight: Flight = Journey.flight
	if flight == null:
		print("  no flight")
		return
	# The flight is gone at the end, these stay.
	var took: Dictionary = flight.loader.took
	var slow: Array[Array] = flight.loader.slow_parts
	_frames.clear()
	_last = 0
	_stage = 0
	var next: int = 0
	var most: float = 0.0
	while Journey.is_busy():
		if DisplayServer.get_name() == "headless":
			await get_tree().process_frame
		else:
			await RenderingServer.frame_post_draw
		if not is_instance_valid(flight) or flight.is_queued_for_deletion():
			break
		if flight.stage != _stage:
			_tell("stage %d" % _stage)
			_stage = flight.stage
		var now: int = Time.get_ticks_usec()
		if _last > 0:
			_frames.append((now - _last) / 1000.0)
			if _frames[-1] > 200.0:
				print("    %d ms (own work %d): %s, share %.2f, last built %s" % [_frames[-1], Ahead.own_ms() - _own, flight.loader.doing, flight.loader.share, Ahead.times[-1] if not Ahead.times.is_empty() else []])
		_last = now
		_own = Ahead.own_ms()
		most = maxf(most, _video())
		var shares: Array[float] = [flight._seconds / flight.walk_seconds, flight._lift, flight._grown, flight._sunk]
		while pictures and next < MOMENTS.size() and (flight.stage > MOMENTS[next][0] or flight.stage == MOMENTS[next][0] and shares[flight.stage] >= MOMENTS[next][1]):
			get_viewport().get_texture().get_image().save_jpg(FOLDER + "%d_%02d.jpg" % [turn, next], 0.88)
			_last = 0
			next += 1
	_tell("stage %d" % _stage)
	print("  %.1f s in all, steps %s" % [(Time.get_ticks_msec() - began) / 1000.0, took])
	print("  slow parts: %s" % [slow.filter(func(part: Array) -> bool: return part[1] > 30.0)])
	var parts: Array[Array] = Ahead.times.duplicate()
	parts.sort_custom(func(a: Array, b: Array) -> bool: return a[2] > b[2])
	print("  built ahead [name, ms, own work]: %s" % [parts.slice(0, 16).map(func(part: Array) -> String: return "%s %d %d" % part)])
	print("  place now %s, hour %s, video at most %d MB" % [TerrainShape.place, DayClock.as_text(), most])
	await get_tree().create_timer(1.0).timeout
	if pictures:
		get_viewport().get_texture().get_image().save_jpg(FOLDER + "%d_%02d.jpg" % [turn, MOMENTS.size()], 0.88)
	var player: Node3D = get_tree().get_first_node_in_group(&"player")
	print("  player at %s, ground %.2f, led %s, places in the tree: %s" % [player.global_position, TerrainShape.shared().height_at(player.global_position.x, player.global_position.z), player.led, get_tree().root.get_children().map(func(node: Node) -> String: return node.name)])


## Never in the way of others for long.
func _limit() -> void:
	await get_tree().create_timer(limit).timeout
	print("TIME IS UP")
	get_tree().quit()


func _video() -> float:
	return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0


func _tell(called: String) -> void:
	var sorted: PackedFloat32Array = _frames.duplicate()
	sorted.sort()
	sorted.reverse()
	var sum: float = 0.0
	var long: int = 0
	for one: float in sorted:
		sum += one
		long += 1 if one > 50.0 else 0
	print("  %s: %d frames, %.1f s, mean %.1f ms, %d over 50 ms, longest %s" % [called, sorted.size(), sum / 1000.0, sum / maxi(sorted.size(), 1), long, Array(sorted.slice(0, 6)).map(func(it: float) -> int: return roundi(it))])
	_frames.clear()
