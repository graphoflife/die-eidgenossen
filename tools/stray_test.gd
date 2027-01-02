extends "res://tools/rock_test.gd"
## Open tools/stray_test.tscn and press F6; also with --headless --fixed-fps 60.
## "The closed road" for players who do not go the straight way: who leaves the store
## too early, comes home elsewhere, takes all night, loses the fight, kills somebody
## by day, presses the button too often. Nobody may get stuck. stray_test_night.tscn
## plays the part at the rock, stray_test_ends.tscn two ends that no other test reaches.


func day_one_piece() -> void:
	_check("by day there is something to see at the rock, too", _run.is_at("look_rock"), "")
	_player.put_at(TerrainShape.shared().on_ground(_at("rock_front") + Vector2(1.6, 0), 0.1), PI * 0.5)
	_look_to(_at("rock_front") - Vector2(2, 0), 0.0)
	await _wait(0.8)
	_player.gear.choose(&"pickaxe")
	await _blow()
	_check("the pickaxe does nothing yet", _wall().share() == 0.0 and not _run.facts.has("struck"), "")
	await _press(&"interact")
	await _shot("look_rock")
	_check("and one is told so", not _run.is_at("look_rock"), str(_run.steps.keys()))
	await _press(&"put_away")
	_player.put_at(TerrainShape.shared().on_ground(_at("inn_out") + Vector2(-0.3, 0.9), 0.1))
	await _wait(1.0)
	await _hear("innkeeper", 2)
	_check("the innkeeper has more to say", _run.is_at("morning_again"), str(_run.steps.keys()))
	await _wait(0.5)
	await _hear("innkeeper", -1)
	_check("and says where one has no business", not _run.is_at("morning_again"), str(_run.steps.keys()))
	# Only the kegs, and back by the lake.
	_player.put_at(TerrainShape.shared().on_ground(_at("kegs") + Vector2(-1.5, 0), 0.1), -PI * 0.5)
	await _wait(1.0)
	_look_to(_at("kegs"), -0.22)
	await _wait(0.5)
	await _press(&"interact")
	_check("only the kegs were seen", _run.facts.has("kegs_empty") and not _run.facts.has("drills_gone") and _run.is_at("leaves_kegs"), str(_run.facts))
	_player.put_at(TerrainShape.shared().on_ground(_at("jetty") + Vector2(-6, 0), 0.1))
	await _until(func() -> bool: return _run.is_at("evening"), 2.0)
	_check("the evening comes, wherever one comes home", _run.is_at("evening"), str(_run.steps.keys()))
	await _until(func() -> bool: return _run.facts.has("evening"), 22.0)
	await _wait(0.5)
	_check("and the rock can be worked on", not _wall().locked and _run.is_at("listen"), "%.1f o'clock" % DayClock.hours)
	# Back for the rest: no second evening.
	_run.learn(["drills_gone"])
	await _wait(0.5)
	_check("whoever sees the rest later has no second evening", not _run.is_at("evening") and absf(DayClock.hours - 21.3) < 0.2, str(_run.steps.keys()))


func long_night() -> void:
	await _late_evening()
	DayClock.set_hours(2.45)
	var knocks: KnockingThing = _knocks()
	await _wait(6.0)
	var before: int = knocks.strokes
	await _wait(12.0)
	_check("the night waits for the player", absf(DayClock.hours - 2.5) < 0.01 and knocks.strokes >= before + 4, "%.2f o'clock, %d strokes" % [DayClock.hours, knocks.strokes - before])


func night_pressed_twice() -> void:
	await _late_evening()
	for fact: String in ["first_layer", "hole"]:
		await _layer(fact)
	await _press(&"put_away")
	await _go([_at("rock_front") + Vector2(0.6, 0)], 4.0, false, 0.5)
	_look_to(_at("rock_front") - Vector2(2, 0), -0.1)
	await _wait(0.4)
	for i: int in 9:
		await _press(&"interact")
		await _wait(0.6)
	_check("pressing on does not swallow the last picture", _run.end == "closed", _run.end)
	await _until(func() -> bool: return _run._is_told, 12.0)
	_check("the last picture is there", _off("empty_house_out") < 3.0 and absf(DayClock.hours - 6.4) < 0.3, "%.1f o'clock" % DayClock.hours)
	await _wait(0.5)
	await _read_all()
	await _press(&"interact")
	await _wait(0.5)
	_check("then once more", _run.end == "" and _off("start") < 3.0, _run.end)


## Two are killed by day, before one knows anything.
func killed_by_day() -> void:
	for id: String in ["innkeeper", "carpenter"]:
		_kill(id)
	await _wait(1.0)
	_check("two are dead, and the story goes on", _run.facts.has("innkeeper_dead") and _run.facts.has("carpenter_dead") and _run.end == "", str(_run.steps.keys()))
	await _late_evening()
	await _layer("first_layer")
	await _until(func() -> bool: return ["miller", "smith"].all(func(id: String) -> bool: return _will(id).is_against()), 34.0)
	_check("the other two come", ["miller", "smith"].all(func(id: String) -> bool: return _will(id).is_against()), "")
	# Beaten down: one wakes not far away, and nothing is decided.
	var hit := Hit.new()
	hit.tool = &"sword"
	hit.strength = 50.0
	hit.way = Vector3.RIGHT
	_player.life._since = 100.0
	_player.life.take(hit)
	_check("one can be beaten down", _player.life.is_down(), "")
	await _until(func() -> bool: return not _player.life.is_down(), 8.0)
	_check("one wakes, and the story is still open", _run.end == "" and _run.facts.has("first_layer"), "%.0f m from the rock" % _off("rock_face"))
	_player.put_at(TerrainShape.shared().on_ground(_at("rock_front") + Vector2(3, 1), 0.1), PI * 0.5)
	for id: String in ["miller", "smith"]:
		_kill(id)
	await _wait(1.0)
	await _again()
	_check("going on later: everybody is dead, and one may turn back", _run.facts.has("all_dead") and _run.is_at("turn_back_alone") and _wall().stages_done == 1, str(_run.steps.keys()))
	_player.gear.choose(&"pickaxe")
	for fact: String in ["hole", "open"]:
		await _layer(fact)
	await _press(&"put_away")
	await _again()
	_check("going on before the open hole", _wall().is_open() and _run.is_at("step_aside") and _run.is_at("go_through"), str(_run.steps.keys()))
	await _go([_at("rock_front") + Vector2(6.0, -3.0)], 8.0, false, 0.7)
	await _until(func() -> bool: return _run.is_at("they_come"), 2.0)
	await _again()
	_check("going on while they come out", _run.is_at("they_come"), str(_run.steps.keys()))
	await _ended("opened")


## The rock is open, and the three behind it are killed.
func nobody() -> void:
	await _late_evening()
	for fact: String in ["first_layer", "hole", "open"]:
		await _layer(fact)
	for id: String in ["first_out", "second_out", "third_out"]:
		_kill(id)
	await _until(func() -> bool: return _run._is_told, 12.0)
	_check("the end: nobody", _run.end == "nobody", _run.end)


## Nobody is left in the town, and the stones are put back.
func alone_at_the_stones() -> void:
	await _late_evening()
	await _layer("first_layer")
	for id: String in BAR:
		_kill(id)
	await _wait(1.0)
	await _layer("hole")
	await _press(&"put_away")
	await _go([_at("rock_front") + Vector2(0.6, 0)], 4.0, false, 0.5)
	_look_to(_at("rock_front") - Vector2(2, 0), -0.1)
	await _wait(0.4)
	await _press(&"interact")
	await _ended("alone")


func _late_evening() -> void:
	_run.learn(["evening"])
	DayClock.set_hours(21.3)
	_player.gear.choose(&"pickaxe")
	_player.put_at(TerrainShape.shared().on_ground(_at("rock_front") + Vector2(6, 1), 0.1), PI * 0.5)
	await _wait(1.0)


func _kill(id: String) -> void:
	_run.cast[id].talker().figure.wake()
	for i: int in 12:
		if _run.cast.has(id) and not _run.cast[id].talker().is_dead():
			Hit.strike(_run.cast[id].talker().figure, &"sword", 4.0, Vector3.RIGHT, Vector3.INF, _player)


## As after closing the game: through the notes it keeps itself.
func _again() -> void:
	_run._remember()
	var before: Dictionary = _run.state.progress()
	_check("the notes can be read", _run._fits(before), "")
	for id: String in _run.steps.keys():
		var step: QuestStep = _run.steps[id]
		_run.steps.erase(id)
		_run.remove_child(step)
		step.queue_free()
	_run._go_on(before)
	await _wait(1.0)
