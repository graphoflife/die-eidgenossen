extends Node
## Slow and low beside a modelled place, not over it: it stays in sight. Whoever lands there gets the ground of an open
## place, once; whoever takes off again and flies to the modelled one finds it.

@export var region: StringName = &"lucerne_1478"
@export var year: int = 1478
@export var from := Vector2(660500, 209500)
## About 950 m outside of its end.
@export var beside := Vector2(664500, 210500)
@export var over: float = 110.0
@export var limit: float = 265.0

var _failures: int = 0
var _errors := ErrorCount.new()
var _stream: WorldStream
var _at: Vector2


func _ready() -> void:
	OS.add_logger(_errors)
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -50
	Options.for_tools = true
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	WorldTime.use(year)
	Season.use(&"summer")
	DayClock.set_hours(12.0)
	Weather.auto_change = false
	Weather.jump_to(&"clear")
	_stream = Journey.stream
	OpenShape.choose(from)
	get_tree().change_scene_to_file(Journey.scene_of(&"open"))
	await get_tree().create_timer(3.0).timeout
	_errors.take()
	_at = from
	Flying.toggle(_player())
	await _go(beside, 40.0, 200.0, func() -> bool: return false)
	_check("it is seen from beside", _is_seen(), _where())
	var gone: Array[int] = [0]
	await _go(beside, 0.0, 25.0, func() -> bool:
		gone[0] += int(not _is_seen())
		return false)
	_check("it stays while one hovers there", gone[0] == 0, "%d pictures without it" % gone[0])
	Input.action_press(&"put_away")
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release(&"put_away")
	await _until(func() -> bool: return not _stream.is_away() and _player().other_way == null)
	_check("landed in an open place", TerrainShape.place == &"open" and _player().other_way == null, _where())
	var stood: Player = _player()
	var began_again: Array[bool] = [false]
	for i: int in 600:
		await get_tree().physics_frame
		began_again[0] = began_again[0] or _stream.is_away()
	_check("it stays the same place", not began_again[0] and is_instance_valid(stood) and stood == _player(), _where())
	var at: Vector3 = _player().global_position
	var feet: float = at.y - TerrainShape.shared().height_at(at.x, at.z)
	_check("on the ground", absf(feet) < 1.0, "%.2f m over it" % feet)
	_at = (TerrainShape.shared() as TrueShape).to_swiss(at.x, at.z)
	Flying.toggle(_player())
	var middle: Vector2 = Regions.find(region).middle
	await _go(middle, 30.0, 200.0, func() -> bool: return TerrainShape.place == region and not _stream.is_away())
	_check("taken off again: it is there and takes over", TerrainShape.place == region and not _stream.is_away(), _where())
	_check("always one player", get_tree().get_nodes_in_group(&"player").size() == 1, "")
	_check("no errors", _errors.take().is_empty(), "")
	print("from afar beside test: %d failure(s)" % _failures)
	Journey.farewell.quit(1 if _failures > 0 else 0)


## Straight to a point, or standing there with speed 0, until `done` or so many seconds of the game are over.
func _go(to: Vector2, speed: float, seconds: float, done: Callable) -> void:
	var left: float = seconds
	while left > 0.0 and not done.call() and Time.get_ticks_msec() < limit * 1000.0:
		await get_tree().process_frame
		var who: Player = _player()
		if who == null or not who.other_way is Flying:
			_check("in flight", false, _where())
			return
		var delta: float = get_process_delta_time()
		left -= delta
		if speed > 0.0 and _at.distance_to(to) < 1.0:
			return
		var way: Vector2 = (to - _at).normalized() if speed > 0.0 else Vector2.ZERO
		_at = _at.move_toward(to, speed * delta)
		var land: TrueShape = _stream.land_now()
		var there: Vector2 = land.from_swiss(_at)
		who.global_position = Vector3(there.x, land.height_at(there.x, there.y) + over, there.y)
		(who.other_way as Flying)._flight = Vector3(way.x, 0.0, -way.y) * speed
		who.velocity = Vector3(way.x, 0.0, -way.y) * speed


func _until(done: Callable) -> void:
	while not done.call() and Time.get_ticks_msec() < limit * 1000.0:
		await get_tree().process_frame


func _is_seen() -> bool:
	return _stream.is_shown() and _stream.from_afar().get("id", "") == String(region) or TerrainShape.place == region


func _where() -> String:
	return "%s, %s %s, %.0f s" % [TerrainShape.place, WorldStream.State.keys()[_stream.state], _stream.doing, Time.get_ticks_msec() / 1000.0]


func _player() -> Player:
	return get_tree().get_first_node_in_group(&"player") as Player


func _check(what: String, good: bool, how: String) -> void:
	_failures += int(not good)
	print("%s  %s  (%s)" % ["ok  " if good else "FAIL", what, how])
