extends Node
## Open tools/map_key_test.tscn and press F6, works headless. The map button opens a map everywhere, with the player
## in the middle, and closes it: on foot, in the jet on the ground and in the air, far from every place, in the lab.

@export var spot := Vector2(640500, 206500)
## The middle may be off by so much of the picture.
@export var off_most: float = 0.02

var _failures: int = 0


func _ready() -> void:
	Options.for_tools = true
	HowTo.at_boards = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	WorldTime.use(2026)
	get_tree().change_scene_to_file(Journey.SCENES[&"lab"])
	await _wait(3.0)
	await _opens("in the lab", false)
	OpenShape.choose(spot)
	get_tree().change_scene_to_file(Journey.scene_of(&"open"))
	await _wait(3.0)
	var player := get_tree().get_first_node_in_group(&"player") as Player
	await _opens("on foot", false)
	Journey.stream.is_on = true
	var jet := Jet.new()
	OwnJet.of(player).take(jet)
	player.get_parent().add_child(jet)
	jet.put_at(player.global_position + Vector3(6, 0.5, 0), 0.0)
	player.go_by(jet.taken_by())
	await _wait(1.0)
	await _opens("in the jet on the ground", true)
	jet.put_at(player.global_position + Vector3(0, 900, 0), 0.0)
	jet.flying = true
	jet.pace = 250.0
	await _wait(1.0)
	await _opens("in the air", true)
	var steps: int = 0
	while not Journey.stream.is_away() and steps < 1800:
		Input.action_press(&"run")
		await get_tree().physics_frame
		steps += 1
	Input.action_release(&"run")
	_check("far from the place it came from", Journey.stream.is_away(), "")
	await _opens("over open land", true)
	print("map key test: %d failure(s)" % _failures)
	Journey.farewell.quit(1 if _failures > 0 else 0)


func _opens(where: String, switzerland: bool) -> void:
	await _press()
	var page: MenuPage = Pause.menu.page() if Pause.menu != null else null
	_check(where + ": a map opens", page is MapPage if switzerland else page is PlacePage, "")
	if page is MapPage:
		var map: SwissMap = null
		for i: int in 600:
			map = (page as MapPage).map
			if map != null:
				break
			await get_tree().process_frame
		await _wait(1.2)
		var off: Vector2 = (map.to_picture(map.here) - map.size * map.eye) / map.size
		_check(where + ": oneself in the middle, and it stays so", off.length() < off_most, "%.3f of the picture off" % off.length())
	await _press()
	await _wait(0.5)
	_check(where + ": closes again", Pause.menu == null and not get_tree().paused, "")


func _press() -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = KEY_M
		event.pressed = down
		Input.parse_input_event(event)
		await _wait(0.12)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true).timeout


func _check(what: String, is_right: bool, says: String) -> void:
	_failures += int(not is_right)
	print("%s  %s   %s" % ["ok  " if is_right else "FAIL", what, says])
