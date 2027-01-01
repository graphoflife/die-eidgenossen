extends Node
## Open tools/quest_test.tscn and press F6; also with --headless --fixed-fps 60.
## Packages: every one in the project is in order, broken ones are refused in
## plain words and never stop the game, and the ski race can be raced to its end.

## quest_test_race.tscn: the race without its gates, and given up.
@export var second_race: bool = false
## quest_test_threads.tscn: people, facts and going on, instead of files and race.
@export var threads: bool = false

const BROKEN: String = "user://quest_test/"

var _failures: int = 0
var _player: Player
var _run: QuestRun
var _pilot := SkiPilot.new()
## Physics frame when the place was there; loading is not play.
var _began: int = 0


func _ready() -> void:
	if not threads and not second_race:
		_test_files()
	get_parent().remove_child.call_deferred(self)
	await get_tree().process_frame
	_play.call_deferred(Engine.get_main_loop() as SceneTree)


func _check(what: String, good: bool, details: String = "") -> void:
	print("%s  %s   %s" % ["ok  " if good else "FAIL", what, details])
	_failures += 0 if good else 1


# --- Files ----------------------------------------------------------------------

func _test_files() -> void:
	var errors := PackedStringArray()
	for package: Dictionary in Packages.all():
		errors.append_array(package.errors)
		for quest: Dictionary in package.quests:
			errors.append_array(quest.errors)
	_check("our own packages are in order", errors.is_empty() and not Packages.all().is_empty(), "\n      ".join(errors))
	var card: Dictionary = Cards.find("practice_ski_race/against_the_clock")
	_check("the race stands in the list of missions", not card.is_empty() and card.status == 1 and card.scene == Packages.SCENE, "")
	var good: Dictionary = card.quest
	# What is broken, and a word the answer must hold.
	var cases: Array = [
		["no_way", func(q: Dictionary) -> void: q.steps.ride.done = "hom", "hom"],
		["wrong_do", func(q: Dictionary) -> void: q.steps.ride.do = "teleport", "must be one of: race, talk, arrive, look, wait"],
		["typing", func(q: Dictionary) -> void: q.steps.ride.cours = "slope", "cours"],
		["no_german", func(q: Dictionary) -> void: q.erase("text_de"), "text_de"],
		["no_place", func(q: Dictionary) -> void: q.begins.place = "atlantis", "atlantis"],
		["wrong_year", func(q: Dictionary) -> void: q.begins.merge({place = "goldau_1807", year = 1478}, true), "1478"],
		["gate_behind", func(q: Dictionary) -> void: q.courses.slope.gates[3] = [9000, 0], "gate"],
		["one_point", func(q: Dictionary) -> void: q.courses.slope.line = [[1, 2]], "line"],
		["words_as_numbers", func(q: Dictionary) -> void: q.courses.slope.line[1] = ["a", null], "numbers"],
		["nothing_right", func(q: Dictionary) -> void: q.assign({steps = 3, ends = [], points = "x", courses = {a = 1}, begins = null, first = {}}), "steps"],
		["scene_in_it", func(q: Dictionary) -> void: q.scene = "user://bad.tscn", "scene"],
		["no_person", func(q: Dictionary) -> void: q.cast = {a = {kind = "king", at = "top", towards = "top"}}, "king"],
		["talk_to_nobody", func(q: Dictionary) -> void: q.steps.ride = {do = "talk", to = "x", lines = [], done = "home"}, "dead"],
		["waits_for_ever", func(q: Dictionary) -> void: q.steps.ride = {do = "wait", facts = ["moon"], done = "home"}, "no step sets it"],
		["only_nothing", func(q: Dictionary) -> void: q.steps.ride = {do = "arrive", to = "top", done = "nothing"}, "no end can ever"],
		["lost_step", func(q: Dictionary) -> void: q.steps.other = q.steps.ride.duplicate(), "nothing ever leads"]]
	for case: Array in cases:
		var quest: Dictionary = good.duplicate(true)
		(case[1] as Callable).call(quest)
		var said: String = _read(case[0], JSON.stringify(quest))
		_check("refused: %s" % case[0], said.contains(case[2]), said.get_slice("\n", 0))
	var line: Dictionary = {id = "a", speaker = "anyone", gsw = "Schön do.", de = "Schön hier.", en = "Nice here.", feeling = "calm", audio = null, reviewed = false}
	var talk: Dictionary = {when = {place = "goldau_1478"}, lines = [line]}
	_check("lines of a package are accepted", _read_talk("talk_good", talk) == "", _read_talk("talk_good", talk))
	for case: Array in [["talk_everywhere", {when = {}, lines = [line]}, "must name a \"place\""], ["talk_no_word", {when = {place = "goldau_1478", moon = "full"}, lines = [line]}, "moon"],
			["talk_resource", {when = {place = "goldau_1478"}, lines = [line.merged({audio = "user://bad.tres"}, true)]}, "audio"],
			["talk_answer", {when = {place = "goldau_1478"}, lines = [line.merged({answers = [{sign = "dance", de = "x", en = "x", reply = 5}]})]}, "sign"]]:
		var said: String = _read_talk(case[0], case[1])
		_check("refused: %s" % case[0], said.contains(case[2]), said.get_slice("\n", 0))
	var before: int = TalkLines.all().size()
	TalkLines._add({when = {place = "goldau_1478"}, lines = [line.merged({audio = "user://bad.tres"}, true)]}, "test/")
	var added: Dictionary = TalkLines.all().back()
	_check("a line from a package: own name, no recording", TalkLines.all().size() == before + 1 and added.id == "test/a" and not added.has("audio"), str(added.id))
	TalkLines.all().pop_back()
	var no_json: String = _read("no_json", "{\"name\": \"x\",\n oh")
	_check("refused: no JSON, with the line", no_json.contains("line 2"), no_json)
	_check("a good copy is accepted", _read("good_copy", JSON.stringify(good)) == "", _read("good_copy", JSON.stringify(good)))
	var other: Dictionary = Packages.read(BROKEN + "good_copy", "other_name")
	_check("refused: folder with another name", "\n".join(other.errors).contains("both must be the same"), "")
	_check("refused: nothing in it", "\n".join(Packages.read(BROKEN + "is_not_there", "is_not_there").errors).contains("is missing"), "")


## Writes a package with this quest and gives back what is said about it.
func _read(id: String, quest: String) -> String:
	DirAccess.make_dir_recursive_absolute(BROKEN + id + "/quests")
	var about: Dictionary = {format = 1, id = id, name = "Test", name_de = "Test", author = "Test", licence = "MIT", version = "1", history = "free"}
	FileAccess.open(BROKEN + id + "/package.json", FileAccess.WRITE).store_string(JSON.stringify(about))
	FileAccess.open(BROKEN + id + "/quests/quest.json", FileAccess.WRITE).store_string(quest)
	var package: Dictionary = Packages.read(BROKEN + id, id)
	var said := PackedStringArray(package.errors)
	for one: Dictionary in package.quests:
		said.append_array(one.errors)
	return "\n".join(said)


func _read_talk(id: String, talk: Dictionary) -> String:
	_read(id, "{}")
	DirAccess.remove_absolute(BROKEN + id + "/quests/quest.json")
	DirAccess.make_dir_recursive_absolute(BROKEN + id + "/talk")
	FileAccess.open(BROKEN + id + "/talk/people.json", FileAccess.WRITE).store_string(JSON.stringify(talk))
	var said := PackedStringArray()
	for one: Dictionary in Packages.read(BROKEN + id, id).talk:
		said.append_array(one.errors)
	return "\n".join(said)


# --- The race ---------------------------------------------------------------------

func _play(tree: SceneTree) -> void:
	tree.root.add_child(self)
	if threads:
		await _test_threads(tree)
		print("took %.0f s of play" % ((Engine.get_physics_frames() - _began) / 60.0))
		print("quest test: %d failure(s)" % _failures)
		tree.quit(mini(_failures, 1))
		return
	Journey.play(Cards.find("practice_ski_race/against_the_clock"))
	await Journey.started
	if _began == 0:
		_began = Engine.get_physics_frames()
	_run = tree.current_scene.get_node(^"Quest")
	_player = tree.get_first_node_in_group(&"player")
	add_child(_pilot)
	if second_race:
		await _test_second_race(tree)
		print("took %.0f s of play" % ((Engine.get_physics_frames() - _began) / 60.0))
		print("quest test: %d failure(s)" % _failures)
		tree.quit(mini(_failures, 1))
		return
	_check("one stands at the top on skis, in winter", _player.other_way is AlpineSkiing and Season.current == &"winter" and _player.global_position.z < -465.0, str(_player.global_position))
	var there: Array = tree.get_nodes_in_group(Race.GROUP).filter(func(r: Race) -> bool: return r.visible)
	_check("only this race has gates", there.size() == 1 and (there[0] as Race).gates.size() == 11, "")
	var told: Array = [0.0, 0, false]
	_race().finished.connect(func(s: float, missed: int, best: bool) -> void: told.assign([s, missed, best]))
	await _ride()
	_check("the race can be won", _run.end == "home" and told[1] == 0 and told[2], "%.2f s, %d missed, %s" % [told[0], told[1], _run.end])
	_check("the time is kept", is_equal_approx(_run.state.number("best_slope", INF), told[0]), "")
	await _wait(0.3)
	await _press(&"interact")
	_check("once more: at the top again", _run.is_at("ride") and _player.global_position.z < -465.0 and is_equal_approx(_race().best, told[0]), str(_player.global_position))
	print("took %.0f s of play" % ((Engine.get_physics_frames() - _began) / 60.0))
	print("quest test: %d failure(s)" % _failures)
	tree.quit(1 if _failures > 0 else 0)


func _test_second_race(tree: SceneTree) -> void:
	# Straight down the middle: gates are missed.
	var best: float = _run.state.number("best_slope", INF)
	_pilot.gates = []
	await _ride(false)
	_check("without the gates it does not count", _run.end == "left_out" and _run.state.number("best_slope", INF) == best, _run.end)
	await _press(&"interact")
	await _wait(0.5)
	_player.on_foot()
	await _wait(0.3)
	_check("got off: given up", _run.end == "stopped", _run.end)
	await _wait(0.3)
	var back: Array = tree.get_nodes_in_group(Race.GROUP).filter(func(r: Race) -> bool: return r.visible)
	_check("the race of the place is there again", back.size() == 1 and (back[0] as Race).get_parent() is PisteYard, "%d" % back.size())


# --- Threads, people, facts, going on ---------------------------------------------------

## One talks, one looks, one arrives, in any order; two facts are enough.
func _threads() -> Dictionary:
	var line := func(id: String) -> Dictionary: return {id = id, speaker = "wife", gsw = "Lueg.", de = "Schau.", en = "Look.", feeling = "calm", audio = null, reviewed = false}
	var asks: Dictionary = line.call("b")
	asks.answers = [{sign = "nod", de = "Nicken", en = "Nod", reply = line.call("c"), goes = "nothing"}, {sign = "shake", de = "Nein", en = "No", reply = line.call("d"), goes = "refused"}]
	return {name = "T", name_de = "T", text = "T", text_de = "T", begins = {place = "dev", year = 1478, season = "summer", hour = 10.0, at = "here", towards = "there"},
		points = {here = [0, 30], there = [8, 30], stone = [-10, 30], far = [0, 60]}, cast = {anna = {kind = "wife", at = "there", towards = "here"}},
		first = ["ask", "stone", "far", "enough"], steps = {
			ask = {do = "talk", to = "anna", lines = [line.call("a"), asks], sets = ["asked"], dead = "gone"},
			stone = {do = "look", at = "stone", offer = "Look", offer_de = "Schauen", words = "A stone.", words_de = "Ein Stein.", sets = ["seen"], done = "nothing"},
			far = {do = "arrive", to = "far", near = 4, sets = ["been"], done = "nothing"},
			enough = {do = "wait", facts = ["asked", "seen", "been"], least = 2, done = "known"}},
		ends = {known = {text = "Known", text_de = "Bekannt", again = true}, refused = {text = "No", text_de = "Nein"}, gone = {text = "Gone", text_de = "Weg", again = true}}}


func _test_threads(tree: SceneTree) -> void:
	var quest: Dictionary = _threads()
	var said: String = _read("threads", JSON.stringify(quest))
	_check("a quest with threads is accepted", said == "", said)
	var card: Dictionary = {id = "threads/quest", name = "T", region = "dev", year = 1478, season = "summer", hour = 10.0, scene = Packages.SCENE, quest = JSON.parse_string(JSON.stringify(quest))}
	Journey.play(card)
	await Journey.started
	if _began == 0:
		_began = Engine.get_physics_frames()
	_run = tree.current_scene.get_node(^"Quest")
	_player = tree.get_first_node_in_group(&"player")
	_check("four steps wait side by side", _run.steps.size() == 4 and Vector2(_player.global_position.x, _player.global_position.z).distance_to(Vector2(0, 30)) < 1.0, str(_run.steps.keys()))
	# Turned away one sees no button.
	var stone: Vector3 = TerrainShape.shared().on_ground(Vector2(-8.4, 30), 0.05)
	_player.put_at(stone, -PI * 0.5)
	await _wait(0.4)
	await _press(&"interact")
	_check("not looked at: nothing happens", _run.is_at("stone"), "")
	_player.put_at(stone, PI * 0.5)
	await _wait(0.4)
	await _press(&"interact")
	await _wait(6.0)
	_check("what one saw waits to be read", not Prompt.reading.is_empty(), "")
	_check("blow and jump stay free meanwhile", not Reading.takes(&"use") and not Reading.takes(&"jump") and Reading.takes(&"interact"), "")
	await _press(&"interact")
	_check("a press closes it", Prompt.reading.is_empty(), "")
	_check("looked at: the fact is known, also to the lines", not _run.is_at("stone") and _run.facts == (["seen"] as Array[String]) and TalkMoment.known == (["threads/seen"] as Array[String]), str(_run.facts))
	# Walking away in the middle of a talk.
	var anna: Talker = _run.cast.anna.talker()
	var talking: Talking = _player.get_node(^"Talking")
	_player.put_at(anna.figure.global_position + Vector3(-1.6, 0.05, 0), -PI * 0.5)
	await _wait(0.4)
	talking.begin(anna)
	await _wait(0.5)
	talking.stop()
	_check("walked away: it is told again later", _run.is_at("ask") and anna.errand.size() == 2, "")
	# What is remembered brings one back to the same point.
	var before: Dictionary = _run.state.progress().duplicate(true)
	_check("remembered: three steps, one fact", (before.steps as Array).size() == 3 and before.facts == ["seen"] and _run._fits(JSON.parse_string(JSON.stringify(before))), str(before))
	for old: QuestStep in _run.steps.values():
		_run.remove_child(old)
		old.queue_free()
	_run.steps.clear()
	_player.global_position += Vector3(5, 0, 5)
	_run._go_on(JSON.parse_string(JSON.stringify(before)))
	await _wait(0.4)
	_check("going on: same steps, facts and place", _run.steps.size() == 3 and _run.facts.size() == 1 and _player.global_position.distance_to(stone) < 0.6, str(_player.global_position))
	await _hear(0)
	_check("two facts are enough for the end", _run.end == "known", "%s %s" % [_run.end, _run.facts])
	_check("at the end nothing is left to go on from", _run.state.progress().is_empty() and _run.steps.is_empty(), "")
	# Not in front of Anna: there the button is hers.
	_player.put_at(stone, -PI * 0.5)
	await _wait(0.4)
	await _press(&"interact")
	_check("once more: from the beginning", _run.end == "" and _run.steps.size() == 4 and _run.facts.is_empty(), str(_run.steps.keys()))
	await _wait(0.3)
	anna = _run.cast.anna.talker()
	_player.put_at(anna.figure.global_position + Vector3(-1.6, 0.05, 0), -PI * 0.5)
	await _wait(0.4)
	for i: int in 14:
		if not anna.is_dead():
			Hit.strike(anna.figure, &"sword", 2.0, Vector3.FORWARD, Vector3.INF, _player)
		await _wait(0.05)
	await _wait(0.4)
	_check("the dead lead somewhere, too", _run.end == "gone", _run.end)
	_check("and tell nothing", not _run.facts.has("asked"), str(_run.facts))


## Speaks to Anna and hears her to the end.
func _hear(answer: int) -> void:
	var anna: Talker = _run.cast.anna.talker()
	var talking: Talking = _player.get_node(^"Talking")
	_player.put_at(anna.figure.global_position + Vector3(-1.6, 0.05, 0), -PI * 0.5)
	await _wait(0.4)
	talking.begin(anna)
	for i: int in 1500:
		await get_tree().process_frame
		if talking._answers != null:
			talking._answers.pick(answer)
		elif talking.who == null:
			break
		elif i % 30 == 29:
			await _press(&"interact")
	await _wait(0.3)


func _race() -> Race:
	return get_tree().get_nodes_in_group(Race.GROUP).filter(func(r: Race) -> bool: return r.visible)[0]


func _ride(through_gates: bool = true) -> void:
	_pilot.way = _player.other_way
	_pilot.tuck = 0.0
	_pilot.gates = [Vector2(0, 0)]
	if through_gates:
		for gate: PisteGate in _race().gates:
			var down: float = gate.global_position.z - PisteSlope.TOP.y
			_pilot.gates.append(Vector2(down, (Vector2(gate.global_position.x, gate.global_position.z) - PisteSlope.middle(down)).dot(PisteRibbon.side_at(PisteSlope.middle, down))))
	else:
		_pilot.gates.append(Vector2(60, 12.0))
		_pilot.gates.append(Vector2(120, 0.0))
	_pilot.gates.append(Vector2(440, 0))
	_pilot.on = true
	SkiPilot.send(JOY_AXIS_LEFT_Y, -1.0)
	await _until(func() -> bool: return _player.velocity.length() > 6.0, 8.0)
	SkiPilot.send(JOY_AXIS_LEFT_Y, 0.0)
	await _until(func() -> bool: return _run.end != "", 70.0)
	_pilot.on = false
	SkiPilot.let_go()


func _press(action: StringName) -> void:
	# At the beginning of a frame, or nobody sees it.
	await get_tree().process_frame
	Input.action_press(action)
	await get_tree().process_frame
	await get_tree().process_frame
	Input.action_release(action)
	await _wait(0.2)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _until(done: Callable, most: float) -> void:
	var left: float = most
	while left > 0.0 and not done.call():
		await get_tree().process_frame
		left -= get_process_delta_time()
