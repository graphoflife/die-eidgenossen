extends Node
## The heaviest pictures for the graphics chip on the way from the title into a place, with the
## passes that took longest. A chip that needs seconds for one picture is stopped by the system
## and the game ends. Start with --gpu-profile, else only the main picture is measured and not the
## maps and shadows that are drawn before it. Whoever else draws at the same time makes every number larger.

@export var to: StringName = &"lucerne_1478"
@export var year: int = 1478
## Watched so long after arriving, seconds.
@export var watch_seconds: float = 6.0
@export var show_heaviest: int = 14

## [milliseconds of the chip, seconds since leaving, what the loader does, the longest passes]
var _pictures: Array[Array] = []
var _all := PackedFloat32Array()
var _device: RenderingDevice
var _seen: int = -1
var _began: int = 0
## End of the last picture on the chip's clock, and [ms, seconds, doing] between two pictures.
var _last_end: int = 0
var _between: Array[Array] = []
var _missed: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Options.for_tools = true
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	_device = RenderingServer.get_rendering_device()
	RenderingServer.viewport_set_measure_render_time(get_tree().root.get_viewport_rid(), true)
	get_tree().change_scene_to_file(Journey.TITLE_SCENE)
	for i: int in 3:
		await get_tree().process_frame
	while not (get_tree().current_scene.get(&"stage") as TitleStage).is_ready_now():
		await get_tree().process_frame
	_began = Time.get_ticks_msec()
	await Journey.travel(to, year)
	print("arrived after %.1f s" % ((Time.get_ticks_msec() - _began) / 1000.0))
	await get_tree().create_timer(watch_seconds).timeout
	_all.sort()
	@warning_ignore("integer_division")
	print("GPU %s: %d pictures, middle %.1f ms, longest %.0f ms" % [to, _all.size(), _all[_all.size() / 2], _all[-1]])
	_pictures.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for one: Array in _pictures.slice(0, show_heaviest):
		print("  %4.0f ms at %.1f s, %s: %s" % one)
	# Uploads lie between two pictures, and idle time too: the real work is at most this.
	_between.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	print("between two pictures, waiting included, longest (%d pictures not seen):" % _missed)
	for one: Array in _between.slice(0, 6):
		print("  %4.0f ms at %.1f s, %s" % one)
	get_tree().quit()


func _process(_delta: float) -> void:
	if _began == 0 or _device.get_captured_timestamps_frame() == _seen:
		return
	var number: int = _device.get_captured_timestamps_frame()
	var count: int = _device.get_captured_timestamps_count()
	if count < 2:
		return
	if _seen >= 0:
		_missed += maxi(number - _seen - 1, 0)
	_seen = number
	var loader := get_tree().get_first_node_in_group(PlaceLoader.GROUP) as PlaceLoader
	var doing: String = loader.doing if loader != null else "-"
	var since: float = (Time.get_ticks_msec() - _began) / 1000.0
	if _last_end > 0:
		_between.append([(_device.get_captured_timestamp_gpu_time(0) - _last_end) / 1.0e6, since, doing])
	_last_end = _device.get_captured_timestamp_gpu_time(count - 1)
	var parts: Array[Array] = []
	var sum: float = 0.0
	for i: int in count - 1:
		var spent: float = (_device.get_captured_timestamp_gpu_time(i + 1) - _device.get_captured_timestamp_gpu_time(i)) / 1.0e6
		if spent > 0.0 and spent < 1.0e5:
			sum += spent
			parts.append([spent, _device.get_captured_timestamp_name(i)])
	_all.append(sum)
	parts.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var words: Array = parts.slice(0, 5).map(func(one: Array) -> String: return "%s %.0f" % [one[1], one[0]])
	_pictures.append([sum, since, doing, ", ".join(words)])
