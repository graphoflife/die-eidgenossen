extends Node
## Open tools/ski_look.tscn and press F6. Takes pictures of modern skiing on
## the practice piste, in a real window. The skier is steered by SkiPilot.

@export var output_folder: String = "res://.godot/ski"
## Only these pictures; empty = all.
@export var only: Array[String] = []
@export var hour: float = 11.0
## True: measures the time of a picture on the whole run instead.
@export var measure: bool = false

var _player: Player
var _rig: Node3D
var _yard: PisteYard
var _pilot := SkiPilot.new()
var _eye := Camera3D.new()


func _ready() -> void:
	get_window().size = Vector2i(1920, 1080)
	for argument: String in OS.get_cmdline_user_args():
		only.append(argument)
	var world: Node = (load("res://scenes/dev_world.tscn") as PackedScene).instantiate()
	add_child(world)
	_player = world.get_node("Player")
	_rig = _player.get_node("CameraRig")
	add_child(_pilot)
	_pilot.on = false
	_eye.fov = 44.0
	_eye.far = 6000.0
	add_child(_eye)
	DayClock.running = false
	DayClock.set_hours(hour)
	await _wait(1.0)
	_yard = get_tree().get_first_node_in_group(&"piste_yard")
	Season.use(&"winter")
	Weather.jump_to(&"clear")
	DirAccess.make_dir_recursive_absolute(output_folder)
	await _wait(1.0)
	if measure or only.has("measure"):
		await _measure()
	else:
		for id: String in _shots():
			if only.is_empty() or id in only:
				await (_shots()[id] as Callable).call(id)
				_pilot.on = false
				SkiPilot.let_go()
				_player.on_foot()
	get_tree().quit()


func _shots() -> Dictionary:
	return {
		"start": func(id: String) -> void:
			await _run(4.0, 0.0, true)
			_pilot.on = false
			await _wait(0.8)
			await _save(id, Vector3(2.4, 1.3, -3.2), 0.95),
		"start_behind": func(id: String) -> void:
			await _run(20.0, 7.0, true)
			await _wait(0.8)
			await _save(id),
		"skate": func(id: String) -> void:
			await _push(id, 462.0, 1.0),
		"herringbone": func(id: String) -> void:
			await _push(id, 430.0, -1.0),
		"tuck": func(id: String) -> void:
			await _run(36.0, 22.0, true, 1.0)
			await _wait(1.1)
			await _save(id, Vector3(2.6, 0.9, -3.0), 0.7),
		"carve": func(id: String) -> void:
			await _run(74.0, 24.0, true, 0.0)
			await _bend(1.0, 0.9)
			await _save(id, Vector3(1.4, 0.55, -5.2), 0.6),
		"carve_behind": func(id: String) -> void:
			await _run(74.0, 24.0, true, 0.0)
			await _bend(0.9, 0.9)
			await _save(id),
		"carve_side": func(id: String) -> void:
			await _run(216.0, 24.0, true, 0.0)
			await _bend(-1.0, 0.9)
			await _save(id, Vector3(4.6, 0.7, -1.0), 0.6),
		"ice": func(id: String) -> void:
			await _run(84.0, 24.0, true, 1.0)
			await _until_down(112.0)
			await _save(id),
		"skid": func(id: String) -> void:
			await _run(210.0, 20.0, true, 0.0)
			_pilot.on = false
			SkiPilot.let_go()
			SkiPilot.send(JOY_AXIS_TRIGGER_LEFT, 1.0)
			SkiPilot.send(JOY_AXIS_LEFT_X, 0.25)
			await _wait(0.55)
			await _save(id, Vector3(3.4, 0.9, -3.4), 0.7),
		"edge": func(id: String) -> void:
			await _run(150.0, 25.0, true, 1.0)
			await _until_down(172.0)
			await _save(id),
		"jump": func(id: String) -> void:
			await _run(262.0, 26.0, true, 1.0)
			await _until_down(312.0)
			await _save(id, Vector3(5.2, -0.4, -3.0), 0.7),
		"jump_behind": func(id: String) -> void:
			await _run(262.0, 26.0, true, 1.0)
			await _until_down(306.0)
			await _save(id),
		"fall": func(id: String) -> void:
			var skis: AlpineSkiing = await _run(210.0, 20.0, true, 0.0)
			skis.fall()
			await _wait(0.7)
			await _save(id, Vector3(3.2, 1.2, -3.2), 0.4),
		"free": func(id: String) -> void:
			await _run(210.0, 11.0, false, 0.0)
			await _bend(0.9, 0.8)
			await _save(id, Vector3(2.2, 0.8, -3.8), 0.75),
		"free_woman": func(id: String) -> void:
			_dress(true)
			await _run(60.0, 9.0, false, 0.0)
			await _bend(-0.8, 0.8)
			await _save(id, Vector3(-2.2, 0.8, -3.6), 0.75),
		"race_woman": func(id: String) -> void:
			_dress(true)
			await _run(74.0, 24.0, true, 0.0)
			await _bend(-1.0, 0.85)
			await _save(id, Vector3(-1.6, 0.6, -4.6), 0.6),
		"finish": func(id: String) -> void:
			await _run(372.0, 25.0, true, 1.0)
			await _until_down(404.0)
			await _save(id),
		"piste_from_foot": func(id: String) -> void:
			await _run(446.0, 0.0, false)
			_pilot.on = false
			await _wait(0.5)
			await _save(id, Vector3(-6.0, 5.0, 30.0), 9.0),
	}


## Pushing with the stick up, down or up the slope: four pictures of one step.
func _push(id: String, down: float, way: float) -> void:
	var skis: AlpineSkiing = await _run(down, 0.0, true)
	_pilot.on = false
	SkiPilot.let_go()
	if way < 0.0:
		var yaw: float = skis.run.yaw + PI
		skis.run.place(_player.global_position, yaw)
		_rig.set("yaw", yaw)
		_rig.call("snap")
	SkiPilot.send(JOY_AXIS_LEFT_Y, -1.0)
	await _wait(1.6)
	for i: int in 4:
		await _wait(0.2)
		await _save("%s_%d" % [id, i], Vector3(0.6, 1.3, 3.4), 0.6)
	SkiPilot.let_go()


## Another person: the look of the figure is changed before it is built again.
func _dress(woman: bool) -> void:
	var old: Figure = _player.get_node("Body")
	if old.look.woman == woman:
		return
	var look: FigureLook = old.look.duplicate()
	look.woman = woman
	look.height = 0.94
	look.face = &"woman_1"
	look.beard = 0.0
	old.look = look
	for child: Node in old.get_children():
		if child is Skeleton3D or child is Cloak:
			old.remove_child(child)
			child.queue_free()
	old._drawn = null
	old._hair_drawn = null
	old._shared_skin = null
	old._winter = null
	old._beard = null
	Season.changed.disconnect(old._dress_for)
	old._ready()


func _run(down: float, speed: float, race: bool, tuck: float = 0.0) -> AlpineSkiing:
	_player.on_foot()
	_player.velocity = Vector3.ZERO
	_player.global_position = TerrainShape.shared().on_ground(PisteSlope.middle(down), 0.05)
	var ahead: Vector2 = PisteSlope.middle(down + 1.0) - PisteSlope.middle(down)
	var yaw: float = atan2(-ahead.x, -ahead.y)
	(_player.get_node("Body") as Node3D).rotation.y = yaw
	_rig.set("yaw", yaw)
	_rig.call("snap")
	await _wait(0.4)
	_player.velocity = OtherWay.heading(yaw) * speed
	var skis := AlpineSkiing.new(race, SkiOutfit.Kind.RACE if race else SkiOutfit.Kind.JACKET)
	_player.go_by(skis)
	_rig.set("yaw", yaw)
	_rig.call("snap")
	_pilot.way = skis
	_pilot.tuck = tuck
	_pilot.on = true
	SkiPilot.send(JOY_AXIS_LEFT_X, 0.0)
	return skis


func _bend(steer: float, seconds: float) -> void:
	_pilot.on = false
	SkiPilot.let_go()
	SkiPilot.send(JOY_AXIS_LEFT_X, steer)
	await _wait(seconds)


func _until_down(down: float) -> void:
	var left: float = 12.0
	while left > 0.0 and _player.global_position.z - PisteSlope.TOP.y < down:
		await get_tree().process_frame
		left -= get_process_delta_time()


func _save(id: String, from := Vector3.ZERO, look_up: float = 0.75) -> void:
	await RenderingServer.frame_post_draw
	if from != Vector3.ZERO:
		var turn := Basis(Vector3.UP, (_player.get_node("Body") as Node3D).global_rotation.y)
		var at: Vector3 = _player.global_position
		_eye.global_position = at + turn * from
		_eye.global_position.y = maxf(_eye.global_position.y, TerrainShape.shared().height_at(_eye.global_position.x, _eye.global_position.z) + 0.3)
		_eye.look_at(at + Vector3.UP * look_up)
		_eye.make_current()
	get_tree().paused = true
	for i: int in 3:
		await RenderingServer.frame_post_draw
	var path: String = output_folder.path_join(id + ".png")
	print(ProjectSettings.globalize_path(path), "  ", "OK" if get_viewport().get_texture().get_image().save_png(path) == OK else "FAILED")
	get_tree().paused = false
	(_rig.get_node("Arm/Camera") as Camera3D).make_current()


## The run with everything on it, and the same places without a skier.
func _measure() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var view: RID = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view, true)
	for skiing: bool in [false, true]:
		var times := PackedFloat32Array()
		var card: float = 0.0
		if skiing:
			await _run(16.0, 8.0, true, 1.0)
		var began: int = Time.get_ticks_usec()
		var at: float = 16.0
		while at < 415.0 and times.size() < 60000:
			if not skiing:
				# On foot, carried down at about the same speed.
				at += 22.0 * get_process_delta_time()
				_player.global_position = TerrainShape.shared().on_ground(PisteSlope.middle(at), 0.05)
				_player.velocity = Vector3.ZERO
				_rig.set("yaw", PI)
				_rig.call("snap")
			else:
				at = _player.global_position.z - PisteSlope.TOP.y
			await get_tree().process_frame
			var now: int = Time.get_ticks_usec()
			times.append((now - began) / 1000.0)
			began = now
			card += RenderingServer.viewport_get_measured_render_time_gpu(view)
		times.sort()
		var sum: float = 0.0
		for t: float in times:
			sum += t
		print("%s: %d pictures, %.1f fps, middle %.2f ms, slowest 1 %% from %.2f ms on, graphics card %.2f ms, %s" % ["on skis" if skiing else "on foot", times.size(), times.size() * 1000.0 / sum, times[times.size() >> 1], times[int(times.size() * 0.99)], card / times.size(), RenderingServer.get_video_adapter_name()])


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout
