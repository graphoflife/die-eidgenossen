extends "res://tools/rock_test.gd"
## Open tools/whole_road.tscn and press F6; also with --headless --fixed-fps 60.
## "The closed road" from the first word to one end in one go, every metre on foot, and
## how long each part takes. Longer than the other tests; those play the parts one by one.
## whole_road_day.tscn stops when it gets dark at the mill, whole_road_night.tscn begins there.

@export var by_day: bool = true
@export var by_night: bool = true

var _began: int = 0
var _last: int = 0


func _play(tree: SceneTree) -> void:
	tree.root.add_child(self)
	Journey.play(Cards.find("closed_road/road"))
	await Journey.started
	_run = tree.current_scene.get_node(^"Quest")
	_player = tree.get_first_node_in_group(&"player")
	_rig = _player.get_node(^"CameraRig")
	_began = Engine.get_physics_frames()
	_last = _began
	await _wait(1.5)
	if by_day:
		await _day()
	if by_night:
		await _night()
	print("took %.0f s of play in all" % ((_last - _began) / 60.0))
	print("whole road: %d failure(s)" % _failures)
	tree.quit(1 if _failures > 0 else 0)


func _day() -> void:
	await _go_out()
	_part("inn, carpenter, sawn bridge")
	await _go_over()
	_part("spruce, over the gorge")
	await _look_around()
	_part("powder store")
	await _walk_back()
	await _ring()
	_part("way back, bell")
	await _mend_the_bridge()
	_part("two planks, over the bridge")
	await _travel(_reversed(_line("gorge_way")).slice(1) + [_at("home")], 90.0)
	await _until(func() -> bool: return _run.is_at("evening"), 3.0)
	_part("to the mill")
	await _until(func() -> bool: return _run.facts.has("evening"), 22.0)
	_part("the day goes by")


func _night() -> void:
	if not by_day:
		# As when going on after the evening.
		_player.put_at(TerrainShape.shared().on_ground(_at("home"), 0.1), PI * 0.5)
		DayClock.set_hours(21.3)
		_run.learn(["evening"])
		await _wait(1.0)
		_last = Engine.get_physics_frames()
		_began = _last
	await _travel(_reversed(_line("east_road")).slice(1) + _reversed(_line("road")).slice(1, 5) + [_at("soup") + Vector2(1.5, -0.6)], 180.0)
	_look_to(_at("soup"), -0.3)
	await _wait(0.6)
	await _press(&"interact")
	_check("half way there is soup", not _run.is_at("look_soup"), "%.1f m" % _off("soup"))
	await _wait(5.0)
	_part("in the dark to the soup")
	_player.gear.choose(&"pickaxe")
	await _travel([_line("road")[3], _at("rock_front") + Vector2(12, 1)], 90.0)
	_part("in the dark to the rock")
	await _knocking()
	_part("knocking")
	await _first_layer()
	await _barred()
	_part("first layer, four people")
	await _press(&"put_away")
	await _until(func() -> bool: return not BAR.any(func(id: String) -> bool: return _will(id).is_against()), 8.0)
	await _wait(3.0)
	for fact: String in ["hole", "open"]:
		await _layer(fact)
	_part("the hole")
	await _press(&"put_away")
	await _go([_at("rock_front") + Vector2(6.0, -3.0)], 8.0, false, 0.7)
	_look_to(_at("rock_face"), -0.05)
	await _ended("opened")
	_part("three come out, the end")


func _part(what: String) -> void:
	var now: int = Engine.get_physics_frames()
	print("PART  %5.0f s   %s" % [(now - _last) / 60.0, what])
	_last = now
