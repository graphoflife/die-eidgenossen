extends Node
## Whoever has arrived and stands still stays where they are: no next place is built, the place keeps its name, and
## nobody is moved. In every place of the map, at the arrival and at each other way in that lies near the end.
## Works with --headless; --fixed-fps 60 makes it quick.

## The places are shared out among this many scenes, and this is the number of this one.
@export var parts: int = 1
@export var part: int = 0
@export var stands: float = 10.0
## Ways in nearer to the end than this are tried one by one, metres.
@export var near_end: float = 160.0

var _failures: int = 0
var _errors := ErrorCount.new()


func _ready() -> void:
	OS.add_logger(_errors)
	Options.for_tools = true
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	DayClock.set_hours(11.0)
	var ids: Array[String] = ["open"]
	for region: Dictionary in Regions.all():
		if ResourceLoader.exists(Journey.scene_of(StringName(region.id))):
			ids.append(region.id)
	for i: int in ids.size():
		if i % parts == part:
			await _arrive(StringName(ids[i]))
	print("stand still test: %d failure(s)" % _failures)
	Journey.farewell.quit(_failures)


func _arrive(id: StringName) -> void:
	var region: Dictionary = Regions.find(id)
	WorldTime.use(int(region.get("from", region.get("to", 1478))))
	Journey.came_from = &"somewhere"
	get_tree().change_scene_to_file(Journey.scene_of(id))
	await get_tree().scene_changed
	await get_tree().physics_frame
	await _stand(id, "arrived")
	var place: Node = get_tree().current_scene
	var ways: Dictionary = place.get(&"arrivals") if place.get(&"arrivals") != null else {}
	var player := get_tree().get_first_node_in_group(&"player") as Player
	for from: StringName in ways:
		var way_in: Vector3 = ways[from]
		if TerrainShape.HALF - maxf(absf(way_in.x), absf(way_in.y)) < near_end:
			player.put_at(TerrainShape.shared().on_ground(Vector2(way_in.x, way_in.y), 0.1), deg_to_rad(way_in.z))
			for edge: Node in place.find_children("*", "WorldEdge", true, false):
				edge.set(&"_arrived_for", 0.0)
			await _stand(id, "in from %s" % from)


func _stand(id: StringName, how: String) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	var scene: Node = get_tree().current_scene
	var from: Vector3 = player.global_position
	var to_end: float = TerrainShape.HALF - maxf(absf(from.x), absf(from.z))
	var stayed: float = 0.0
	var left: bool = false
	var other_name: bool = false
	# Several years of a town share one scene and one name.
	var called: StringName = TerrainShape.place
	while stayed < stands:
		await get_tree().physics_frame
		stayed += 1.0 / Engine.physics_ticks_per_second
		left = left or Journey.stream.is_away() or Journey.is_busy() or get_tree().current_scene != scene
		other_name = other_name or TerrainShape.place != called
	var moved: float = Vector2(player.global_position.x - from.x, player.global_position.z - from.z).length()
	var said: Array = _errors.take()
	_check(not left and not other_name and moved < 1.5 and said.is_empty(), "%s, %s, %.0f m from the end: %.0f s later still there (moved %.2f m)%s%s%s" % [
			id, how, to_end, stands, moved, ", the next place BEGINS" if left else "", ", another NAME" if other_name else "", "" if said.is_empty() else ", " + str(said).left(200)])


func _check(fine: bool, what: String) -> void:
	print(("ok    " if fine else "FAIL  ") + what)
	_failures += int(not fine)
