extends Node
## Open tools/edge_ways_test.tscn and press F6. The ways that cannot change place at once: on a ladder at
## the very end of a place, in a scene that holds the player, and in the air over a modelled region.
## No journey, no cloud, and afterwards one simply goes on.

@export var at := Vector2(668600, 233500)
@export var waits: float = 12.0

var _failed: int = 0
var _busy: int = 0


func _ready() -> void:
	Options.for_tools = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	WorldTime.use(2026)
	Weather.auto_change = false
	await _open(at)
	var stream: WorldStream = Journey.stream
	var who: Player = _player()
	var place: Node = get_tree().current_scene
	var ladder := Ladder.new(6.0)
	ladder.position = _ground(Vector2(0.0, TerrainShape.HALF - 4.0))
	place.add_child(ladder)
	who.put_at(ladder.position)
	who.go_by(OnLadder.new(ladder, 1.0))
	await _wait(waits)
	print("      on the ladder: %s %s" % [WorldStream.State.keys()[stream.state], stream.doing])
	_check(_busy == 0 and who == _player() and who.other_way is OnLadder and get_tree().current_scene == place, "on the ladder nothing changes")
	who.on_foot()
	who.set_physics_process(false)
	await _wait(waits)
	_check(_busy == 0 and get_tree().current_scene == place, "nor while a scene holds the player")
	who.set_physics_process(true)
	var gone: float = 0.0
	while stream.arrived == 0 and gone < 60.0:
		who.led = Vector3(0, 0, 1)
		who.velocity = Vector3(0, who.velocity.y, 6.0)
		gone += get_process_delta_time()
		await _wait(0.0)
	who = _player()
	who.led = Vector3.ZERO
	_check(stream.arrived == 1 and _busy == 0, "then one walks on into the next place, after %.0f s" % gone)

	var region: Dictionary = Regions.find(&"lauberhorn_2026")
	await _open(Vector2(region.middle[0], region.middle[1]))
	stream = Journey.stream
	who = _player()
	who.put_at(_ground(Vector2.ZERO) + Vector3.UP * 400.0)
	who.go_by(Flying.new())
	var began: Vector2 = (TerrainShape.shared() as TrueShape).to_swiss(0.0, 0.0)
	var started_in: StringName = TerrainShape.place
	var over: StringName = Regions.at(began, 90.0).get("id", &"")
	gone = 0.0
	var away: bool = false
	while gone < waits:
		who.velocity = Vector3(30.0, 0.0, 0.0)
		gone += get_process_delta_time()
		await _wait(0.0)
		away = away or stream.is_away()
	_check(over == &"lauberhorn_2026" and started_in == &"open", "began in open land (%s) inside a region (%s)" % [started_in, over])
	_check(_busy == 0 and who == _player() and who.other_way is Flying, "a flier over a region flies on")
	_check(away, "the open place lets them go")
	print("edge ways test: %d failure(s)" % _failed)
	Journey.farewell.quit()


func _open(point: Vector2) -> void:
	OpenShape.choose(point)
	get_tree().change_scene_to_file(Journey.scene_of(&"open"))
	await get_tree().scene_changed
	await get_tree().create_timer(6.0).timeout


func _wait(seconds: float) -> void:
	var gone: float = 0.0
	while true:
		await get_tree().process_frame
		_busy += int(Journey.is_busy())
		gone += get_process_delta_time()
		if gone >= seconds:
			return


func _ground(spot: Vector2) -> Vector3:
	return TerrainShape.shared().on_ground(spot, 0.1)


func _player() -> Player:
	return get_tree().get_first_node_in_group(&"player") as Player


func _check(good: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if good else "FAIL", what])
	_failed += int(not good)
