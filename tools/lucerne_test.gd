extends Node
## Open tools/lucerne_test.tscn and press F6. Checks streets, bridges, gate,
## mountains, boat and the journey between the two places. The two scenes
## lucerne_test_streets and lucerne_test_journey run one half each.

## Which half to run. Both can run at the same time.
@export_enum("all", "streets", "journey") var part: String = "all"

const TIME_SCALE: float = 3.0

var _player: CharacterBody3D
var _failures: int = 0


func _ready() -> void:
	Season.use(&"spring")
	Weather.auto_change = false
	Engine.time_scale = TIME_SCALE
	Engine.physics_ticks_per_second = int(60 * TIME_SCALE)
	Engine.max_physics_steps_per_frame = 30
	# The journey replaces the current scene, so this test must live beside it.
	await get_tree().process_frame
	get_tree().current_scene = null
	get_tree().change_scene_to_file(Journey.SCENES[&"lucerne"])
	await _arrived()
	if part != "journey":
		_test_land()
		await _follow("walks along the main street", [Vector2(-280, -50.5), Vector2(-200, -52), Vector2(-120, -59), Vector2(-60, -69)])
		await _follow("crosses the chapel bridge", LucernePlan.KAPELLBRUECKE)
		await _follow("crosses the bridge by the mills", LucernePlan.SPREUERBRUECKE)
		await _follow("crosses the open bridge", LucernePlan.REUSSBRUECKE)
		await _follow("crosses the bridge to the church", LucernePlan.HOFBRUECKE)
		await _follow("leaves through the south gate", [Vector2(-170, 100), Vector2(-170, 126), Vector2(-175, 145)])
	if part != "streets":
		await _test_boat()
		await _test_journey()
	print("lucerne test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _arrived() -> void:
	await get_tree().scene_changed
	_player = get_tree().current_scene.get_node("Player")
	await _wait(1.0)


func _test_land() -> void:
	var shape: TerrainShape = TerrainShape.shared()
	_check("many houses", LucernePlan.houses().size() > 250, str(LucernePlan.houses().size()))
	# Swiss coordinates (LV03) of the summits, metres above the sea.
	for peak: Array in [["Pilatus", 661960, 203460, 2128], ["Rigi", 679400, 212170, 1797], ["Stanserhorn", 668700, 197600, 1898]]:
		var highest: float = 0.0
		for z: int in range(-8, 9):
			for x: int in range(-8, 9):
				highest = maxf(highest, shape.compute_height((float(peak[1]) - 666000.0) / 5.0 + x * 10.0, (211600.0 - float(peak[2])) / 5.0 + z * 10.0))
		var real: float = (highest - LucerneShape.LEVEL) * LucerneShape.REAL_SCALE / LucerneShape.EXAGGERATION + LucerneShape.REAL_LAKE
		_check("%s has its real height" % peak[0], absf(real - float(peak[3])) < 60.0, "%.0f of %d m" % [real, peak[3]])


## Runs from point to point; stuck means failed.
func _follow(what: String, points: Array) -> void:
	_player.global_position = TerrainShape.shared().on_ground(points[0], 0.6)
	_player.velocity = Vector3.ZERO
	await _wait(0.5)
	var rig: Node3D = _player.get_node("CameraRig")
	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	var arrived: bool = true
	var lowest: float = INF
	for i: int in range(1, points.size()):
		var left: float = _flat().distance_to(points[i]) / 5.0 * 2.0 + 3.0
		while _flat().distance_to(points[i]) > 1.2 and left > 0.0:
			var way: Vector2 = points[i] - _flat()
			rig.rotation.y = atan2(-way.x, -way.y)
			lowest = minf(lowest, _player.global_position.y)
			left -= get_physics_process_delta_time()
			await get_tree().physics_frame
		arrived = arrived and left > 0.0
	Input.action_release(&"move_forward")
	Input.action_release(&"run")
	_check(what, arrived and lowest > LucerneShape.LEVEL + 0.5, "at %s, lowest %.1f m above the water" % [_flat().round(), lowest - LucerneShape.LEVEL])


func _test_boat() -> void:
	var boat: RowingBoat = get_tree().current_scene.get_node("World/RowingBoat")
	_player.global_position = Vector3(73.6, LucerneShape.LEVEL + 1.4, 59.6)
	await _wait(0.8)
	_check("stands on the landing stage", _player.is_on_floor(), "%.1f m from the boat" % _player.global_position.distance_to(boat.global_position))
	await _tap()
	var start: Vector3 = boat.global_position
	Input.action_press(&"move_forward")
	await _wait(6.0)
	Input.action_release(&"move_forward")
	_check("rows out", boat.global_position.distance_to(start) > 8.0 and _player.global_position.distance_to(boat.global_position) < 1.0, "%.1f m" % boat.global_position.distance_to(start))
	boat.global_position = Vector3(76.5, LucerneShape.LEVEL, 60)
	boat.set("_speed", 0.0)
	await _wait(0.5)
	await _tap()
	await _wait(0.8)
	_check("steps ashore", _player.is_on_floor() and _player.global_position.y > LucerneShape.LEVEL + 0.3 and _player.is_physics_processing(), "%.1f m above the water" % (_player.global_position.y - LucerneShape.LEVEL))


func _test_journey() -> void:
	for place: StringName in [&"entlebuch", &"lucerne"]:
		Journey.travel(place)
		await _arrived()
		await _wait(3.0)
		var post: Node3D = get_tree().current_scene.get_node("World/Signpost")
		_check("arrives in %s" % place, TerrainShape.place == place and _player.is_on_floor() and _player.global_position.distance_to(post.global_position) < 30.0,
				"%.0f m from the signpost" % _player.global_position.distance_to(post.global_position))


## Like a real key press, which arrives at the start of a frame.
func _tap() -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = KEY_E
		event.pressed = pressed
		Input.parse_input_event(event)
		await _wait(0.3)
	await _wait(1.0)


func _flat() -> Vector2:
	return Vector2(_player.global_position.x, _player.global_position.z)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _check(what: String, good: bool, detail: String) -> void:
	print("%s  %s (%s)" % ["ok  " if good else "FAIL", what, detail])
	if not good:
		_failures += 1
