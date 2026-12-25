extends Node
## Open tools/foot_test.tscn and press F6. Measures how quickly the body answers
## on foot, on the level playful and on the level real.

const TIME_SCALE: float = 2.0

var _player: Player
var _rig: Node3D
var _failures: int = 0
var _shape: TerrainShape


func _ready() -> void:
	var world: Node = (load("res://scenes/dev_world.tscn") as PackedScene).instantiate()
	add_child(world)
	_player = world.get_node("Player")
	_rig = _player.get_node("CameraRig")
	_shape = TerrainShape.shared()
	Season.use(&"summer")
	Engine.time_scale = TIME_SCALE
	Engine.physics_ticks_per_second = int(60 * TIME_SCALE)
	Engine.max_physics_steps_per_frame = 30
	await _wait(1.0)
	for kind: Levels.Kind in [Levels.Kind.REAL, Levels.Kind.PLAYFUL]:
		Levels.choose(Player.LEVEL, kind)
		print("-- level %s" % Levels.Kind.keys()[kind])
		await _run(kind == Levels.Kind.PLAYFUL)
	Levels.choose_as_all(Player.LEVEL)
	await _acrobat()
	print("foot test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _run(quick: bool) -> void:
	await _put(Vector2(-60, 125), PI * 0.5)
	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	var first: float = await _until(func() -> bool: return _speed() > 0.5, 2.0)
	var full: float = first + await _until(func() -> bool: return _speed() > _player.run_speed * 0.9, 3.0)
	_check("runs at once", not quick or first < 0.06 and full < 0.3, "0.5 m/s after %.0f ms, 90 %% of %.1f m/s after %.0f ms" % [first * 1000.0, _player.run_speed, full * 1000.0])
	Input.action_release(&"move_forward")
	Input.action_press(&"move_back")
	var way: Vector3 = _player.velocity.normalized()
	var turned: float = await _until(func() -> bool: return _player.velocity.dot(way) < -2.0, 3.0)
	_check("turns round", not quick or turned < 0.2, "%.0f ms" % (turned * 1000.0))
	_release()
	var stopped: float = await _until(func() -> bool: return _speed() < 0.3, 3.0)
	_check("stops", not quick or stopped < 0.35, "%.0f ms" % (stopped * 1000.0))
	# Jump: how high, how far.
	await _put(Vector2(-60, 125), PI * 0.5)
	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	await _wait(0.8)
	var from: Vector3 = _player.global_position
	Input.action_press(&"jump")
	var began: float = await _until(func() -> bool: return _player.global_position.y > from.y + 0.05, 1.0)
	var high: Array[float] = [0.0]
	await _until(func() -> bool:
		high[0] = maxf(high[0], _player.global_position.y - from.y)
		return _player.is_on_floor(), 2.0)
	Input.action_release(&"jump")
	_check("jumps", not quick or began < 0.06 and high[0] > 0.95, "off the ground after %.0f ms, %.2f m high, %.1f m far" % [began * 1000.0, high[0], _flat(from)])
	_release()
	# Uphill, the snow slope without snow.
	await _put(Vector2(70, -190), 0.0)
	from = _player.global_position
	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	await _wait(8.0)
	_check("runs uphill", not quick or _player.global_position.y - from.y > 10.0, "%.0f m up, %.0f m far in 8 s" % [_player.global_position.y - from.y, _flat(from)])
	_release()
	# A roll.
	await _put(Vector2(-60, 125), PI * 0.5)
	from = _player.global_position
	Input.action_press(&"roll")
	var rolled: float = await _until(func() -> bool: return _player.moves.busy(), 1.0)
	rolled = await _until(func() -> bool: return not _player.moves.busy(), 3.0)
	_check("rolls", not quick or rolled < 0.6, "%.1f m in %.2f s" % [_flat(from), rolled])
	_release()
	# Up a block of the climbing place, as in skills_test.
	var block := StaticBody3D.new()
	BuildingParts.add_box(block, Vector3(0, 0.9, 0), Vector3(3, 1.8, 3))
	add_child(block)
	block.global_position = _shape.on_ground(Vector2(-60, 125))
	await _put(Vector2(-60, 127.0), 0.0)
	Input.action_press(&"move_forward")
	await get_tree().physics_frame
	Input.action_press(&"jump")
	var climbed: float = await _until(func() -> bool: return _player.global_position.y > block.global_position.y + 1.7 and not _player.moves.busy(), 4.0)
	_check("climbs 1.8 m", not quick or climbed < 1.2, "%.2f s" % climbed)
	_release()
	block.queue_free()
	await _wait(0.2)


## The second version: a jump in the air, a run along a wall, a glide.
func _acrobat() -> void:
	print("-- acrobat")
	PlayWays.choose(Player.LEVEL, Acrobat.WAY)
	_check("the other version is on", _player.acrobat != null, "")
	await _put(Vector2(-60, 125), PI * 0.5)
	var from: Vector3 = _player.global_position
	var high: Array[float] = [0.0]
	var watch: Callable = func() -> bool:
		high[0] = maxf(high[0], _player.global_position.y - from.y)
		return _player.is_on_floor()
	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	await _wait(0.6)
	from = _player.global_position
	Input.action_press(&"jump")
	await _wait(0.34)
	Input.action_release(&"jump")
	await get_tree().physics_frame
	Input.action_press(&"jump")
	await _wait(0.1)
	await _until(watch, 5.0)
	_check("jumps again in the air and glides", _player.acrobat.jumps == 1 and high[0] > 1.7 and _flat(from) > 14.0, "%.1f m high, %.1f m far" % [high[0], _flat(from)])
	_release()
	# Along a wall on the right, then off it.
	var wall := StaticBody3D.new()
	BuildingParts.add_box(wall, Vector3(0, 4, 0), Vector3(1, 12, 60))
	add_child(wall)
	wall.global_position = _shape.on_ground(Vector2(-58.6, 110))
	await _put(Vector2(-60, 128), -0.12)
	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	await _wait(0.5)
	from = _player.global_position
	await _jump_key()
	var on: float = await _until(func() -> bool: return _player.acrobat.wall != Vector3.ZERO, 1.5)
	var began: Vector3 = _player.global_position
	var lasted: float = await _until(func() -> bool: return _player.acrobat.wall == Vector3.ZERO, 3.0)
	_check("runs along a wall", on < 1.4 and lasted > 0.8 and _flat(began) > 6.0, "%.1f s, %.1f m" % [lasted, _flat(began)])
	_release()
	await _put(Vector2(-60, 128), -0.12)
	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	await _wait(0.5)
	await _jump_key()
	await _until(func() -> bool: return _player.acrobat.wall != Vector3.ZERO, 1.5)
	await _wait(0.3)
	began = _player.global_position
	await _jump_key()
	await _wait(0.3)
	_check("jumps off the wall", _player.acrobat.wall_jumps == 1 and began.x - _player.global_position.x > 0.8, "%.1f m away, %.1f m higher" % [began.x - _player.global_position.x, _player.global_position.y - began.y])
	_release()
	wall.queue_free()
	PlayWays.choose(Player.LEVEL, &"quick")
	_check("and off again", _player.acrobat == null, "")


func _jump_key() -> void:
	Input.action_press(&"jump")
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release(&"jump")


# --- Helpers ----------------------------------------------------------------------

func _put(at: Vector2, yaw: float) -> void:
	_release()
	_player.put_at(_shape.on_ground(at, 0.05), yaw)
	await _wait(0.5)


func _speed() -> float:
	return Vector2(_player.velocity.x, _player.velocity.z).length()


func _flat(from: Vector3) -> float:
	return Vector2(from.x, from.z).distance_to(Vector2(_player.global_position.x, _player.global_position.z))


func _until(done: Callable, longest: float) -> float:
	var seconds: float = 0.0
	while not done.call() and seconds < longest:
		await get_tree().physics_frame
		seconds += 1.0 / 60.0
	return seconds


func _release() -> void:
	for key: StringName in [&"move_forward", &"move_back", &"run", &"jump", &"roll"]:
		Input.action_release(key)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout


func _check(what: String, good: bool, how: String) -> void:
	print("%s  %s  %s" % ["ok  " if good else "FAIL", what, how])
	if not good:
		_failures += 1
