extends Node
## Open tools/creative_test.tscn (lab), _valley or _land and press F6; works headless. Takes everything
## of the creative mode one after the other: it is there, one has it, it moves, nobody falls through the ground.

@export var place: String = "res://scenes/lab.tscn"
## Where it is tried; the height comes from the land.
@export var spots: Array[Vector2] = [Vector2(0, 20)]
## Boats need a lake near by, anywhere else they may say no.
@export var has_lake: bool = false
@export var seconds: float = 1.6

const FAST: Array[StringName] = [&"car", &"murmeli", &"helicopter", &"jet", &"aeroplane", &"horse", &"skis", &"old_skis", &"sledge", &"wingsuit", &"parachute"]

var _player: Player
var _failures: int = 0


func _ready() -> void:
	Options.for_tools = true
	HowTo.at_boards = false
	var world: Node = (load(place) as PackedScene).instantiate()
	add_child(world)
	_player = world.get_node(^"Player")
	await _wait(1.0)
	for spot: Vector2 in spots:
		for id: StringName in Creative.VEHICLES + Creative.WORN + Creative.WEAPONS + Creative.TOOLS:
			await _try(id, spot)
	await _changes()
	await _over_lanes()
	await _page()
	print("creative test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _try(id: StringName, spot: Vector2) -> void:
	_player.put_at(Vector3(spot.x, _land(spot) + 0.1, spot.y), 0.6)
	await _wait(0.3)
	var from: Vector3 = _player.global_position
	var got: bool = Creative.give(_player, id)
	if id in [&"motor_boat", &"rowing_boat"] and not has_lake:
		_check(got == _sails(id), "%s: yes or no, but not half" % id, "yes" if got else "no")
		return
	_check(got, "%s: given" % id)
	await _wait(0.6)
	Input.action_press(&"move_forward")
	if id in [&"helicopter"]:
		Input.action_press(&"jump")
	await _wait(seconds)
	Input.action_release(&"move_forward")
	Input.action_release(&"jump")
	_check(_has(id), "%s: one has it" % id, str(_player.other_way) + " " + str(_player.skill))
	var at: Vector3 = _player.global_position
	_check(at.is_finite() and at.y > _land(Vector2(at.x, at.z)) - 1.2, "%s: not under the ground" % id, "%.2f m" % (at.y - _land(Vector2(at.x, at.z))))
	if id in FAST:
		_check(at.distance_to(from) > 1.0, "%s: it moves" % id, "%.1f m" % at.distance_to(from))


func _has(id: StringName) -> bool:
	var way: OtherWay = _player.other_way
	match id:
		&"horse": return way is Riding
		&"skis": return way is AlpineSkiing
		&"old_skis": return way is Skiing
		&"sledge": return way is Sledging
		&"wingsuit", &"parachute": return way is WingSuit
		&"rod": return _player.skill is QuickFishing or _player.skill is Fishing
		&"lantern", &"plank": return _player.hands.free_hands() < 2
	if id in [&"motor_boat", &"rowing_boat"]:
		return _sails(id)
	if id in Creative.VEHICLES:
		return way is Driving and (way as Driving).what.driver == _player
	if id in Creative.INSTRUMENTS:
		# Whoever walks off puts it away.
		return true
	return _player.gear.chosen == id


func _sails(id: StringName) -> bool:
	return _player.get("_boat") != null if id == &"rowing_boat" else _player.other_way is Driving and (_player.other_way as Driving).what is MotorBoat


## From one into the other without going on foot in between, also out of the air.
func _changes() -> void:
	var spot: Vector2 = spots[0]
	_player.put_at(Vector3(spot.x, _land(spot) + 0.1, spot.y), 0.6)
	await _wait(0.3)
	for id: StringName in [&"helicopter", &"skis", &"sledge", &"jet", &"sword", &"wingsuit", &"car", &"axe"]:
		var got: bool = Creative.give(_player, id)
		await _wait(0.8)
		var at: Vector3 = _player.global_position
		_check(got and _has(id) and at.y > _land(Vector2(at.x, at.z)) - 1.2, "straight on to %s" % id, "%.1f m over the ground" % (at.y - _land(Vector2(at.x, at.z))))
	_player.on_foot()
	await _wait(0.2)
	_check(not SkiSnow.everywhere, "the snow of the skis is gone with them")


## In the lab: across a lane of something else, and the skis are still on.
func _over_lanes() -> void:
	var hall: LabHall = LabLine.hall_of(get_tree())
	if hall == null:
		return
	for id: StringName in [&"skis", &"sledge", &"wingsuit"]:
		_player.put_at(Vector3(0, 0.1, 20), 0.0)
		await _wait(0.3)
		Creative.give(_player, id)
		await _wait(0.3)
		for lane: Dictionary in hall.lanes.slice(0, 4):
			_player.global_position = Vector3(hall.lane(lane.id).position.x, _player.global_position.y, hall.lane(lane.id).position.z - 6.0)
			await _wait(0.15)
		_check(_has(id), "%s: still there after four lanes" % id)


func _page() -> void:
	_check(CreativePage.can_open(get_tree()) and Pause.can_open(), "the page can be opened")
	Pause.open("", CreativePage.new())
	await get_tree().create_timer(0.4, true).timeout
	var lines: Array[Node] = Pause.menu.page().find_children("*", "MenuChoice", true, false)
	var low: float = 0.0
	var untold: Array = []
	for one: Node in lines:
		low = maxf(low, (one as Control).get_global_rect().end.y)
		if (one as MenuChoice).text.begins_with("creative.") and tr((one as MenuChoice).text) == (one as MenuChoice).text:
			untold.append((one as MenuChoice).text)
	_check(lines.size() == Creative.VEHICLES.size() + Creative.GAMES.size() + Creative.WORN.size() + Creative.WEAPONS.size() + Creative.TOOLS.size(), "a line for everything", str(lines.size()))
	_check(low < 1000.0, "everything fits on the screen", "%.0f" % low)
	_check(untold.is_empty(), "every line has its words", str(untold))
	await Pause.close()


func _land(at: Vector2) -> float:
	return TerrainShape.shared().height_at(at.x, at.y)


func _wait(time: float) -> void:
	await get_tree().create_timer(time, false, true).timeout


func _check(good: bool, what: String, more: String = "") -> void:
	print("%s %s  %s" % ["ok  " if good else "FAIL", what, more])
	if not good:
		_failures += 1
