extends Node
## Open tools/rest_look.tscn and press F6. Pictures of resting, fishing and
## walking in the test world, taken in a real window.

@export var output_folder: String = "res://docs/screenshots"
## Only pictures whose name begins with one of these; empty = all.
@export var only: Array[String] = []
@export var season: StringName = &"summer"

var _player: Player
var _rig: Node3D
var _ground: PracticeGround
var _eye := Camera3D.new()


func _ready() -> void:
	get_window().size = Vector2i(1920, 1080)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	add_child((load("res://scenes/dev_world.tscn") as PackedScene).instantiate())
	_player = get_tree().get_first_node_in_group(&"player")
	_rig = _player.get_node("CameraRig")
	_rig.set_process_unhandled_input(false)
	_ground = get_tree().root.find_children("*", "PracticeGround", true, false)[0]
	DayClock.running = false
	Season.use(season)
	_eye.fov = 45.0
	add_child(_eye)
	await _wait(1.0)
	await _attitudes()
	await _frames()
	await _fishing()
	await _walking()
	get_tree().quit()


func _wanted(id: String) -> bool:
	return only.is_empty() or only.any(func(start: String) -> bool: return id.begins_with(start) or start.begins_with(id))


## Every attitude on every kind of seat, from the front and from the side.
func _attitudes() -> void:
	var corner: RestCorner = _ground.find_children("*", "RestCorner", true, false)[0]
	var seats: Dictionary = {"bench": corner.seats[3], "log": corner.seats[0], "ground": null}
	for kind: String in seats:
		if not _wanted("rest_" + kind):
			continue
		var seat: RestSeat = seats[kind]
		var at: Vector3 = seat.to_global(Vector3(0.1, 0, 0.6)) if seat != null else TerrainShape.shared().on_ground(Vector2(34, -8))
		_put(at, 0.0)
		await _wait(0.4)
		(_player.get_node("RestPlaces") as RestPlaces).sit_down()
		var skill := _player.skill as Resting
		for part: float in [0.35, 0.7]:
			await _until(func() -> bool: return skill.pose.down >= part)
			await _look(["rest_%s_down_%d" % [kind, int(part * 100)]], 60.0)
		await _until(func() -> bool: return skill.phase == Resting.Phase.SIT)
		for what: StringName in RestPose.ATTITUDES:
			if not _wanted("rest_%s_%s" % [kind, what]):
				continue
			skill.take(what)
			skill.set("_next_change", 100.0)
			await _wait(2.4)
			await _look(["rest_%s_%s_a" % [kind, what], "rest_%s_%s_b" % [kind, what]], 40.0)
		skill.get_up()
		await _until(func() -> bool: return _player.skill == null)


## What the camera finds by itself, at three hours of the day.
func _frames() -> void:
	var corner: RestCorner = _ground.find_children("*", "RestCorner", true, false)[0]
	for shot: Array in [["frame_log_morning", 0, 7.0, &"valley_fog"], ["frame_log_dusk", 0, 19.3, &"clear"], ["frame_log_night", 0, 21.5, &"clear"], ["frame_bench_noon", 3, 11.0, &"clear"], ["frame_bench_evening", 3, 18.2, &"clear"], ["frame_stone_dusk", 1, 19.3, &"clear"]]:
		if not _wanted(shot[0]):
			continue
		DayClock.set_hours(shot[2])
		Weather.jump_to(shot[3])
		_player.put_away()
		_eye.current = false
		(_rig.get_node("Arm/Camera") as Camera3D).make_current()
		_put(corner.seats[shot[1]].to_global(Vector3(0, 0, 0.6)), 0.0)
		await _wait(0.5)
		(_player.get_node("RestPlaces") as RestPlaces).sit_down()
		await _wait(12.0)
		await _save(shot[0])


## The water with its signs, a bite, the fight, a leap, every catch.
func _fishing() -> void:
	if not _wanted("fish_"):
		return
	DayClock.set_hours(17.6)
	Weather.jump_to(&"clear")
	(_rig.get_node("Arm/Camera") as Camera3D).make_current()
	_put(Vector3(60, DevShape.POND_LEVEL + 0.5, 10.6), 0.0)
	_rig.set("pitch", -0.24)
	await _wait(0.4)
	var skill := Fishing.new()
	_player.take_up(skill)
	await _wait(3.0)
	await _save("fish_signs")
	await get_tree().process_frame
	Input.action_press(&"use")
	await _wait(0.75)
	await _save("fish_swing")
	Input.action_release(&"use")
	await _wait(1.4)
	skill.fish_kind = FishKind.named(&"tench")
	skill.set("_next", 0.0)
	await _until(func() -> bool: return skill.state == Fishing.State.BITE)
	await _wait(0.6)
	await _save("fish_bite_tench")
	skill.bite = FishBite.new(FishKind.named(&"trout"), RandomNumberGenerator.new())
	skill.fish_kind = FishKind.named(&"trout")
	skill.set("_lie", null)
	skill.call("_hook")
	skill.kilos = 2.4
	await _wait(0.8)
	await get_tree().process_frame
	Input.action_press(&"use")
	await _wait(0.5)
	await _save("fish_fight")
	Input.action_release(&"use")
	skill.fight.mode = FishFight.Mode.LEAP
	skill.fight.set("_left", 0.85)
	await _wait(0.38)
	await _save("fish_leap")
	for kind: FishKind in FishKind.all():
		if not _wanted("fish_catch_" + kind.id):
			continue
		skill.call("_go", Fishing.State.READY)
		skill.fish_kind = kind
		skill.kilos = lerpf(kind.least, kind.most, 0.75) if kind.id != &"perch" else 0.4
		skill.call("_land")
		await _wait(2.6)
		await _save("fish_catch_" + kind.id)
		var body: Node3D = _player.get_node("Body")
		var middle: Vector3 = body.to_global(Vector3(0, 1.18, -0.2))
		_eye.look_at_from_position(body.to_global(Vector3(0.75, 1.42, -1.75)), middle)
		_eye.make_current()
		await _save("fish_catch_" + kind.id + "_near")
		(_rig.get_node("Arm/Camera") as Camera3D).make_current()


## Hand in the grass, dew under the boots, snow, a whistle.
func _walking() -> void:
	for shot: Array in [["walk_grass", &"summer", 17.8, &"clear", 1.4, 0.0], ["walk_dew", &"summer", 7.2, &"clear", 1.4, 0.0], ["walk_run_snow", &"winter", 15.0, &"clear", 2.2, 1.0], ["walk_run_mud", &"spring", 14.0, &"rain", 2.2, 1.0], ["walk_whistle", &"summer", 17.8, &"clear", 0.0, 0.0]]:
		if not _wanted(shot[0]):
			continue
		Season.use(shot[1])
		DayClock.set_hours(shot[2])
		Weather.jump_to(shot[3])
		_put(TerrainShape.shared().on_ground(Vector2(34, 6)), 0.4)
		await _wait(1.0)
		if shot[4] > 0.0:
			Input.action_press(&"move_forward")
			if shot[5] > 0.0:
				Input.action_press(&"run")
			await _wait(float(shot[4]) + 2.6)
		else:
			(_player.get_node("Whistling") as Whistling).call_out()
			await _wait(0.8)
		var body: Node3D = _player.get_node("Body")
		for side: int in 3:
			await _wait(0.13)
			var low: float = 0.35 if side > 0 and shot[0] != "walk_grass" and shot[0] != "walk_whistle" else 1.0
			var middle: Vector3 = body.global_position + Vector3.UP * (low * 0.95)
			_eye.look_at_from_position(middle + body.global_basis * (Vector3(1.0, 0.25, -1.5) if side == 0 else (Vector3(-1.1, 0.3, -1.2) if side == 1 else Vector3(1.5, 0.2, 0.3))).normalized() * (2.0 if low > 0.5 else 1.5), middle)
			_eye.make_current()
			await _save("%s_%d" % [shot[0], side])
		(_rig.get_node("Arm/Camera") as Camera3D).make_current()
		Input.action_release(&"run")
		Input.action_release(&"move_forward")


func _put(at: Vector3, yaw: float) -> void:
	_player.put_away()
	_player.moves.stop()
	_player.velocity = Vector3.ZERO
	_player.global_position = at + Vector3.UP * 0.05
	_rig.set("yaw", yaw)
	_rig.set("pitch", -0.1)
	_rig.call("snap")


func _look(ids: Array, around: float) -> void:
	var body: Node3D = _player.get_node("Body")
	for i: int in ids.size():
		var turn: float = body.rotation.y + PI + deg_to_rad(around if i == 0 else -75.0)
		var middle: Vector3 = body.global_position + Vector3.UP * 0.62 + body.global_basis.z * 0.15
		_eye.look_at_from_position(middle + Vector3(sin(turn), 0.18, cos(turn)) * 2.9, middle)
		_eye.make_current()
		await _save(ids[i])


func _save(id: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	print(id, "  ", error_string(get_viewport().get_texture().get_image().save_png(output_folder.path_join(id + ".png"))))


func _until(done: Callable) -> void:
	var began: int = Time.get_ticks_msec()
	while not done.call() and Time.get_ticks_msec() - began < 9000:
		await get_tree().process_frame


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
