extends Node
## Open tools/turn_back_test.tscn and press F6. Over the end of a place, back, and out again at once, as the jet does
## in a bend: the woods that are being cleared away must not be used again. Then at full speed towards the end of all
## land: the jet comes round by itself. Works with --headless.

@export var start: StringName = &"lauberhorn_2026"
@export var times: int = 4
## Swiss coordinates near the end of the land, and the way out.
@export var near_end := Vector2(1318000, 180000)
@export var out_seconds: float = 25.0

var _failures: int = 0
var _errors := ErrorCount.new()


func _ready() -> void:
	OS.add_logger(_errors)
	Options.for_tools = true
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	WorldTime.use(2026)
	Season.use(&"summer")
	get_tree().change_scene_to_file(Journey.scene_of(start))
	await get_tree().create_timer(3.0).timeout
	_errors.take()
	var stream: WorldStream = Journey.stream
	stream.is_on = true
	var player := get_tree().get_first_node_in_group(&"player") as Player
	var jet := Jet.new()
	OwnJet.of(player).take(jet)
	player.get_parent().add_child(jet)
	jet.put_at(player.global_position + Vector3.UP * 400.0, 0.0)
	jet.flying = true
	player.go_by(jet.taken_by())
	var stood: int = 0
	for i: int in times:
		while stream.state != WorldStream.State.LEAVING:
			stream.leave()
			await get_tree().process_frame
		for k: int in 3:
			await get_tree().process_frame
		stream._turn_back()
		stream.leave()
		for k: int in 90:
			await get_tree().process_frame
		stood += int(is_instance_valid(stream.land.squares) or stream.state == WorldStream.State.HOME)
		if stream.state == WorldStream.State.LEAVING:
			stream._turn_back()
	var said: Array = _errors.take()
	_check("out, back and out at once", stood == times and said.is_empty(), "%d of %d, %s" % [stood, times, said.slice(0, 2)])
	await _to_the_end(jet)
	print("turn back test: %d failure(s)" % _failures)
	Journey.farewell.quit(1 if _failures > 0 else 0)


func _to_the_end(jet: Jet) -> void:
	var shape := TerrainShape.shared() as TrueShape
	var at: Vector2 = shape.from_swiss(near_end)
	var country := jet.room._country() as Rect2
	jet.put_at(Vector3(at.x, shape.height_at(at.x, at.y) + 1500.0, at.y), -PI * 0.5)
	jet.flying = true
	jet.pace = jet.burns
	Input.action_press(&"run")
	var nearest: float = INF
	for i: int in int(out_seconds * Engine.physics_ticks_per_second):
		await get_tree().physics_frame
		shape = TerrainShape.shared() as TrueShape
		var spot: Vector2 = shape.to_swiss(jet.global_position.x, jet.global_position.z)
		var inside: Vector2 = (spot - country.position).min(country.end - spot)
		nearest = minf(nearest, minf(inside.x, inside.y))
	Input.action_release(&"run")
	_check("round before the end of the country", nearest > 0.0, "nearest %.0f m at %.0f km/h" % [nearest, jet.velocity.length() * 3.6])


func _check(what: String, good: bool, says: String) -> void:
	_failures += int(not good)
	print("%s  %s  %s" % ["ok  " if good else "FAIL", what, says])
