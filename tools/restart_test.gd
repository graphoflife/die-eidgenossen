extends "res://tools/gorge_test.gd"
## Open tools/restart_test.tscn and press F6; also with --headless --fixed-fps 60.
## Starts the game a second time, as a program of its own: it plays a part of
## "The closed road", loses a plank in the water and is closed. Then this one goes on
## from what is left on the disk. Never touches what the player has played.

## The part that is closed again, tools/restart_test_before.tscn.
@export var before: bool = false

const STATE: String = "user://restart_test/"
const FILE: String = STATE + "closed_road__road.json"


func _play(tree: SceneTree) -> void:
	tree.root.add_child(self)
	QuestState.test_folder = STATE
	if before:
		await _begin_anew(tree)
		await _play_a_part()
	else:
		if FileAccess.file_exists(FILE):
			DirAccess.remove_absolute(FILE)
		var said: Array = []
		OS.execute(OS.get_executable_path(), ["--headless", "--fixed-fps", "60", "--path", ProjectSettings.globalize_path("res://"), "res://tools/restart_test_before.tscn"], said, true)
		for line: String in str(said[0]).split("\n"):
			if line.begins_with("ok ") or line.begins_with("FAIL"):
				print(line)
				_failures += 1 if line.begins_with("FAIL") else 0
		_check("the first game was played to its last line and closed", str(said[0]).contains("before: done"))
		await _begin_anew(tree)
		_go_on_from_there()
		DirAccess.remove_absolute(FILE)
	print("before: done" if before else "restart test: %d failure(s)" % _failures)
	tree.quit(1 if _failures > 0 else 0)


func _begin_anew(tree: SceneTree) -> void:
	Journey.play(Cards.find("closed_road/road"))
	await Journey.started
	_run = tree.current_scene.get_node(^"Quest")
	_player = tree.get_first_node_in_group(&"player")
	_rig = _player.get_node(^"CameraRig")
	await _wait(1.0)


func _play_a_part() -> void:
	_check("a new game begins at the beginning", _run.facts.is_empty() and _run.is_at("morning"), str(_run.facts))
	await _hop(_at("planks") + Vector2(-0.5, 2.0))
	var far: PlankGap = _run.find_children("*", "PlankGap", true, false)[1]
	await _press(&"interact")
	await _go([_at("far_path_start") + Vector2(2.5, 0.1), Vector2(far.from.x, far.from.z).lerp(_at("far_path_start"), 0.06)], 20.0, false, 0.5)
	await _press(&"interact")
	await _wait(1.1)
	_check("one plank is laid", _run.facts.has("plank_far"), str(_run.facts))

	# The other one goes over the edge, together with who carries it.
	await _hop(_at("planks") + Vector2(-0.5, 2.0))
	var plank: Plank = _run.find_children("*", "Plank", true, false)[0]
	var home: Vector3 = plank.global_position
	await _press(&"interact")
	_check("the other one is under the arm", plank.hands != null, "")
	Input.action_press(&"move_forward")
	await _until(func() -> bool:
		_look_to(_at("bridge") + Vector2(0, 8), 0.0)
		return _player.other_way is Swimmer, 20.0)
	Input.action_release(&"move_forward")
	await _wait(3.0)
	_check("a plank lost in the water lies in its old place again", _player.other_way is Swimmer and plank.hands == null and plank.global_position.distance_to(home) < 0.05 and plank.can_be_taken(),
			"%.2f m from it, the player at %s" % [plank.global_position.distance_to(home), _player.global_position])

	_run.lose("carpenter")
	DayClock.set_hours(16.0)
	await _hop(_at("kegs") + Vector2(-1.5, 0))
	_look_to(_at("kegs"), -0.22)
	await _wait(0.5)
	await _press(&"interact")
	_check("the kegs are seen", _run.facts.has("kegs_empty"), str(_run.facts))


func _go_on_from_there() -> void:
	_check("going on: one knows what one knew", _run.facts.has("plank_far") and _run.facts.has("kegs_empty") and not _run.facts.has("drills_gone"), str(_run.facts))
	_check("nobody has told what the dead one would have said", not _run.facts.has("worms"), "")
	_check("the same steps still wait, and none that is over", _run.is_at("morning") and _run.is_at("look_rack") and _run.is_at("both_seen") and not _run.is_at("look_kegs"), str(_run.steps.keys()))
	_check("one stands where one stood, at that hour", _off("kegs") < 3.0 and absf(DayClock.hours - 16.0) < 0.5, "%.1f m, %.1f o'clock" % [_off("kegs"), DayClock.hours])
	var gaps: Array = _run.find_children("*", "PlankGap", true, false)
	_check("one plank lies over its gap, the other waits beside the path", gaps[1].is_laid and not gaps[0].is_laid and _run.find_children("*", "Plank", true, false).size() == 1, "")
	_check("who is dead stays dead", not _run.cast.has("carpenter") and _run.cast.has("innkeeper"), str(_run.cast.keys()))


func _hop(to: Vector2) -> void:
	_player.on_foot()
	_player.put_at(TerrainShape.shared().on_ground(to, 0.1), 0.0)
	await _wait(0.8)
