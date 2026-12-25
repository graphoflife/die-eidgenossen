extends Node
## Open tools/swim_test.tscn and press F6. Swims, dives, dashes and leaps in the
## lake of the test world and measures how quickly the body answers.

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
	await _surface()
	await _dive()
	await _leaps()
	await _ashore()
	await _levels()
	print("swim test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _surface() -> void:
	await _put(Vector2(215, 66), 1.35)
	var swims := _player.other_way as Swimmer
	_check("deep water begins the new swimming", swims != null and swims.at == Swimmer.At.SURFACE, str(_player.other_way))
	_check("rests at the surface", absf(swims.surface_above() - Swimmer.LIES) < 0.08, "%.2f m" % swims.surface_above())
	var first: float = await _until_moves([&"move_forward"], 0.5)
	var most: float = await _until_moves([&"move_forward"], swims.crawl_speed * 0.9)
	_check("answers at once", first < 0.05 and most < 0.35, "0.5 m/s after %.0f ms, 90 %% after %.0f ms" % [first * 1000.0, most * 1000.0])
	_check("crawls", absf(_speed() - swims.crawl_speed) < 0.5, "%.1f m/s" % _speed())
	Input.action_press(&"run")
	await _wait(0.8)
	_check("faster with run", _speed() > 6.0, "%.1f m/s" % _speed())
	_release()
	await _wait(1.0)
	var from: Vector3 = _player.global_position
	await _tap(&"roll")
	var top: float = 0.0
	for i: int in 30:
		await get_tree().physics_frame
		top = maxf(top, _speed())
	_check("one button dashes", top > 11.0, "%.1f m/s, %.1f m" % [top, from.distance_to(_player.global_position)])
	# A quick turn back.
	Input.action_press(&"move_forward")
	await _wait(0.8)
	Input.action_release(&"move_forward")
	Input.action_press(&"move_back")
	var turning: float = 0.0
	var way: Vector3 = _player.velocity.normalized()
	while _player.velocity.dot(way) > -2.0 and turning < 2.0:
		await get_tree().physics_frame
		turning += 1.0 / 60.0
	_check("turns round at once", turning < 0.35, "%.0f ms" % (turning * 1000.0))
	_release()


func _dive() -> void:
	await _put(LakeBay.MIDDLE, 1.35)
	var swims := _player.other_way as Swimmer
	var top: float = _player.global_position.y
	Input.action_press(&"sneak")
	await _wait(1.0)
	_check("down with one button", swims.at == Swimmer.At.UNDER and top - _player.global_position.y > 3.0, "%.1f m in a second" % (top - _player.global_position.y))
	_release()
	_rig.set("pitch", 0.0)
	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	await _wait(0.7)
	_check("fast under water", _player.velocity.length() > 6.5, "%.1f m/s" % _player.velocity.length())
	_release()
	var from: float = _player.global_position.y
	Input.action_press(&"jump")
	var seconds: float = 0.0
	while swims.at == Swimmer.At.UNDER and seconds < 4.0:
		await get_tree().physics_frame
		seconds += 1.0 / 60.0
	_check("up with one button, and out", swims.at == Swimmer.At.AIR, "%.1f m in %.1f s" % [_player.global_position.y - from, seconds])
	_release()
	await _wait(3.0)
	_check("comes to rest at the surface", swims.at == Swimmer.At.SURFACE, "%.2f m" % swims.surface_above())
	_player.global_position.y = _shape.water_level_at(LakeBay.MIDDLE.x, LakeBay.MIDDLE.y) - 3.0
	swims.at = Swimmer.At.UNDER
	await _wait(3.0)
	_check("rises by itself when left alone near the surface", swims.at == Swimmer.At.SURFACE, "%.2f m" % swims.surface_above())
	_check("no air to worry about", swims.breath == 1.0, "")


func _leaps() -> void:
	await _put(LakeBay.MIDDLE, 1.35)
	var swims := _player.other_way as Swimmer
	var still: float = _player.global_position.y
	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	await _wait(0.6)
	var from: Vector3 = _player.global_position
	await _tap(&"jump")
	var high: float = await _highest(1.6)
	_check("leaps out of the water", high - still > 1.4, "%.1f m high, %.1f m far" % [high - still, _flat(from)])
	_release()
	# Like a dolphin: from below with a dash.
	_player.global_position.y = still - 2.4
	swims.at = Swimmer.At.UNDER
	_player.velocity = Vector3.ZERO
	_rig.set("pitch", 0.75)
	Input.action_press(&"move_forward")
	await get_tree().physics_frame
	await _tap(&"roll")
	high = await _highest(2.0)
	_check("a dash from below flies high", high - still > 1.8 and high - still < 4.5, "%.1f m high" % (high - still))
	_release()
	_rig.set("pitch", -0.1)
	await _wait(3.0)
	_check("and is back at the surface", swims.at == Swimmer.At.SURFACE, "%.2f m" % swims.surface_above())


func _ashore() -> void:
	# Against the side of the jetty: up without another button.
	var level: float = LakeBay.LEVEL
	await _put(LakeYard.JETTY + Vector2(4.0, 4.0), 1.35, 0.0)
	Input.action_press(&"move_forward")
	await _until(func() -> bool: return _player.other_way == null and not _player.moves.busy() and _player.is_on_floor(), 6.0)
	_check("climbs the jetty by swimming against it", _player.global_position.y > level + 0.4, "%.2f m above the water" % (_player.global_position.y - level))
	_release()
	await _put(Vector2(188, 80), 1.35, PI * 0.5)
	Input.action_press(&"move_forward")
	await _until(func() -> bool: return _player.global_position.y > level + 0.1, 15.0)
	_check("wades ashore", _player.global_position.y > level and _player.other_way == null, "")
	_release()
	# A jump from the end of the jetty.
	_player.put_at(Vector3(LakeYard.JETTY.x + 6.0, level + 0.7, LakeYard.JETTY.y), -PI * 0.5)
	await _wait(0.4)
	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	await _wait(0.25)
	await _tap(&"jump")
	await _until(func() -> bool: return _player.other_way is Swimmer, 4.0)
	_check("jumps from the jetty into the lake", _player.other_way is Swimmer, str(_player.global_position))
	_release()
	await _wait(2.5)
	# Under planks.
	await _put(LakeYard.JETTY + Vector2(4.0, 0.0), 2.4)
	Input.action_press(&"jump")
	await _wait(1.5)
	_release()
	Input.action_press(&"move_right")
	await _wait(2.0)
	_release()
	_check("gets out from under the jetty", absf(_player.global_position.z - LakeYard.JETTY.y) > 1.5, str(_player.global_position))


func _levels() -> void:
	Levels.choose(Swimmer.LEVEL, Levels.Kind.MIDDLE)
	await _put(LakeBay.MIDDLE, 1.35)
	Input.action_press(&"move_forward")
	await _wait(1.0)
	_check("middle is slower", _speed() > 2.0 and _speed() < 3.2, "%.1f m/s" % _speed())
	_release()
	var swims := _player.other_way as Swimmer
	Input.action_press(&"sneak")
	await _wait(1.0)
	swims.breath = 0.0
	await _until(func() -> bool: return swims.at != Swimmer.At.UNDER, 10.0)
	_check("without air one comes up by oneself", swims.at != Swimmer.At.UNDER, "")
	_release()
	Levels.choose(Swimmer.LEVEL, Levels.Kind.REAL)
	await _put(LakeBay.MIDDLE, 1.35)
	_check("real is the old swimming", _player.moves.kind == Moves.Kind.SWIM, "")
	Levels.choose_as_all(Swimmer.LEVEL)


# --- Helpers ----------------------------------------------------------------------

func _put(at: Vector2, deep: float, yaw: float = -PI * 0.5) -> void:
	_release()
	_player.put_at(Vector3(at.x, _shape.water_level_at(at.x, at.y) - deep, at.y), yaw)
	_rig.set("pitch", -0.1)
	await _wait(0.8)


func _speed() -> float:
	return Vector2(_player.velocity.x, _player.velocity.z).length()


func _flat(from: Vector3) -> float:
	return Vector2(from.x, from.z).distance_to(Vector2(_player.global_position.x, _player.global_position.z))


func _until_moves(keys: Array[StringName], speed: float) -> float:
	for key: StringName in keys:
		Input.action_press(key)
	var seconds: float = 0.0
	while _speed() < speed and seconds < 3.0:
		await get_tree().physics_frame
		seconds += 1.0 / 60.0
	return seconds


func _highest(seconds: float) -> float:
	var high: float = -INF
	for i: int in int(seconds * 60.0):
		await get_tree().physics_frame
		high = maxf(high, _player.global_position.y)
	return high


func _until(done: Callable, longest: float) -> void:
	var seconds: float = 0.0
	while not done.call() and seconds < longest:
		await get_tree().physics_frame
		seconds += 1.0 / 60.0


func _tap(key: StringName) -> void:
	Input.action_press(key)
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release(key)


func _release() -> void:
	for key: StringName in [&"move_forward", &"move_back", &"move_left", &"move_right", &"run", &"jump", &"sneak", &"roll"]:
		Input.action_release(key)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout


func _check(what: String, good: bool, how: String) -> void:
	print("%s  %s  %s" % ["ok  " if good else "FAIL", what, how])
	if not good:
		_failures += 1
