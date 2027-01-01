extends Node
## Open tools/houses_speed.tscn and press F6, with nothing else running: pictures per second over Zurich and down in
## Bern, with the real houses (2026) and with towns by rule (1999).

@export var views: Array[Array] = [
	["Zurich from 700 m", Vector2(682600, 244300), 700.0, Vector2(683400, 247500)],
	["Bern in the street", Vector2(600430, 199560), 2.0, Vector2(600420, 199800)]]
@export var seconds: float = 4.0


func _ready() -> void:
	Options.for_tools = true
	HowTo.at_boards = false
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	Season.use(&"summer")
	DayClock.set_hours(10.0)
	DayClock.running = false
	Weather.auto_change = false
	Weather.jump_to(&"clear")
	for view: Array in views:
		for year: int in [1999, 2026]:
			await _measure(view, year)
	Journey.farewell.quit(0)


func _measure(view: Array, year: int) -> void:
	WorldTime.use(year)
	OpenShape.choose(view[1])
	get_tree().change_scene_to_file(Journey.scene_of(&"open"))
	await get_tree().create_timer(4.0).timeout
	var land := TerrainShape.shared() as TrueShape
	(get_tree().get_first_node_in_group(&"player") as Node3D).process_mode = Node.PROCESS_MODE_DISABLED
	var eye := Camera3D.new()
	eye.far = 200000.0
	eye.near = 0.2
	add_child(eye)
	var at: Vector2 = land.from_swiss(view[1])
	var to: Vector2 = land.from_swiss(view[3])
	eye.look_at_from_position(Vector3(at.x, land.height_at(at.x, at.y) + view[2], at.y), Vector3(to.x, land.height_at(to.x, to.y), to.y))
	eye.make_current()
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	await get_tree().create_timer(6.0).timeout
	eye.make_current()
	var frames: int = 0
	var chip: float = 0.0
	var began: int = Time.get_ticks_usec()
	while Time.get_ticks_usec() - began < seconds * 1.0e6:
		await get_tree().process_frame
		frames += 1
		chip += RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
	print("speed %s, %d: %.1f ms a picture, graphics chip %.1f ms, %.1f million triangles" % [view[0], year,
			(Time.get_ticks_usec() - began) / 1000.0 / frames, chip / frames, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1.0e6])
	eye.queue_free()
