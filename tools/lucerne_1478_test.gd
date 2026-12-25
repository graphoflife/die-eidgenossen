extends Node
## Open tools/lucerne_1478_test.tscn (houses, land, quays),
## lucerne_1478_bridges.tscn or lucerne_1478_gates.tscn and press F6. They can run at the
## same time.

@export_enum("plan", "bridges", "hof", "gates", "streets", "small_town", "journey", "journey_pilatus", "years", "fire", "boat") var part: String = "plan"

const TIME_SCALE: float = 3.0
## So far below the street nobody may ever come on a bridge or a quay.
const LOWEST: float = 0.3

var _player: CharacterBody3D
var _shape: Lucerne1478Shape
var _failures: int = 0


func _ready() -> void:
	Season.use(&"spring")
	Weather.auto_change = false
	Engine.time_scale = TIME_SCALE
	Engine.physics_ticks_per_second = int(60 * TIME_SCALE)
	Engine.max_physics_steps_per_frame = 30
	if part == "plan":
		TerrainShape.use(&"lucerne_1478")
		var start: int = Time.get_ticks_msec()
		_shape = TerrainShape.shared()
		print("land ready after %d ms" % (Time.get_ticks_msec() - start))
		_test_houses()
		_test_quays()
	else:
		await get_tree().process_frame
		get_tree().current_scene = null
		var start: int = Time.get_ticks_msec()
		get_tree().change_scene_to_file(Journey.scene_of(&"lucerne_1478"))
		await get_tree().scene_changed
		print("place ready after %d ms" % (Time.get_ticks_msec() - start))
		_player = get_tree().current_scene.get_node("Player")
		_shape = TerrainShape.shared()
		await _wait(1.0)
		match part:
			"bridges": await _test_bridges()
			"hof": await _follow("crosses the hofbruecke", Array(Plan1478.bridge("hofbruecke")))
			"gates": await _test_gates()
			"streets": await _test_streets(["Kapellgasse", "Weggisgasse"])
			"journey": await _test_journey(&"entlebuch_1478", "World/Signpost")
			"journey_pilatus": await _test_journey(&"pilatus", "World/SignpostPilatus")
			"years": await _test_years(false)
			"fire": await _test_years(true)
			"boat": await _test_boat()
			"small_town": await _walk_all(["Krongasse", "Burgergasse", "Over the brook", "Lower brook bridge", "To the Kriens gate"])
	print("lucerne 1478 test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _test_houses() -> void:
	var houses: Array[Dictionary] = Plan1478.houses()
	_check("about as many houses as the town had", houses.size() > 400 and houses.size() < 640, str(houses.size()))
	var grounds: Array[PackedVector2Array] = []
	var wet: int = 0
	var steep: int = 0
	for house: Dictionary in houses:
		var corners: PackedVector2Array = LucernePlan.corners(house.at, house.size, house.facing)
		var low: float = INF
		var high: float = -INF
		for corner: Vector2 in corners:
			wet += int(_shape.is_wet(corner.x, corner.y, 0.1))
			low = minf(low, _shape.height_at(corner.x, corner.y))
			high = maxf(high, _shape.height_at(corner.x, corner.y))
		steep += int(high - low > 5.0)
		grounds.append(PackedVector2Array(LucernePlan.corners(house.at, (house.size as Vector2) - Vector2(0.4, 0.4), house.facing)))
	_check("no house stands in the water", wet == 0, "%d corners" % wet)
	_check("houses stand on level ground", steep < 8, "%d on more than 5 m of slope" % steep)
	var shared: int = 0
	for i: int in houses.size():
		for k: int in range(i + 1, houses.size()):
			if (houses[i].at as Vector2).distance_to(houses[k].at) < 22.0 and not Geometry2D.intersect_polygons(grounds[i], grounds[k]).is_empty():
				shared += 1
	_check("no house stands in another", shared == 0, str(shared))
	var blocked: int = 0
	for street: Array in Plan1478.streets():
		for at: Vector2 in GradedWay.even_steps(GradedWay.round_off(street[2]), 2.0):
			for ground: PackedVector2Array in grounds:
				if Geometry2D.is_point_in_polygon(at, ground):
					blocked += 1
					print("      a house in the %s at %s" % [street[0], at])
	_check("no house stands in a street", blocked == 0, str(blocked))


## Along both banks in the town: a high wall, and the street behind is dry.
func _test_quays() -> void:
	var low: int = 0
	var seen: int = 0
	for bank: String in ["right_bank", "left_bank"]:
		for at: Vector2 in GradedWay.even_steps(Plan1478.line(bank), 5.0):
			if _shape.town_distance(at.x, at.y) > 5.0 or _shape.lake_distance(at.x, at.y) < -1.0:
				continue
			seen += 1
			var out := Vector2.ZERO
			for k: int in 8:
				var spot: Vector2 = at + Vector2.from_angle(k * TAU / 8.0) * 2.5
				if _shape.lake_distance(spot.x, spot.y) > _shape.lake_distance(at.x + out.x, at.y + out.y):
					out = spot - at
			low += int(_shape.height_at(at.x + out.x, at.y + out.y) < 1.2)
	_check("the quays lie high above the water", seen > 100 and low * 20 < seen, "%d of %d low" % [low, seen])


func _test_bridges() -> void:
	for bridge: String in ["kapellbruecke", "spreuerbruecke", "reussbruecke"]:
		await _follow("crosses the %s" % bridge, Array(Plan1478.bridge(bridge)))
	await _follow("walks between the mill lanes", Array(Plan1478.street("Vordere Muehlengasse")))
	await _follow("walks around the chapel", Array(Plan1478.street("Behind the chapel")))


func _test_gates() -> void:
	for gate: Array in Plan1478.PLAN.data.gates:
		if gate[0] == "Water gate":
			continue
		var way: PackedVector2Array = Plan1478.points(gate[4])
		await _follow("passes the %s" % gate[0], [way[0], Vector2(gate[1], gate[2]), way[1]])


## To Entlebuch or the Pilatus and back.
func _test_journey(there: StringName, back_at: String) -> void:
	for step: Array in [[there, "World/Signpost"], [&"lucerne_1478", back_at]]:
		Journey.travel(step[0])
		await _arrived()
		var post: Node3D = get_tree().current_scene.get_node(step[1])
		var away: float = _player.global_position.distance_to(post.global_position)
		_check("arrives in %s beside its signpost" % step[0], TerrainShape.place == step[0] and _player.is_on_floor() and away < 30.0, "%.0f m" % away)
	_check("every signpost leads to a place that exists", _lost_signs().is_empty(), str(_lost_signs()))


## The years of the chapel bridge.
## Up to our story, or the fire of 1993 and after.
func _test_years(late: bool) -> void:
	for text: String in BridgeTimes.VISITS:
		if (int(BridgeTimes.VISITS[text][0]) > 1478) != late:
			continue
		BridgeTimes.show(text)
		await _arrived()
		_check("bridge: %s" % text, WorldTime.year == int(BridgeTimes.VISITS[text][0]) and get_tree().current_scene.scene_file_path.contains("lucerne") and _player.is_on_floor() and _player.global_position.y > 0.2,
				"year %d, %.1f m above the lake" % [WorldTime.year, _player.global_position.y])


func _arrived() -> void:
	while Journey.is_busy():
		await get_tree().process_frame
	_player = get_tree().current_scene.get_node("Player")
	await _wait(2.0)


func _test_streets(streets: Array[String]) -> void:
	await _follow("walks up to the Schirmer gate and out", [Vector2(-126, -258), Vector2(-102, -282), Vector2(-106, -290), Vector2(-110, -298), Vector2(-117, -314)])
	await _walk_all(streets)


func _walk_all(streets: Array[String]) -> void:
	for called: String in streets:
		await _follow("walks through the %s" % called, Array(Plan1478.street(called)))


## Runs from point to point; stuck means failed.
func _follow(what: String, points: Array) -> void:
	# On top of what lies there: the end of a bridge is above the ground.
	var from: Vector3 = _shape.on_ground(points[0], 2.4)
	var down := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 4.0)
	down.exclude = [_player.get_rid()]
	var hit: Dictionary = _player.get_world_3d().direct_space_state.intersect_ray(down)
	_player.global_position = (hit.position if not hit.is_empty() else from) + Vector3.UP * 0.3
	_player.global_position.y = maxf(_player.global_position.y, 1.6)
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
	_check(what, arrived and lowest > LOWEST, "at %s, lowest %.1f m above the water" % [_flat().round(), lowest])


func _flat() -> Vector2:
	return Vector2(_player.global_position.x, _player.global_position.z)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _check(what: String, good: bool, detail: String) -> void:
	print("%s  %s (%s)" % ["ok  " if good else "FAIL", what, detail])
	if not good:
		_failures += 1


## Signposts of all places that lead nowhere.
func _lost_signs() -> PackedStringArray:
	var found: PackedStringArray = []
	for file: String in ResourceLoader.list_directory("res://scenes"):
		if not file.ends_with(".tscn"):
			continue
		var state: SceneState = (load("res://scenes/" + file) as PackedScene).get_state()
		for node: int in state.get_node_count():
			for i: int in state.get_node_property_count(node):
				if state.get_node_property_name(node, i) == &"leads_to" and not ResourceLoader.exists(Journey.scene_of(state.get_node_property_value(node, i))):
					found.append(file)
	if not ResourceLoader.exists(Journey.scene_of((load("res://scripts/travel/signpost.gd") as GDScript).get_property_default_value(&"leads_to"))):
		found.append("signpost.gd")
	return found


## Gets in from the landing stage, rows out, comes back and steps ashore.
func _test_boat() -> void:
	var boat: RowingBoat = get_tree().current_scene.get_node("World/RowingBoat")
	var home: Transform3D = boat.global_transform
	# The landing stage lies west of the boat.
	_player.global_position = home.origin + Vector3(-3.2, 2.0, 0.0)
	_player.velocity = Vector3.ZERO
	await _wait(0.8)
	_check("stands beside the boat", _player.is_on_floor(), "%.1f m from it" % _player.global_position.distance_to(home.origin))
	await _press(&"interact")
	Input.action_press(&"move_forward")
	await _wait(6.0)
	Input.action_release(&"move_forward")
	_check("rows out", boat.global_position.distance_to(home.origin) > 8.0 and _player.global_position.distance_to(boat.global_position) < 1.0, "%.1f m" % boat.global_position.distance_to(home.origin))
	boat.global_transform = home
	boat.set("_speed", 0.0)
	await _wait(0.5)
	await _press(&"interact")
	await _wait(0.8)
	var above: float = _player.global_position.y - _shape.water_level_at(home.origin.x, home.origin.z)
	_check("steps ashore", _player.is_on_floor() and above > 0.2 and _player.is_physics_processing(), "%.1f m above the water" % above)


## Like a real key press, which arrives at the start of a frame.
func _press(action: StringName) -> void:
	for pressed: bool in [true, false]:
		var key := InputEventAction.new()
		key.action = action
		key.pressed = pressed
		Input.parse_input_event(key)
		await _wait(0.2)
