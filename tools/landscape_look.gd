extends Node
## Open tools/landscape_look.tscn and press F6. Plays one landscape as the
## player gets it and takes pictures. Edit the values below.

@export var card: StringName = &"maeris_bench"
## [name of the picture, number of the light (-1 = as it is) or {hour, season, weather}, seconds to wait,
##  share of the walk (-1 = as it is), turn and pitch of the view in degrees (optional)]
@export var shots: Array[Array] = [["land_bench_evening", -1, 3.0, -1.0]]
@export var output_folder: String = "res://.godot/land_pics"
## Above 0: also prints the time of the graphics chip, average of so many frames.
@export var measured_frames: int = 0
@export var quality: StringName = &"high"
## Draws where docs/BENCHES.md calculated each peak: a line from the horizon up to its height.
@export var show_peaks: bool = false


func _ready() -> void:
	get_window().size = Vector2i(1920, 1080)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	get_parent().remove_child.call_deferred(self)
	await get_tree().process_frame
	_play.call_deferred(Engine.get_main_loop() as SceneTree)


func _play(tree: SceneTree) -> void:
	tree.root.add_child(self)
	Quality.use(quality)
	Journey.play(Cards.find(card))
	await Journey.started
	await GpuTurn.take(self)
	var scene: Landscape = Landscape.running()
	(tree.current_scene.get_node("Player/CameraRig") as Node).set_process_unhandled_input(false)
	Weather.auto_change = false
	DayClock.running = false
	if show_peaks and TerrainShape.shared() is BenchShape:
		add_child(PeakMarks.new())
	for shot: Array in shots:
		if shot[1] is Dictionary:
			await scene.show_mood(shot[1])
		elif shot[1] >= 0:
			await scene.use_mood(shot[1])
		if float(shot[3]) >= 0.0:
			(scene as Node).call("go_to", shot[3])
		if shot.size() > 5:
			scene.rig.set("yaw", -deg_to_rad(shot[4]))
			scene.rig.set("pitch", deg_to_rad(shot[5]))
		await tree.create_timer(shot[2]).timeout
		await RenderingServer.frame_post_draw
		var path: String = "%s/%s.png" % [output_folder, shot[0]]
		print("%s %s" % [path, error_string(get_viewport().get_texture().get_image().save_png(path))])
		if measured_frames > 0:
			print("%s: %.2f ms" % [shot[0], await _gpu_time()])
	GpuTurn.give_back()
	tree.quit()


func _gpu_time() -> float:
	var viewport: RID = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	var sum: float = 0.0
	for i: int in measured_frames + 10:
		await RenderingServer.frame_post_draw
		if i >= 10:
			sum += RenderingServer.viewport_get_measured_render_time_gpu(viewport)
	return sum / measured_frames
