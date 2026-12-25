extends Node
## Open one of the stations_test scenes and press F6. Goes from the boards at
## the start to every place of the test world, starts each exercise with the
## real key, leaves it, starts it again and comes back.

## Places to visit; empty = no travelling, only the list and the boards.
@export var places: Array[StringName] = []

const NEAR_ENOUGH: float = 30.0
## Two boards closer than this could both answer the same key, metres.
const APART: float = 2.4
## Scripts that nobody practises by themselves: bases, and parts of others.
const BASES: Array[String] = ["Skill", "OtherWay"]

var _player: Player
var _ground: PracticeGround
var _failures: int = 0
var _tapped_at: int = -1000


func _ready() -> void:
	var world: Node = (load("res://scenes/dev_world.tscn") as PackedScene).instantiate()
	add_child(world)
	_player = world.get_node("Player")
	_ground = world.get_node("World/PracticeGround")
	await _wait(1.0)
	if places.is_empty():
		_test_list()
		_test_boards()
		await _test_flying()
	for id: StringName in places:
		await _test_place(id)
	print("stations test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


# --- The list -------------------------------------------------------------------------

## Whoever writes a new skill or way to move must give it a place to try it: a
## lane of the lab that names it, or a station on the old practice ground.
func _test_list() -> void:
	var known: Array[String] = []
	for one: Array in PracticeList.EXERCISES:
		for kind: StringName in one[2]:
			known.append(String(kind))
	for lane: String in LabHall.LANES:
		for line: String in FileAccess.get_file_as_string(lane).split("\n"):
			for word: String in _words(line.get_slice("#", 0)):
				known.append(word)
	var missing: Array[String] = []
	var parents: Dictionary = {}
	for info: Dictionary in ProjectSettings.get_global_class_list():
		parents[String(info["class"])] = String(info["base"])
	for kind: String in parents:
		var above: String = parents[kind]
		while parents.has(above) and above not in BASES:
			above = parents[above]
		if above in BASES and kind not in BASES and kind not in known:
			missing.append(kind)
	_check("every skill and way to move has a lane or a station", missing.is_empty() and PracticeList.EXERCISES.size() > 20, ", ".join(missing))



func _words(line: String) -> Array[String]:
	var found: Array[String] = []
	var names := RegEx.create_from_string("[A-Z][A-Za-z0-9]+")
	for one: RegExMatch in names.search_all(line):
		found.append(one.get_string())
	return found


func _test_boards() -> void:
	var all: Array[Node] = _ground.find_children("*", "Station", true, false)
	var close: Array[String] = []
	for i: int in all.size():
		for k: int in i:
			var a := all[i] as Station
			var b := all[k] as Station
			if a.offer != "" and b.offer != "" and a.spot.global_position.distance_to(b.spot.global_position) < APART:
				close.append("%s + %s" % [a.title, b.title])
	_check("no two boards answer at once", close.is_empty(), "%d boards; %s" % [all.size(), ", ".join(close)])


func _test_flying() -> void:
	await _use_board(&"flying")
	_check("flying begins at its board", _player.other_way is Flying, "")
	await _tap(&"put_away")
	_check("and ends with F", _player.other_way == null, "")
	await _wait(3.0)


# --- Places ---------------------------------------------------------------------------

func _test_place(id: StringName) -> void:
	var place: Array = PracticeList.place(id)
	await _use_board(StringName("to_" + id))
	await _wait(1.0)
	var at := Vector2(_player.global_position.x, _player.global_position.z)
	var dry: bool = TerrainShape.shared().water_depth_at(at.x, at.y) < 0.1
	_check("the board leads to: %s" % place[1], at.distance_to(place[3]) < 1.0 and _player.is_on_floor() and dry, "%.1f m off" % at.distance_to(place[3]))
	for one: Array in PracticeList.EXERCISES:
		if one[1] == id:
			await _test_exercise(one)
	await _use_board(StringName("back_" + id))
	await _wait(0.3)
	at = Vector2(_player.global_position.x, _player.global_position.z)
	_check("and back from it", at.distance_to(GuideBoards.START) < 1.0 and Season.current != &"winter", "")


func _test_exercise(one: Array) -> void:
	var id: StringName = one[0]
	var arrival: Vector2 = PracticeList.place(one[1])[3]
	var spot: Vector3 = _spot_of(id)
	var far: float = Vector2(spot.x, spot.z).distance_to(arrival)
	var works: Array[String] = []
	for round: int in 2:
		if round == 1 and one[1] in [&"horse", &"lake", &"fire"]:
			_ground.guide.on_arrival[one[1]].call()
		spot = _spot_of(id)
		await _stand(spot)
		var heard: Array[bool] = [false]
		if one[3] == "":
			(_ground.stations[id] as Station).used.connect(func() -> void: heard[0] = true, CONNECT_ONE_SHOT)
		await _tap(&"interact")
		await _wait(0.4)
		if one[3] == "":
			# The card of the mechanic.
			Pause.close()
			works.append("told" if heard[0] else "silent")
			continue
		var now: Object = _player.skill if _player.skill != null else _player.other_way
		var kind: String = (now.get_script() as Script).get_global_name() if now != null else "nothing"
		if StringName(kind) not in one[2]:
			works.append("got " + kind)
			continue
		await _wait(0.8)
		for i: int in 4:
			if _player.skill == null and _player.other_way == null:
				break
			await _tap(&"put_away")
			for k: int in 18:
				await _wait(0.1)
				if _player.skill == null and _player.other_way == null:
					break
		works.append("ok" if _player.skill == null and _player.other_way == null else "stuck in " + kind)
	_check("  %s: start, leave, start again" % id, works in [["ok", "ok"], ["told", "told"]] and far < NEAR_ENOUGH, "%s, %.0f m from the arrival" % [", ".join(works), far])


## Where one stands to begin.
func _spot_of(id: StringName) -> Vector3:
	match id:
		&"horse":
			var horse: Horse = _ground.find_children("*", "Horse", true, false)[0]
			return horse.global_transform * Vector3(1.1, 0, 0)
		&"nauen":
			return Vector3(LakeYard.JETTY.x + 2.5, LakeBay.LEVEL + 0.6, LakeYard.JETTY.y + 0.6)
		&"seat":
			return TerrainShape.shared().on_ground(Vector2(50.5, -20.0), 0.05)
		&"cold_fire":
			return TerrainShape.shared().on_ground(RestCorner.COLD + Vector2(0.2, 1.1), 0.05)
		&"cup":
			return TerrainShape.shared().on_ground(Vector2(6.0 - 2.25, 28.0 - 0.9), 0.05)
	var station: Station = _ground.stations[id]
	return station.spot.global_position


# --- Tools ------------------------------------------------------------------------------

func _use_board(id: StringName) -> void:
	await _stand((_ground.stations[id] as Station).spot.global_position)
	await _tap(&"interact")
	await _wait(0.2)


func _stand(at: Vector3) -> void:
	_player.on_foot()
	_player.put_away()
	_player.moves.stop()
	_player.velocity = Vector3.ZERO
	_player.global_position = at + Vector3.UP * 0.05
	await _wait(0.45)


func _tap(action: StringName) -> void:
	# Boards rest for a moment of real time, and a test runs faster than that.
	while Time.get_ticks_msec() < _tapped_at + 450:
		await get_tree().process_frame
	_tapped_at = Time.get_ticks_msec()
	await get_tree().physics_frame
	await get_tree().process_frame
	Input.action_press(action)
	await get_tree().physics_frame
	await get_tree().process_frame
	Input.action_release(action)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _check(what: String, good: bool, detail: String) -> void:
	print("%s  %s   %s" % ["ok  " if good else "FAIL", what, detail])
	if not good:
		_failures += 1
