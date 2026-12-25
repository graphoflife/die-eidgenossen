extends "res://tools/gorge_test.gd"
## Open tools/rock_test.tscn and press F6; also with --headless --fixed-fps 60.
## The end of "The closed road": the evening, the knocking, the people who bar the
## way and what comes of it. rock_test_through, _shut and _dead play the other ends;
## rock_look.tscn keeps pictures from the player's own camera.

## Which ends are played, see the functions below.
@export var ends: Array[StringName] = [&"opened", &"gone_through"]

const BAR: Array[String] = ["innkeeper", "miller", "smith", "carpenter"]


func _play(tree: SceneTree) -> void:
	tree.root.add_child(self)
	Journey.play(Cards.find("closed_road/road"))
	await Journey.started
	_run = tree.current_scene.get_node(^"Quest")
	_player = tree.get_first_node_in_group(&"player")
	_rig = _player.get_node(^"CameraRig")
	await _wait(1.0)
	for end: StringName in ends:
		if _run.end != "":
			_run._begin()
			await _wait(0.5)
			_check("once more, by day, and the rock is whole", _run.end == "" and _run.facts.is_empty() and _wall().share() == 0.0 and _wall().locked and absf(DayClock.hours - 11.5) < 0.2 and TownStates.people_of(&"valley") == "usual", "%.1f o'clock" % DayClock.hours)
		print("--- %s" % end)
		var began: int = Engine.get_physics_frames()
		await call(end)
		print("took %.0f s of play" % ((Engine.get_physics_frames() - began) / 60.0))
	print("rock test: %d failure(s)" % _failures)
	tree.quit(1 if _failures > 0 else 0)


# --- The ends ---------------------------------------------------------------------------------

func opened() -> void:
	if pictures:
		await _bell_picture()
	await _evening()
	if pictures:
		await _way_there()
	await _knocking()
	await _first_layer()
	await _barred()
	await _press(&"put_away")
	await _until(func() -> bool: return not BAR.any(func(id: String) -> bool: return _will(id).is_against()), 8.0)
	_check("without the pickaxe they leave one in peace", _run.end == "" and not _run.is_at("bar_the_way"), str(_run.steps.keys()))
	await _wait(3.0)
	await _shot("they_wait")
	await _layer("hole")
	await _press(&"put_away")
	await _go([_at("rock_front") + Vector2(0.2, 2.0)], 4.0, false, 0.4)
	_look_to(_at("rock_face") + Vector2(-1.5, 0.8), 0.0)
	await _wait(3.5)
	await _shot("hand")
	_check("an arm holds out a candle", _run.find_children("*", "HandThing", true, false)[0].arm != null, "")
	await _layer("open")
	await _wait(2.0)
	await _shot("door")
	_check("the player is grey with dust too", _dusty(), "")
	await _go([_at("rock_front") + Vector2(6.0, -3.0)], 8.0, false, 0.7)
	_look_to(_at("rock_face"), -0.05)
	_check("one steps aside", _run.facts.has("stood_aside") and _run.is_at("they_come"), str(_run.steps.keys()))
	await _wait(9.0)
	await _shot("three")
	_check("three come out", ["first_out", "second_out", "third_out"].all(func(id: String) -> bool: return _body(id).x > _at("rock_face").x), str(["first_out", "second_out", "third_out"].map(func(id: String) -> float: return snappedf(_body(id).x, 0.1))))
	await _ended("opened")


func gone_through() -> void:
	await _evening()
	for fact: String in ["first_layer", "hole"]:
		await _layer(fact)
	_check("whoever strikes on is let be", not _run.is_at("bar_the_way"), "")
	await _layer("open")
	await _press(&"put_away")
	await _go([_at("rock_face"), _at("rock_through")], 12.0, false, 1.2)
	await _ended("gone_through")


## Turned away before the hole is there.
func turned_back() -> void:
	await _evening()
	await _over_the_heap()
	await _layer("first_layer")
	await _barred()
	await _restart()
	_player.put_at(TerrainShape.shared().on_ground(_at("inn_out") + Vector2(-14, 0), 0.1))
	await _go([_at("inn_out")], 8.0, true, 9.0)
	await _ended("closed")
	_check("the rock is shut again", _wall().share() == 0.0 and _wall().locked, "")


func stones_back() -> void:
	await _evening()
	for fact: String in ["first_layer", "hole"]:
		await _layer(fact)
	await _press(&"put_away")
	await _go([_at("rock_front") + Vector2(0.6, 0)], 4.0, false, 0.5)
	_look_to(_at("rock_front") - Vector2(2, 0), -0.1)
	await _wait(0.4)
	await _press(&"interact")
	await _ended("closed")


## All four are dead before anything is broken.
func everybody_dead() -> void:
	await _evening()
	await _layer("first_layer")
	await _barred()
	for id: String in BAR:
		for i: int in 8:
			if not _run.cast.has(id) or _run.cast[id].talker().is_dead():
				break
			Hit.strike(_run.cast[id].talker().figure, &"sword", 2.0, Vector3.RIGHT, _body(id) + Vector3.UP * 1.2, _player)
			await _wait(0.3)
	await _wait(0.5)
	_check("they are dead, and the story knows", _run.facts.has("all_dead") and _run.is_at("turn_back_alone"), str(_run.facts))
	var knocks: KnockingThing = _knocks()
	var before: int = knocks.strokes
	await _wait(12.0)
	_check("one still knocks", knocks.strokes >= before + 5, "%d strokes" % (knocks.strokes - before))
	_player.put_at(TerrainShape.shared().on_ground(_at("inn_out") + Vector2(-14, 0), 0.1))
	await _go([_at("inn_out")], 8.0, true, 9.0)
	await _ended("alone")


# --- Parts --------------------------------------------------------------------------------------

func _evening() -> void:
	_run.learn(["kegs_empty", "drills_gone"])
	_player.put_at(TerrainShape.shared().on_ground(_at("home"), 0.1), PI * 0.5)
	await _until(func() -> bool: return _run.is_at("evening"), 3.0)
	await _until(func() -> bool: return _run.facts.has("evening"), 22.0)
	_check("it gets dark", _run.facts.has("evening") and absf(DayClock.hours - 21.3) < 0.2, "%.1f o'clock" % DayClock.hours)
	_check("nobody is in the street", TownStates.people_of(&"valley") == "indoors", TownStates.people_of(&"valley"))
	await _shot("evening")
	_player.put_at(TerrainShape.shared().on_ground(_at("niche"), 0.1), PI * 0.5)
	_look_to(_at("holes"), 0.0)
	await _wait(1.0)
	await _press(&"interact")
	_check("in the niche there is something to see", not _run.is_at("look_holes"), str(_player.global_position))
	await _shot("holes")
	_player.gear.choose(&"pickaxe")
	_player.put_at(TerrainShape.shared().on_ground(_at("rock_front") + Vector2(12, 1), 0.1), PI * 0.5)
	_look_to(_at("rock_front"), -0.05)
	await _wait(1.0)


## Only for pictures: the bell by day, the soup by night.
func _bell_picture() -> void:
	_player.put_at(TerrainShape.shared().on_ground(_at("bell") + Vector2(2.6, -4.6), 0.1), 0.0)
	_look_to(_at("bell") + Vector2(-1.0, 0.5), 0.0)
	await _wait(2.5)
	await _shot("bell")


func _way_there() -> void:
	for metres: float in [75.0, 4.0]:
		_player.put_at(TerrainShape.shared().on_ground(_at("soup") + Vector2(metres, -2.0), 0.1), PI * 0.5)
		_look_to(_at("soup") + Vector2(0, -0.8), -0.12)
		await _wait(2.0)
		await _shot("soup")
	_player.put_at(TerrainShape.shared().on_ground(_at("rock_front") + Vector2(12, 1), 0.1), PI * 0.5)
	_look_to(_at("rock_front"), -0.05)
	await _wait(0.5)


func _knocking() -> void:
	var knocks: KnockingThing = _knocks()
	# A stroke from now on: those heard from the soup let no stone jump.
	var heard: int = knocks.strokes
	await _until(func() -> bool: return knocks.strokes > heard, 12.0)
	await _wait(0.12)
	await _shot("knock_far")
	_check("it knocks, and a stone jumps", knocks.strokes > heard and not knocks.find_children("*", "LoosePiece", true, false).is_empty(), "")
	_check("the place can be seen on the front of the blocks", knocks.global_position.distance_to(_wall().front()) < 2.2 and knocks.global_position.x > _wall().front().x, "%.1f m" % knocks.global_position.distance_to(_wall().front()))
	await _go([_at("rock_front") + Vector2(1.6, 0)], 8.0, false, 0.5)
	_look_to(_at("rock_front") - Vector2(2, 0), 0.05)
	var before: int = knocks.strokes
	await _until(func() -> bool: return knocks.strokes > before, 12.0)
	await _wait(0.12)
	await _shot("knock_near")
	await _press(&"interact")
	_check("one can listen at the stones", not _run.is_at("listen"), "")


func _first_layer() -> void:
	var knocks: KnockingThing = _knocks()
	await _until(func() -> bool: return knocks._answer.is_empty(), 6.0)
	# Counted from the last blow that fell; before it, it may knock by itself.
	var count: Dictionary = {"before": knocks.strokes, "blows": 0}
	var on_blow: Callable = func(_share: float) -> void:
		count.before = knocks.strokes
		count.blows += 1
	_wall().blow_fell.connect(on_blow)
	await _blow()
	await _blow()
	await _until(func() -> bool: return knocks.strokes - count.before >= 2, 5.0)
	await _wait(0.9)
	_wall().blow_fell.disconnect(on_blow)
	_check("it answers as often as one strikes", count.blows == 2 and knocks.strokes - count.before == 2 and _run.facts.has("struck"), "%d strokes for %d blows" % [knocks.strokes - count.before, count.blows])
	await _lights()
	await _layer("first_layer")


func _blow() -> void:
	_look_to(_at("rock_front") - Vector2(4, 0), 0.0)
	await _press(&"use")
	await _wait(0.75)


## Strikes until this fact is there.
func _layer(fact: String) -> void:
	await _go([Vector2(_wall().front().x + (3.1 if _wall().stages_done == 0 else 2.0), _at("rock_front").y)], 6.0, false, 0.4)
	var blows: int = 0
	while not _run.facts.has(fact) and blows < 16:
		if _run.facts.has("first_layer") and fact == "hole" and _player.life.is_down():
			await _wait(1.0)
		await _blow()
		blows += 1
	_check("a layer comes down: %s" % fact, _run.facts.has(fact), "%d presses, %s" % [blows, _player.global_position])


## Lights far away as soon as one strikes; the rock can be worked on meanwhile.
func _lights() -> void:
	await _wait(0.6)
	if pictures:
		_look_to(_at("soup"), 0.0)
		await _wait(1.5)
		await _shot("lights")
	var far: Array = BAR.map(func(id: String) -> float: return snappedf(_body(id).distance_to(_player.global_position), 1.0) if _run.cast.has(id) else -1.0)
	_check("after the first blow four people set out far away", not _run.is_at("lights") and far.all(func(metres: float) -> bool: return metres > 60.0), str(far))


func _barred() -> void:
	await _until(func() -> bool: return _run.is_at("bar_the_way"), 2.0)
	# Away from the stones, and one looks back.
	await _go([_at("rock_front") + Vector2(3.0, 0)], 5.0, false, 0.6)
	_look_to(_at("row_2"), -0.05)
	await _wait(5.0)
	await _shot("lanterns")
	await _until(func() -> bool: return BAR.all(func(id: String) -> bool: return _will(id).is_against()), 34.0)
	_check("four people step into the way", BAR.all(func(id: String) -> bool: return _will(id).is_against()), str(BAR.map(func(id: String) -> String: return "%s %.1f m" % [FigureWill.Wish.keys()[_will(id).wish], _body(id).distance_to(_player.global_position)])))
	await _until(func() -> bool: return Prompt._spoken.visible and Prompt._words.text.begins_with("«"), 6.0)
	_check("and speak", Prompt._words.text.begins_with("«"), Prompt._words.text)
	_look_to(_at("row_2"), -0.05)
	await _wait(1.5)
	await _shot("barred")
	_check("it does not knock while lanterns are near", _knocks()._is_lantern_near(), "")


## Up on the stones, and behind them: nothing breaks, nothing ends.
func _over_the_heap() -> void:
	var up: Vector3 = _wall().front() + Vector3(-1.0, 7.5, 0)
	_player.put_at(up)
	await _wait(3.0)
	_check("on top of the heap the story waits", _run.end == "" and _run.is_at("listen"), str(_player.global_position))
	_player.put_at(TerrainShape.shared().on_ground(_at("rock_through"), 0.1), -PI * 0.5)
	await _wait(1.0)
	_check("behind it one meets three people, and nothing is over", _run.end == "" and not _run.is_at("behind") and _run.cast.has("first_out"), str(_run.steps.keys()))
	await _shot("behind")
	_player.put_at(TerrainShape.shared().on_ground(_at("rock_front") + Vector2(3, 0), 0.1), PI * 0.5)
	await _wait(0.5)


## As after closing the game in the middle of it.
func _restart() -> void:
	var before: Dictionary = {steps = _run.steps.keys(), facts = _run.facts.duplicate(), lost = [], at = [_player.global_position.x, _player.global_position.y, _player.global_position.z], yaw = 0.0, hour = DayClock.hours}
	for id: String in _run.steps.keys():
		var step: QuestStep = _run.steps[id]
		_run.steps.erase(id)
		_run.remove_child(step)
		step.queue_free()
	_run._go_on(before)
	await _wait(1.0)
	_check("going on later: one layer is down, and they stand there", _wall().stages_done == 1 and not _wall().locked and _run.is_at("bar_the_way") and _body("miller").distance_to(_wall().front()) < 18.0, "%.1f m" % _body("miller").distance_to(_wall().front()))


func _ended(id: String) -> void:
	await _until(func() -> bool: return _run.end != "", 20.0)
	_check("the end: %s" % id, _run.end == id, _run.end)
	await _wait(9.6)
	var later: Dictionary = _run.quest.ends[id].later
	if id == "closed":
		await _wait(1.0)
		var tables: Array = get_tree().get_nodes_in_group(KitTable.GROUP).filter(func(one: KitTable) -> bool: return one.global_position.distance_to(TerrainShape.shared().on_ground(_at("empty_house_door"))) < 12.0)
		if pictures:
			var table: Vector3 = (tables[0] as Node3D).global_position
			var out: Vector3 = (tables[0] as Node3D).get_parent_node_3d().global_basis.z
			var at: Vector3 = table + out * 4.4
			_player.put_at(TerrainShape.shared().on_ground(Vector2(at.x, at.z), 0.1))
			_look_to(Vector2(table.x, table.z), -0.05)
			await _wait(1.0)
			await _shot("window")
		_check("in the empty house the table is laid for one", tables.size() == 1 and tables[0].places == 1, str(tables.map(func(one: KitTable) -> int: return one.places)))
	_check("the last picture, some hours later", absf(DayClock.hours - float(later.hour)) < 0.3 and _off(later.at) < 3.0, "%.1f o'clock, %.1f m" % [DayClock.hours, _off(later.at)])
	_look_to(_at(later.towards), 0.02)
	await _wait(1.2)
	await _shot("end_" + id)


func _wall() -> RockWall:
	return ValleyRock.here(get_tree()).wall


func _knocks() -> KnockingThing:
	return _run.find_children("*", "KnockingThing", true, false)[0]


func _will(id: String) -> FigureWill:
	return _run.cast[id].talker().figure.wake()


func _body(id: String) -> Vector3:
	return _run.cast[id].talker().figure.wake()._figure.blow.held().origin


func _dusty() -> bool:
	return float((_player.get_node(^"Body") as Figure)._body.get_instance_shader_parameter(&"dirt")) > 0.5
