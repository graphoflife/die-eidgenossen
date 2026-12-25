extends Node
## Travels between modelled places as a player does and checks what is left
## behind and what one finds. Works with --headless.

@export var from: StringName = &"entlebuch_1478"
## One journey after the other.
@export var ways: Array[StringName] = [&"lucerne_1478", &"entlebuch_1478"]
@export var year: int = 1478
## Ends with a step to a landmark of the same place.
@export var landmark: bool = true
## Starts each journey at the signpost that leads there, with the button of a controller.
@export var by_sign: bool = false
## Memory may grow by so much between the second visit of a place and the last, megabytes.
@export var may_grow: float = 12.0

## Parts that must hold the same, however the place was opened.
const PARTS: Array[String] = ["World/Forest", "World/Rocks", "World/Hamlet", "World/Folk", "World/TrailMarks", "World/Finds", "World/TownHouses", "World/TownWalls", "World/Landmarks", "World/Quays", "World/Townsfolk", "World/LakeBoats", "World/FarTowns", "World/Terrain"]

var _failures: int = 0
var _errors := ErrorCount.new()
var _opened: Dictionary = {}
var _memory: Dictionary[StringName, Array] = {}


func _ready() -> void:
	OS.add_logger(_errors)
	process_mode = Node.PROCESS_MODE_ALWAYS
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	WorldTime.use(year)
	DayClock.set_hours(9.0)
	Weather.jump_to(&"clear")
	get_tree().change_scene_to_file(Journey.scene_of(from))
	await get_tree().create_timer(1.5).timeout
	_check_errors("%s opened directly" % from)
	_opened = _count(get_tree().current_scene)
	for to: StringName in ways:
		await _go(to)
	if landmark:
		await _step_over()
	if _errors.of_stand_in() > 0:
		print("      %d errors of the stand-in for the graphics card, not counted" % _errors.of_stand_in())
	print("flight test: %d failure(s)" % _failures)
	get_tree().quit(_failures)


func _check_errors(where: String) -> void:
	var found: Array[String] = _errors.take()
	_check(found.is_empty(), "%s: no errors of the engine or of scripts%s" % [where, "" if found.is_empty() else ": %d, first %s" % [found.size(), found[0]]])


func _go(to: StringName) -> void:
	var old: Node = get_tree().current_scene
	var came_from: StringName = TerrainShape.place
	var worst: float = 0.0
	var last: int = Time.get_ticks_usec()
	if by_sign:
		await _use_sign(to)
	else:
		Journey.travel(to)
	_check(Journey.flight != null, "%s: a flight begins" % to)
	var small_view: bool = false
	while Journey.is_busy():
		await get_tree().process_frame
		if is_instance_valid(Journey.flight) and Journey.flight.stage == 2 and Journey.flight._far_land != null:
			small_view = small_view or not Journey.flight._far_land._land.is_big_map() or Journey.flight._far_land._land != Journey.flight._land
		var now: int = Time.get_ticks_usec()
		worst = maxf(worst, (now - last) / 1000.0)
		last = now
	await get_tree().create_timer(0.5).timeout
	_check(not small_view, "%s: the big map lies below, the same as under the line" % to)
	_check((TerrainShape.shared() as TrueShape).land.is_big_map() == not Regions.find(to).has("fine"), "%s: stands on its own land" % to)
	var place: Node = get_tree().current_scene
	_check(TerrainShape.place == to and place != null and place.scene_file_path == Journey.scene_of(to), "%s: the right place is open" % to)
	_check(not is_instance_valid(old), "%s: nothing is left of the old place" % to)
	_check(get_tree().get_nodes_in_group(&"player").size() == 1, "%s: one player" % to)
	var flights: Array = get_tree().root.get_children().filter(func(node: Node) -> bool: return node is Flight or node is FarLand)
	_check(flights.is_empty(), "%s: the flight is gone" % to)
	var player: Player = get_tree().get_first_node_in_group(&"player")
	var at: Vector3 = player.global_position
	var shape: TerrainShape = TerrainShape.shared()
	_check(not shape.is_wet(at.x, at.z) and absf(at.y - shape.height_at(at.x, at.z)) < 0.6, "%s: on dry ground (%.1f %.1f %.1f)" % [to, at.x, at.y, at.z])
	var arrival: Vector3 = (place.get(&"arrivals") as Dictionary).get(came_from, place.get(&"arrival"))
	_check(Vector2(at.x, at.z).distance_to(Vector2(arrival.x, arrival.y)) < 8.0, "%s: where the road arrives" % to)
	_check(get_viewport().get_camera_3d() == player.get_node(^"CameraRig/Arm/Camera"), "%s: the player's camera shows" % to)
	_check(DayClock.hours > DayClock.sunrise() and DayClock.hours < DayClock.sunset() and DayClock.running, "%s: by day (%s)" % [to, DayClock.as_text()])
	Input.action_press(&"move_forward")
	await get_tree().create_timer(1.0).timeout
	Input.action_release(&"move_forward")
	_check(player.global_position.distance_to(at) > 0.5, "%s: the player walks" % to)
	_check_errors("%s" % to)
	print("      longest frame %.0f ms, memory %.0f MB" % [worst, _megabytes()])
	if to == from and not _opened.is_empty():
		_compare(_count(place))
	_remember(to)


func _use_sign(to: StringName) -> void:
	var player: Player = get_tree().get_first_node_in_group(&"player")
	var post: Node3D = null
	for node: Node in get_tree().current_scene.get_node(^"World/Signs").get_children():
		if node.get(&"leads_to") == to:
			post = node as Node3D
	_check(post != null, "%s: a signpost leads there" % to)
	if post == null:
		return
	var shape: TerrainShape = TerrainShape.shared()
	var beside: Vector2 = Vector2(post.global_position.x + 1.4, post.global_position.z)
	player.global_position = shape.on_ground(beside, 0.1)
	await get_tree().create_timer(0.6).timeout
	var spot: Interactable = post.find_children("*", "Interactable", true, false)[0]
	_check(tr(spot.text) != spot.text, "%s: the post says \"%s\"" % [to, tr(spot.text)])
	for event: InputEvent in InputMap.action_get_events(&"interact"):
		if event is InputEventJoypadButton:
			for down: bool in [true, false]:
				var press := event.duplicate() as InputEventJoypadButton
				press.device = 0
				press.pressed = down
				Input.parse_input_event(press)
				for i: int in 3:
					await get_tree().process_frame
			return
	_check(false, "a controller has a button to use things")


func _compare(flown: Dictionary) -> void:
	for part: String in _opened:
		_check(_opened[part] == flown.get(part), "%s holds the same as when opened directly%s" % [part, "" if _opened[part] == flown.get(part) else ": %s, now %s" % [_opened[part], flown.get(part)]])


## Compares each visit with the second one: the first fills what is kept.
func _remember(to: StringName) -> void:
	_memory.get_or_add(to, []).append(_megabytes())
	var visits: Array = _memory[to]
	if visits.size() > 2:
		_check(visits[-1] - visits[1] < may_grow, "%s: memory stays (%s MB)" % [to, visits.map(func(it: float) -> int: return roundi(it))])


func _megabytes() -> float:
	return OS.get_static_memory_usage() / 1048576.0


## A landmark of the place one stands in: no loading.
func _step_over() -> void:
	var place: Node = get_tree().current_scene
	var shape: TrueShape = TerrainShape.shared()
	Journey.go_to(shape.to_swiss(120.0, 60.0), 0, 15.0)
	while Journey.is_busy():
		await get_tree().process_frame
	var player: Player = get_tree().get_first_node_in_group(&"player")
	_check(get_tree().current_scene == place, "landmark: the place stays")
	_check(Vector2(player.global_position.x, player.global_position.z).distance_to(Vector2(120, 60)) < 40.0, "landmark: one stands there")
	_check(absf(DayClock.hours - 15.0) < 0.3, "landmark: at the chosen hour")


## Plants that are only put up around the camera.
static func _follows_camera(node: Node, below: Node) -> bool:
	while node != below:
		if node is PlantCells:
			return true
		node = node.get_parent()
	return below is PlantCells


static func _count(place: Node) -> Dictionary:
	var all: Dictionary = {}
	for path: String in PARTS:
		var part: Node = place.get_node_or_null(path)
		if part == null:
			continue
		var sums: Dictionary[String, int] = {}
		for node: Node in part.find_children("*", "", true, false):
			if _follows_camera(node, part):
				continue
			var kind: String = node.get_class()
			if kind in ["MeshInstance3D", "MultiMeshInstance3D", "CollisionShape3D", "StaticBody3D"]:
				sums[kind] = sums.get(kind, 0) + 1
			if node is MultiMeshInstance3D and (node as MultiMeshInstance3D).multimesh != null:
				sums["planted"] = sums.get("planted", 0) + (node as MultiMeshInstance3D).multimesh.instance_count
		all[path] = sums
	return all


func _check(good: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if good else "FAIL", what])
	_failures += 0 if good else 1
