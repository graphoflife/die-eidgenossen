extends "res://tools/stream_jet_test.gd"
## Open tools/jump_free_test.tscn and press F6. Out of the jet at full speed high up, once just before the end of a
## place and once over the open country: free fall, wings, fall again, parachute, feet on the ground. No invisible
## walls, nothing torn, and the camera calm all the time? Works with --headless --fixed-fps 60.

## Allowed for 95 of 100 pictures and at most: metres of the eye against the body.
@export var eye_limit := Vector2(0.03, 0.12)
## Nothing changes the speed faster than this, m/s each second.
@export var hardest: float = 130.0
@export var high: float = 1900.0

var _records: bool = false
var _eyes: Array[Vector4] = []
var _clock: float = 0.0
var _before := Vector3.INF
var _tears: float = 0.0


func _ready() -> void:
	OS.add_logger(_errors)
	Options.for_tools = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000
	process_physics_priority = 1000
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
	await _jump("end of the place", 260.0)
	await _jump("open country", INF)
	var said: Array = _errors.take()
	_check("no errors", said.is_empty(), str(said.slice(0, 3)))
	print("jump free test: %d failure(s)" % _failures)
	Journey.farewell.quit(1 if _failures > 0 else 0)


## before_end: so many metres before the end of the place one gets out; INF = far outside.
func _jump(what: String, before_end: float) -> void:
	# Not while a place is coming in around them.
	await _until(func() -> bool: return _stream.state == WorldStream.State.HOME, 90.0)
	await _wait(1.0)
	_player = get_tree().get_first_node_in_group(&"player")
	_take_off()
	var at: Vector3 = _player.global_position
	at.x = 100.0
	_jet.put_at(Vector3(at.x, TerrainShape.shared().height_at(at.x, at.z) + (high if before_end < INF else high + 1700.0), at.z), PI * 0.5)
	_jet.flying = true
	_jet.pace = _jet.fastest
	Input.action_press(&"run")
	if before_end < INF:
		await _until(func() -> bool: return TerrainShape.HALF - absf(_jet.global_position.x) < before_end, 20.0)
	else:
		await _until(func() -> bool: return _stream.state == WorldStream.State.AWAY, 40.0)
		await _wait(2.0)
	Input.action_release(&"run")
	print("      %s: out at %.0f km/h, %.0f m over the land, %s, %.0f m before the end" % [what, _jet.velocity.length() * 3.6, _jet.above(), WorldStream.State.keys()[_stream.state], TerrainShape.HALF - absf(_jet.global_position.x)])
	var from: Vector2 = _swiss()
	var goes: Vector3 = _jet.velocity
	await _tap(&"interact")
	var suit := _player.other_way as WingSuit
	_check(what + ": falls first", suit != null and suit.state == WingSuit.State.FALLS and _player.velocity.length() > goes.length() * 0.85, "%.0f m/s" % _player.velocity.length())
	if suit == null:
		return
	await _part(what + ", fall out of the jet", 5.0)
	_check(what + ": flies on past the end", _swiss().distance_to(from) > 600.0 and suit.state == WingSuit.State.FALLS, "%.0f m further, falls with %.0f m/s, %s" % [_swiss().distance_to(from), -_player.velocity.y, WorldStream.State.keys()[_stream.state]])
	await _tap(&"use")
	await _part(what + ", wings", 4.0)
	_check(what + ": glides", suit.state == WingSuit.State.FLIES and _player.velocity.y > -30.0, "%.0f m/s, %.0f down" % [_player.velocity.length(), -_player.velocity.y])
	await _tap(&"use")
	Input.action_press(&"move_right")
	await _part(what + ", falls again and turns", 3.0)
	Input.action_release(&"move_right")
	_check(what + ": falls again", suit.state == WingSuit.State.FALLS and _player.velocity.y < -30.0, "%.0f m/s down" % -_player.velocity.y)
	var opened: float = -1.0
	if before_end < INF:
		await _tap(&"jump")
		await _part(what + ", parachute", 4.0)
		_check(what + ": the button opens the parachute", suit.state == WingSuit.State.HANGS, "")
		# Down at once: only the last part counts now.
		at = _player.global_position
		_player.global_position.y = TerrainShape.shared().height_at(at.x, at.z) + 60.0
		Smooth.jump(_player)
	else:
		await _until(func() -> bool: return suit.state == WingSuit.State.HANGS, 60.0)
		opened = _over()
		_check(what + ": opens by itself", opened > 60.0 and opened < 260.0, "%.0f m over the land" % opened)
		await _part(what + ", opened by itself", 3.0)
	await _until(func() -> bool: return _player.other_way == null, 200.0)
	await _wait(1.0)
	_check(what + ": feet on the ground", _player.other_way == null and _over() > -0.5 and _over() < 12.0, "%.1f m over the land" % _over())
	if is_instance_valid(_jet):
		_jet.queue_free()


func _part(what: String, seconds: float) -> void:
	_eyes.clear()
	_tears = 0.0
	_before = Vector3.INF
	_records = true
	await _wait(seconds)
	_records = false
	var off: Array[float] = []
	for i: int in range(1, _eyes.size() - 1):
		var a: Vector4 = _eyes[i - 1]
		var c: Vector4 = _eyes[i + 1]
		var even: Vector4 = a.lerp(c, (_eyes[i].w - a.w) / (c.w - a.w))
		off.append(Vector3(_eyes[i].x - even.x, _eyes[i].y - even.y, _eyes[i].z - even.z).length())
	off.sort()
	var usual: float = off[int(off.size() * 0.95) - 1]
	_check(what + ": calm", usual < eye_limit.x and off[-1] < eye_limit.y and _tears < hardest, "eye %.3f / %.3f m, speed changes by at most %.0f m/s each second" % [usual, off[-1], _tears])
	if pictures != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/jump_%02d.jpg" % [pictures, _saves], 0.9)
		_saves += 1


func _process(delta: float) -> void:
	_clock += delta
	if _records:
		var eye: Vector3 = get_viewport().get_camera_3d().global_position - Smooth.place(_player)
		_eyes.append(Vector4(eye.x, eye.y, eye.z, _clock))


func _physics_process(delta: float) -> void:
	if not _records:
		return
	if _before != Vector3.INF:
		_tears = maxf(_tears, _player.velocity.distance_to(_before) / delta)
	_before = _player.velocity


func _swiss() -> Vector2:
	return (TerrainShape.shared() as TrueShape).to_swiss(_player.global_position.x, _player.global_position.z)


func _over() -> float:
	var at: Vector3 = _player.global_position
	return at.y - TerrainShape.shared().height_at(at.x, at.z)


func _tap(action: StringName) -> void:
	Input.action_press(action)
	for i: int in 2:
		await get_tree().physics_frame
	Input.action_release(action)
	await get_tree().physics_frame


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _until(done: Callable, longest: float) -> void:
	var left: float = longest
	while not done.call() and left > 0.0:
		await get_tree().physics_frame
		left -= 1.0 / Engine.physics_ticks_per_second
