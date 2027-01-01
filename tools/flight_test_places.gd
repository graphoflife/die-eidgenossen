extends Node
## Travels to every place there is and on from it, see FlightStops. The stops are
## shared out over `parts` tests that may run at the same time; each goes round in
## a circle, so that every stop is a goal and a start. A new place joins by itself.
## Writes what it found for tools/flight_table.tscn.

@export var part: int = 0
@export var parts: int = 24
## Only what earlier runs did not get to, shared out over `parts`.
@export var only_rest: bool = false

const RESULTS: String = "res://.godot/flight/places/"

var _failures: int = 0
var _bad: PackedStringArray = []
var _errors := ErrorCount.new()
var _results: Dictionary = {}
## Runs of the rest never write over each other.
var _began: int = int(Time.get_unix_time_from_system())


func _ready() -> void:
	OS.add_logger(_errors)
	process_mode = Node.PROCESS_MODE_ALWAYS
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	Weather.auto_change = false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(RESULTS))
	var stops: Array[Dictionary] = []
	var all: Array[Dictionary] = FlightStops.all()
	if only_rest:
		var known: Dictionary = known_results()
		all = all.filter(func(stop: Dictionary) -> bool:
			var found: Dictionary = known.get(stop.id, {})
			return found.get("goal", "") != "ok" or not found.has("start"))
	for i: int in all.size():
		if i % parts == part:
			stops.append(all[i])
	if stops.is_empty():
		print("nothing is left to test\nflight test: 0 failure(s)")
		get_tree().quit()
		return
	print("      part %d of %d: %s" % [part + 1, parts, stops.map(func(stop: Dictionary) -> String: return stop.id)])
	# The first one is a goal at the end; the way there begins in the Entlebuch.
	WorldTime.use(1478)
	DayClock.set_hours(9.0)
	Weather.jump_to(&"clear")
	get_tree().change_scene_to_file(Journey.scene_of(&"entlebuch_1478"))
	await get_tree().create_timer(1.0).timeout
	_errors.take()
	stops.append(stops[0])
	for i: int in stops.size():
		await _go(stops[i], i)
	print("flight test: %d failure(s)" % _failures)
	get_tree().quit(_failures)


func _go(stop: Dictionary, number: int) -> void:
	_bad.clear()
	var id: String = stop.id
	var came_from: String = _where()
	var from_land: bool = Flight.can_start(get_tree())
	var leaving: StringName = await _leave_by(FlightStops.LEAVING[(number + part * 3) % FlightStops.LEAVING.size()])
	_note_start(came_from, leaving)
	var old: Node = get_tree().current_scene
	var way: StringName = &"flight" if from_land and stop.point != Vector2.INF else &"clouds"
	var began: int = Time.get_ticks_msec()
	var season: StringName = FlightStops.SEASONS[(number + part) % 4]
	var year: int = stop.year
	match stop.kind:
		&"region":
			if number % 2 == 0:
				Journey.walk({name = "", region = stop.to, middle = stop.point, year = year, season = season, hour = 10.0, weather = &"clear"})
			else:
				season = &""
				Journey.travel(stop.to)
				year = 0
		&"year":
			season = &""
			Journey.go_to(stop.point, stop.year)
		&"card":
			season = StringName(stop.card.season)
			Journey.play(stop.card)
		&"bridge":
			season = BridgeTimes.VISITS[stop.text][1]
			BridgeTimes.show(stop.text)
		&"open", &"border":
			season = &""
			Journey.visit(stop.point, "", stop.year)
		&"scene":
			season = &""
			Journey.travel(stop.to)
		&"title":
			season = &""
			Journey.to_title()
	_check(Journey.is_busy(), "%s: the journey begins" % id)
	await _until_there(id)
	if stop.kind == &"title":
		await _look_at_title(id)
	else:
		_look_around(id, stop, year, season)
	_check(Journey.last_way == way, "%s: goes by %s (%s)" % [id, way, Journey.last_way])
	_check(not is_instance_valid(old), "%s: nothing is left of the old place" % id)
	if stop.kind == &"year":
		_errors_of(id)
		Journey.change_year(stop.then)
		await _until_there(id)
		_check(WorldTime.year == stop.then and Journey.last_way == &"flight", "%s: the other time" % id)
		_look_around(id, {kind = &"open", point = stop.point}, stop.then, &"")
	if stop.kind == &"border":
		await _over_border(id)
	if stop.kind != &"title":
		await _walk(id)
	_errors_of(id)
	print("      %s from %s (%s): %.1f s" % [id, came_from, leaving, (Time.get_ticks_msec() - began) / 1000.0])
	_results[id] = _results.get(id, {})
	_results[id].goal = "ok" if _bad.is_empty() else ", ".join(_bad)
	_results[id].way = String(Journey.last_way)
	_last_id = id
	_save()


var _last_id: String = ""


## Stop -> goal, start, way, of all runs together. A fault counts more than an ok.
static func known_results() -> Dictionary:
	var all: Dictionary = {}
	for file: String in DirAccess.get_files_at(RESULTS):
		var one: Variant = JSON.parse_string(FileAccess.get_file_as_string(RESULTS + file))
		if not one is Dictionary:
			continue
		for id: String in one:
			var known: Dictionary = all.get_or_add(id, {})
			for key: String in one[id]:
				if known.get(key, "ok") == "ok" or key != "goal":
					known[key] = one[id][key]
	return all


func _where() -> String:
	return _last_id if _last_id != "" else "the start"


func _note_start(id: String, leaving: StringName) -> void:
	if _results.has(id):
		_results[id].start = String(leaving)


func _save() -> void:
	var file := FileAccess.open("%s%s%02d.json" % [RESULTS, "rest_%d_" % _began if only_rest else "", part], FileAccess.WRITE)
	file.store_string(JSON.stringify(_results, "\t"))


func _errors_of(id: String) -> void:
	var found: Array[String] = _errors.take()
	_check(found.is_empty(), "%s: no errors%s" % [id, "" if found.is_empty() else ": %d, first %s" % [found.size(), found[0]]])


func _until_there(id: String) -> void:
	var until: int = Time.get_ticks_msec() + 200000
	while Journey.is_busy() and Time.get_ticks_msec() < until:
		await get_tree().process_frame
	_check(not Journey.is_busy(), "%s: one arrives" % id)
	for i: int in 30:
		await get_tree().physics_frame


func _look_at_title(id: String) -> void:
	var title: Node = get_tree().current_scene
	_check(title != null and title.scene_file_path == Journey.TITLE_SCENE, "%s: the title is open" % id)
	var until: int = Time.get_ticks_msec() + 120000
	while not title.stage._ready_now and Time.get_ticks_msec() < until:
		await get_tree().process_frame
	_check(title.stage._ready_now, "%s: its picture stands" % id)


func _look_around(id: String, stop: Dictionary, year: int, season: StringName) -> void:
	var place: Node = get_tree().current_scene
	var player: Player = get_tree().get_first_node_in_group(&"player")
	if place == null or player == null:
		_check(false, "%s: a place with a player" % id)
		return
	var goal: StringName = stop.get("to", &"")
	if goal == &"":
		goal = StringName(stop.card.region) if stop.kind == &"card" and stop.card.has("region") else StringName(Regions.at(stop.point).get("id", &"open"))
	_check(place.scene_file_path == Journey.scene_of(goal), "%s: the right place (%s)" % [id, goal])
	_check(year == 0 or WorldTime.year == year, "%s: the right year (%d)" % [id, WorldTime.year])
	_check(season == &"" or Season.current == season, "%s: the right season (%s)" % [id, Season.current])
	_check(get_tree().get_nodes_in_group(&"player").size() == 1, "%s: one player" % id)
	_check(get_tree().root.get_children().filter(func(node: Node) -> bool: return node is Flight or node is CloudWay or node is FarLand).is_empty(), "%s: the journey is gone" % id)
	_check(player.is_ancestor_of(get_viewport().get_camera_3d()), "%s: the player's camera shows" % id)
	_check(DayClock.running and Prompt.visible and player.can_process(), "%s: time runs, one can play" % id)
	var at: Vector3 = player.global_position
	var shape: TerrainShape = TerrainShape.shared()
	_check(stop.kind == &"border" or not shape.is_wet(at.x, at.z) or at.y > shape.water_level_at(at.x, at.z) + 0.5, "%s: on dry land or a bridge" % id)
	_check(at.y > shape.height_at(at.x, at.z) - 0.6 and at.y < shape.height_at(at.x, at.z) + 6.0, "%s: on the ground (%.1f over it)" % [id, at.y - shape.height_at(at.x, at.z)])
	if shape is TrueShape and stop.kind != &"region" and stop.get("point", Vector2.INF) != Vector2.INF:
		var off: float = (shape as TrueShape).to_swiss(at.x, at.z).distance_to(stop.point)
		_check(off < TerrainShape.HALF * 1.5, "%s: near the goal (%.0f m)" % [id, off])
	if stop.kind == &"card" and stop.card.get("scene", "") == "":
		# A descent has no scene of its own to look at: one stands on the skis at the start.
		var run := get_tree().get_first_node_in_group(&"downhill") as DownhillRun
		_check(run != null and run.skis != null and player.other_way == run.skis, "%s: the descent begins, on skis" % id)
	elif stop.kind == &"card":
		_check(Landscape.running() != null and Landscape.running().card == stop.card, "%s: the landscape runs" % id)


func _walk(id: String) -> void:
	var player: Player = get_tree().get_first_node_in_group(&"player")
	if player == null:
		return
	player.put_at(player.global_position)
	var at: Vector3 = player.global_position
	for way: StringName in [&"move_forward", &"move_back", &"move_left"]:
		Input.action_press(way)
		await get_tree().create_timer(0.7).timeout
		Input.action_release(way)
		if player.global_position.distance_to(at) > 0.4:
			break
	_check(player.global_position.distance_to(at) > 0.4, "%s: the player walks" % id)


## Over the end of the open square, on foot.
func _over_border(id: String) -> void:
	var player: Player = get_tree().get_first_node_in_group(&"player")
	var shape: TrueShape = TerrainShape.shared()
	var edge: float = TerrainShape.HALF - 20.0
	player.put_at(Vector3(edge, shape.height_at(edge, 0.0) + 0.1, 0.0), -PI * 0.5)
	var here: Vector2 = shape.to_swiss(edge, 0.0)
	var until: int = Time.get_ticks_msec() + 20000
	while not Journey.is_busy() and Time.get_ticks_msec() < until:
		await get_tree().process_frame
	_check(Journey.is_busy(), "%s: the next square opens" % id)
	await _until_there(id)
	_check(Journey.last_way == &"clouds", "%s: through mist" % id)
	player = get_tree().get_first_node_in_group(&"player")
	var now: Vector2 = (TerrainShape.shared() as TrueShape).to_swiss(player.global_position.x, player.global_position.z)
	_check(now.distance_to(here) < 60.0, "%s: one stands where one was (%.0f m)" % [id, now.distance_to(here)])


# --- Leaving in the middle of something -----------------------------------------

func _leave_by(how: StringName) -> StringName:
	var player: Player = get_tree().get_first_node_in_group(&"player")
	if player == null or not get_tree().current_scene.has_node(^"Player"):
		return &"menu"
	var place: Node = get_tree().current_scene
	var ground: Vector3 = player.global_position
	match how:
		&"horse":
			var horse := Horse.new()
			horse.position = ground + Vector3(1.5, 0.1, 0)
			place.add_child(horse)
			player.go_by(Riding.new(horse))
		&"skis":
			player.go_by(Skiing.new())
		&"sledge":
			var sledge := HornSledge.new()
			sledge.position = ground + Vector3(0, 0.1, 0)
			place.add_child(sledge)
			player.go_by(Sledging.new(sledge))
		&"ladder":
			var ladder := Ladder.new()
			ladder.position = ground + Vector3(0, 0, -0.4)
			place.add_child(ladder)
			player.go_by(OnLadder.new(ladder, 0.6))
		&"tray":
			var tray := Tray.new()
			tray.position = ground + Vector3(0, 1.0, 0)
			place.add_child(tray)
			player.hands.take(tray)
		&"sitting":
			(player.get_node(^"RestPlaces") as RestPlaces).sit_down()
		&"ship":
			var ship := Nauen.new()
			ship.position = ground + Vector3(0, 0.2, 0)
			place.add_child(ship)
			player.go_by(Helm.new(ship))
		&"rowing boat":
			var boat := RowingBoat.new()
			boat.position = ground + Vector3(0, 0.2, 0)
			place.add_child(boat)
			await get_tree().physics_frame
			boat.board()
	for i: int in 20:
		await get_tree().physics_frame
	_errors.take()
	return how


func _check(good: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if good else "FAIL", what])
	if not good:
		_failures += 1
		_bad.append(what.get_slice(": ", 1))
