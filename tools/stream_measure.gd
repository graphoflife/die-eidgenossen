extends "res://tools/stream_look.gd"
## Measures the flight across the country: frame times, own work of the main thread and the graphics
## card, at each of `speeds`. V-Sync is off meanwhile. switched_on = false: the old way, where a new
## square is loaded behind cloud at every border. If old_sky names a file with an older sky shader,
## also what the clouds need before and after. Needs a window and a quiet computer.

@export var switched_on: bool = true
@export var speeds: Array[float] = [100.0, 300.0]
@export var seconds: float = 8.0
## Until full speed, not counted.
@export var warm_up: float = 2.5
@export_file var old_sky: String = ""
## [name, weather, hour, burning sky 0-1 or -1 = as it comes]
@export var skies: Array[Array] = [["noon", &"clear", 12.5, -1.0], ["sunset", &"clear", 19.35, 1.0], ["storm", &"thunderstorm", 15.0, -1.0], ["fog", &"valley_fog", 8.5, -1.0]]


func _ready() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	print("MEASURE %s, %d cores, window %s, picture %.2f, switch %s" % [RenderingServer.get_video_adapter_name(), OS.get_processor_count(), get_window().size, get_viewport().scaling_3d_scale, "on" if switched_on else "off"])
	if switched_on:
		super()
		return
	Options.for_tools = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	_watch()
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	WorldTime.use(year)
	DayClock.running = false
	Weather.auto_change = false
	Journey.stream.is_on = false
	for speed: float in speeds:
		DayClock.set_hours(hour)
		Weather.jump_to(weather)
		await Journey.visit(spots[0].at)
		await get_tree().create_timer(4.0).timeout
		while Journey.is_busy() or get_tree().get_first_node_in_group(&"player") == null:
			await get_tree().process_frame
		_player = get_tree().get_first_node_in_group(&"player")
		Flying.toggle(_player)
		_player.global_position.y += float(spots[0].over)
		_player.get_node(^"CameraRig").set("yaw", -deg_to_rad(spots[0].turn))
		await _fly(speed)
	print("MEASURE done")
	Journey.farewell.quit()


func _look(spot: Dictionary) -> void:
	await _stand(spot)
	# Faster and faster in one flight: where it is slower, new land comes in all the same.
	for speed: float in speeds:
		await _fly(speed)
	if old_sky != "" and ResourceLoader.exists(old_sky):
		await _compare_skies()


func _fly(speed: float) -> void:
	var frames: Array[Array] = []
	var spent: float = 0.0
	var loads: float = 0.0
	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	var last: int = Time.get_ticks_usec()
	var own: float = Ahead.own_ms()
	while spent < seconds + warm_up:
		await get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		var frame: float = (now - last) / 1000.0
		spent += frame / 1000.0
		if Journey.is_busy():
			loads += frame / 1000.0
		_keep_height(speed)
		if spent > warm_up:
			frames.append([frame, Ahead.own_ms() - own, RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())])
		last = now
		own = Ahead.own_ms()
	Input.action_release(&"move_forward")
	Input.action_release(&"run")
	print("MEASURE flight %.0f m/s: %.0f pictures a second, %d of %d over 33 ms, %.1f s behind cloud while loading" % [speed, frames.size() / seconds, frames.filter(func(one: Array) -> bool: return one[0] > 33.3).size(), frames.size(), loads])
	var layers: TrueLayers = _stream.land.far_land.true_layers() if _stream != null else null
	if layers != null:
		print("        measured heights: %.1f ms of the main thread in the longest frame" % layers.longest_ms)
		layers.longest_ms = 0.0
	print("        %d pictures over 25 ms" % frames.filter(func(one: Array) -> bool: return one[0] > 25.0).size())
	for i: int in 3:
		var row: Array = frames.map(func(one: Array) -> float: return one[i])
		row.sort()
		print("        %-13s half below %5.1f ms, 99 of 100 below %5.1f, longest %5.1f" % [["frame", "own work", "graphics card"][i], row[row.size() / 2], row[row.size() * 99 / 100], row[-1]])


## A loaded square has a new player: ask again each time.
func _keep_height(speed: float) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player == null or Journey.is_busy() or not player.other_way is Flying:
		return
	(player.other_way as Flying).top_speed = speed
	(player.other_way as Flying).top_after = 1.6
	var shape := TerrainShape.shared() as TrueShape
	var rig: Node3D = player.get_node(^"CameraRig")
	var here: Vector3 = player.global_position
	var soon: Vector3 = here + player.velocity * 1.5
	var goal: float = maxf(shape.compute_height(soon.x, soon.z), shape.compute_height(here.x, here.z)) + float(spots[0].over)
	rig.set("pitch", lerpf(rig.get("pitch"), clampf((goal - here.y) / 300.0, -0.5, 0.6), 0.05))


func _compare_skies() -> void:
	var paint: ShaderMaterial = _stream._place.get_node(^"Sky").get(&"_sky")
	var after: Shader = paint.shader
	var before: Shader = load(old_sky)
	_player.get_node(^"CameraRig").set("pitch", 0.16)
	for sky: Array in skies:
		Weather.jump_to(sky[1])
		DayClock.set_hours(sky[2])
		Weather.burning.override = sky[3]
		var line: String = "MEASURE sky %-7s" % sky[0]
		for shader: Shader in [before, after, before, after]:
			paint.shader = shader
			line += "  %s %.2f ms" % ["before" if shader == before else "after", await _card_needs()]
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s/sky_%s_%s.jpg" % [folder, sky[0], "before" if shader == before else "after"], 0.92)
		print(line)
	Weather.burning.override = -1.0


## Middle of 40 pictures, after the sky has settled.
func _card_needs() -> float:
	var times: Array[float] = []
	for i: int in 60:
		await get_tree().process_frame
		if i >= 20:
			times.append(RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()))
	times.sort()
	return times[times.size() / 2]
