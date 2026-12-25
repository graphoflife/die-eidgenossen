extends Node
## Open tools/walking_test.tscn and press F6. The small pleasures of walking in
## the Entlebuch: the way leads round its bends, stones hop, grass touches the
## hand, a whistle comes back from the slopes, a stop opens the view.

const TIME_SCALE: float = 2.0

var _player: Player
var _rig: Node3D
var _shape: TerrainShape
var _failures: int = 0


func _ready() -> void:
	var world: Node = (load("res://scenes/entlebuch_1478.tscn") as PackedScene).instantiate()
	add_child(world)
	_player = world.get_node("Player")
	_rig = _player.get_node("CameraRig")
	_shape = TerrainShape.shared()
	Engine.time_scale = TIME_SCALE
	Engine.physics_ticks_per_second = int(60 * TIME_SCALE)
	Engine.max_physics_steps_per_frame = 30
	DayClock.running = false
	Weather.jump_to(&"clear")
	await _wait(1.0)
	await _way()
	await _stone()
	await _grass()
	await _whistle()
	await _stop()
	print("walking test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


## Forward only, no mouse: the view follows the bends of the way.
func _way() -> void:
	var ways: Array[Vector2] = _straight_starts(3)
	_check("there are ways", ways.size() > 0, "%d starts" % ways.size())
	for start: Vector2 in ways:
		var yaw: float = _along(start)
		for helped: bool in [false, true]:
			_rig.set("follows_ways", helped)
			_put(_shape.on_ground(start), yaw)
			_rig.set("hand_seen", true)
			_rig.set("idle", 10.0)
			await _wait(0.4)
			Input.action_press(&"move_forward")
			var off: float = 0.0
			var turned: float = 0.0
			var fastest: float = 0.0
			var before: float = _rig.get("yaw")
			var on_way: float = 0.0
			for i: int in 50:
				# Long enough that a slow computer does not look like a jerk.
				await _wait(0.2)
				var at: Vector3 = _player.global_position
				var gap: float = _shape.trodden_distance(at.x, at.z)
				off = maxf(off, gap)
				on_way += 1.0 / 50.0 if gap < 1.3 else 0.0
				var now: float = _rig.get("yaw")
				turned += absf(angle_difference(before, now))
				fastest = maxf(fastest, absf(angle_difference(before, now)) / 0.2)
				before = now
			Input.action_release(&"move_forward")
			var details: String = "%.0f %% on the way, %.1f m off at most, turned %.0f deg, fastest %.0f deg/s" % [on_way * 100.0, off, rad_to_deg(turned), rad_to_deg(fastest)]
			if helped:
				_check("the way leads from %s" % start, on_way > 0.7 and rad_to_deg(fastest) < 45.0, details)
			else:
				print("      without help: ", details)


func _stone() -> void:
	var stones: LooseStones = _player.get_node("LooseStones")
	var start: Vector2 = _straight_starts(1)[0]
	_put(_shape.on_ground(start), _along(start))
	await _wait(0.5)
	var ahead := Vector3(-sin(_along(start)), 0, -cos(_along(start)))
	var at: Vector3 = _player.global_position + ahead * 2.0
	at.y = _shape.height_at(at.x, at.z) + 0.02
	(stones.get("_at") as PackedVector3Array)[0] = at
	var places: PackedVector3Array = stones.get("_at")
	places[0] = at
	stones.set("_at", places)
	var before: int = stones.kicks
	Input.action_press(&"move_forward")
	await _wait(1.6)
	Input.action_release(&"move_forward")
	await _wait(2.5)
	var now: Vector3 = (stones.get("_at") as PackedVector3Array)[0]
	_check("a stone hops ahead and stays on the ground", stones.kicks > before and now.distance_to(at) > 0.8 and (now.y < -100.0 or absf(now.y - _shape.height_at(now.x, now.z)) < 0.1), "%.1f m" % now.distance_to(at))


func _grass() -> void:
	Season.use(&"summer")
	Weather.jump_to(&"clear")
	var hand: GrassHand = _player.get_node("GrassHand")
	var at := Vector3.ZERO
	for i: int in 4000:
		var x: float = fposmod(i * 37.3, 240.0) - 120.0
		var z: float = fposmod(i * 61.7, 240.0) - 120.0
		at = _shape.on_ground(Vector2(x, z))
		if GrassHand.is_high(at) and GrassHand.is_high(_shape.on_ground(Vector2(x, z - 9.0))) and _shape.normal_at(x, z).y > 0.93:
			break
	_put(at, 0.0)
	await _wait(0.4)
	Input.action_press(&"move_forward")
	var most: float = 0.0
	for i: int in 40:
		await _wait(0.1)
		most = maxf(most, maxf((_player.get_node("Body") as Figure).motion.brush.x, (_player.get_node("Body") as Figure).motion.brush.y))
	Input.action_press(&"run")
	await _wait(1.6)
	var motion: FigureMotion = (_player.get_node("Body") as Figure).motion
	_check("a hand brushes the grass, but not while running", most > 0.8 and motion.brush.length() < 0.2 and hand.hand == -1, "%.2f, running %.2f" % [most, motion.brush.length()])
	Input.action_release(&"run")
	Input.action_release(&"move_forward")
	Season.use(&"spring")


func _whistle() -> void:
	var lips: Whistling = _player.get_node("Whistling")
	_put(_shape.on_ground(Vector2(_player.global_position.x, _player.global_position.z)), 0.0)
	await _wait(0.4)
	var echoes: Array[Vector2] = lips.find_echoes(_player.global_position + Vector3.UP * 1.6)
	_check("the slopes answer a whistle", echoes.size() >= 1, str(echoes.map(func(e: Vector2) -> String: return "%.0f m, %.1f s" % [e.y, 2.0 * e.y / 340.0])))
	lips.call_out()
	await _wait(0.8)
	var sense := Surroundings.new()
	sense.person = _player.global_position
	_check("a call frightens a shy animal, not one far away", sense.danger(_player.global_position + Vector3(20, 0, 0), 5.0) and not sense.danger(_player.global_position + Vector3(200, 0, 0), 5.0), "")
	await _wait(1.0)


func _stop() -> void:
	if _shape.rests.is_empty():
		_check("there is a bench", false, "")
		return
	var best := Vector2.ZERO
	for rest: Array in _shape.rests:
		best = rest[0]
		var view: Vector2 = rest[1]
		_put(_shape.on_ground(best + view * 1.4), atan2(-view.x, -view.y))
		break
	_rig.set("hand_seen", true)
	_rig.set("idle", 10.0)
	await _wait(1.0)
	var before: float = (_rig.get_node("Arm") as SpringArm3D).spring_length
	await _wait(12.0)
	var open: float = (_rig.get_node("Arm") as SpringArm3D).spring_length
	Input.action_press(&"move_forward")
	await _wait(3.0)
	Input.action_release(&"move_forward")
	var after: float = _rig.get("_opened")
	_check("a stop opens the view, a step takes it back", open > before + 0.6 and after < 0.15, "%.1f to %.1f m, then %.2f" % [before, open, after])


# --- Helpers ------------------------------------------------------------------

## Places in the middle of a way that goes on for some metres.
func _straight_starts(count: int) -> Array[Vector2]:
	var found: Array[Vector2] = []
	for i: int in 60000:
		var at := Vector2(fposmod(i * 37.31, 400.0) - 200.0, fposmod(i * 91.73, 400.0) - 200.0)
		if _shape.trodden_distance(at.x, at.y) > 0.15 or _shape.normal_at(at.x, at.y).y < 0.94 or _shape.building_distance(at.x, at.y) < 14.0:
			continue
		var yaw: float = _along(at)
		var good: bool = true
		for far: float in [2.0, 4.0, 7.0]:
			good = good and _shape.trodden_distance(at.x - sin(yaw) * far, at.y - cos(yaw) * far) < 0.8
		if good and found.all(func(other: Vector2) -> bool: return other.distance_to(at) > 40.0):
			found.append(at)
			if found.size() == count:
				break
	return found


func _along(at: Vector2) -> float:
	var best: float = 0.0
	var least: float = INF
	for k: int in 72:
		var yaw: float = TAU * k / 72.0
		var cost: float = 0.0
		for far: float in [1.5, 3.0, 4.5, 6.0, 8.0]:
			cost += minf(_shape.trodden_distance(at.x - sin(yaw) * far, at.y - cos(yaw) * far), 3.0)
		if cost < least:
			least = cost
			best = yaw
	return best


func _put(at: Vector3, yaw: float) -> void:
	_player.put_away()
	_player.moves.stop()
	_player.velocity = Vector3.ZERO
	_player.global_position = at + Vector3.UP * 0.05
	_rig.set("yaw", yaw)
	_rig.set("pitch", -0.1)
	_rig.call("snap")


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _check(what: String, good: bool, details: String) -> void:
	print("%s  %s   %s" % ["ok  " if good else "FAIL", what, details])
	if not good:
		_failures += 1
