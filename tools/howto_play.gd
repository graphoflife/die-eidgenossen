extends "res://tools/howto_crafts.gd"
## Open tools/howto_play.tscn and press F6. The same for the cards "throwing",
## "fishing", "music", "smithing" and "log_ride"; the helpers are in howto_crafts.gd.

var _eye := Camera3D.new()


func _init() -> void:
	cards = [&"throwing", &"fishing", &"music", &"smithing", &"log_ride"]


## The barrel into the tower.
func _film_throwing() -> void:
	_hall.choose(&"carry", &"throw")
	await _go(&"carry", Vector3(0, 0, -6.8))
	var lane: LabLane = _hall.lane(&"carry")
	_player.hands.take(lane.get("_on_place")[lane.get("PLACES").find_custom(func(it: Array) -> bool: return it[0] == "barrel")])
	await _wait(0.5)
	await _shot(0.0)
	await get_tree().physics_frame
	Input.action_press(&"use")
	await _shot(0.45)
	await _shot(0.2)
	Input.action_release(&"use")
	for i: int in pictures - 3:
		await _shot(0.16)
	await _wait(1.0)


## The big one: cast, bite, line, and in the hand.
func _film_fishing() -> void:
	_hall.choose(&"fishing", &"quick")
	await _go(&"fishing", Vector3(0, 0, -6.6))
	_hall.lane(&"fishing").call(&"to_the_water")
	await _wait(0.8)
	var skill := _player.skill as QuickFishing
	_rig.set("pitch", deg_to_rad(-20.0))
	await _wait(1.2)
	skill.holds_on = 60.0
	await get_tree().physics_frame
	Input.action_press(&"use")
	await _wait(0.5)
	var wished: PondFish = null
	for one: PondFish in skill._pond.fish:
		if wished == null and one.is_big():
			wished = one
			one.global_position = Vector3(skill._spot.x, one.global_position.y, skill._spot.z)
		else:
			one.global_position += Vector3(0, 0, -8.0)
	await _shot(0.05)
	Input.action_release(&"use")
	await _shot(0.3)
	await _until(func() -> bool: return skill.state == QuickFishing.State.BITE, 5.0)
	await _shot(0.05)
	await get_tree().physics_frame
	Input.action_press(&"use")
	var after: float = 0.0
	while is_instance_valid(skill) and _player.skill == skill and after < 25.0:
		await get_tree().physics_frame
		after += 1.0 / 60.0
		if not is_instance_valid(skill):
			break
		if skill.state == QuickFishing.State.REEL:
			if skill.running:
				Input.action_release(&"use")
			else:
				Input.action_press(&"use")
			_hide_signs()
			if _made.size() == 3 and skill.running or _made.size() == 4 and not skill.running:
				await _shot(0.15)
		elif skill.state == QuickFishing.State.LEAP_OUT and _made.size() < 7:
			await _shot(0.12)
	Input.action_release(&"use")
	while _made.size() < pictures:
		await _shot(0.3)


## From the front: the player, the leaping balls and the dancers.
func _film_music() -> void:
	_hall.go_to(&"music")
	_hall.lane(&"music").call(&"play_on", &"oergeli")
	await _go(&"music", Vector3(0, 0, -6.6))
	_hall.lane(&"music").call(&"play_on", &"oergeli")
	_look(_hall.lane(&"music").to_global(Vector3(-2.5, 2.0, -3.7)), _hall.lane(&"music").to_global(Vector3(1.3, 1.0, -9.6)))
	for pad: Node3D in _hall.lane(&"music")._pads.values():
		pad.visible = false
	await _until(func() -> bool: return _hall._waiting.is_empty(), 30.0)
	_hide_signs()
	var dancers: Dancers = _hall.lane(&"music").get("_dancers")
	for i: int in 80:
		var key: int = KEY_1 + [0, 2, 4, 5, 4, 2, 6][i % 7]
		await _key(key, true)
		await _wait(0.12)
		if dancers.state == Dancers.State.DANCE or i >= 80 - pictures:
			await _shot(0.0)
		await _key(key, false)
		if _made.size() == pictures:
			return
		await _wait(0.05)


## Blows, water, and the weapon in the hand.
func _film_smithing() -> void:
	_hall.choose(&"smithing", &"quick")
	_hall.go_to(&"smithing")
	await _wait(1.2)
	_player = get_tree().get_first_node_in_group(&"player")
	# The lanes behind must stand, they are in the picture.
	await _until(func() -> bool: return _hall._waiting.is_empty(), 30.0)
	_hide_signs()
	var skill := _player.skill as QuickSmithing
	for blow: int in skill.blows_needed:
		await get_tree().physics_frame
		await _tap(&"use")
		if blow != 1 and blow != 3:
			await _shot(0.08)
		else:
			await _wait(0.08)
		await _wait(0.25)
	await _until(func() -> bool: return not is_instance_valid(skill) or skill.state == QuickSmithing.State.QUENCH and skill._time > 0.6, 6.0)
	await _shot(0.0)
	await _until(func() -> bool: return not is_instance_valid(skill) or skill.state == QuickSmithing.State.FLY and skill._time > 0.3, 6.0)
	await _shot(0.0)
	await _until(func() -> bool: return not is_instance_valid(skill) or _player.skill != skill, 6.0)
	while _made.size() < pictures:
		await _shot(0.5)


## Between the rocks and through a gate.
func _film_log_ride() -> void:
	await _go(&"log", Vector3(-1.4, 0, -10.0))
	var lane: LabLane = _hall.lane(&"log")
	var log_: FloatLog = lane.get("log_")
	await get_tree().physics_frame
	await _tap(&"interact")
	await _wait(0.3)
	_hide_signs()
	var next: float = 18.0
	while _player.other_way is LogRide and _made.size() < pictures:
		var down: float = -(log_.global_position.z + 8.0)
		var goal: float = 0.0
		for gate: Vector2 in lane.get("GATES"):
			if gate.x > down - 0.5 and gate.x < down + 14.0:
				goal = gate.y
				break
		var off: float = log_.global_position.x - lane.position.x - LabStream.middle(down) - goal
		Input.action_release(&"move_left")
		Input.action_release(&"move_right")
		if absf(off) > 0.25:
			Input.action_press(&"move_left" if off > 0.0 else &"move_right", clampf(absf(off), 0.3, 1.0))
		if down > next:
			next += 1.6
			await _shot(0.0)
		await get_tree().process_frame
	Input.action_release(&"move_left")
	_player.on_foot()


# --- Helpers -------------------------------------------------------------------------

func _look(from: Vector3, at: Vector3) -> void:
	if not _eye.is_inside_tree():
		add_child(_eye)
	_eye.fov = 50.0
	_eye.look_at_from_position(from, at)
	_eye.make_current()


func _release() -> void:
	super()
	if _eye.current:
		_eye.clear_current()


func _hide_signs() -> void:
	for one: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		(one as CanvasLayer).visible = false


func _key(code: int, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code as Key
	event.pressed = down
	Input.parse_input_event(event)
	for i: int in 3:
		await get_tree().process_frame


func _until(done: Callable, longest: float) -> void:
	var seconds: float = 0.0
	while not done.call() and seconds < longest:
		await get_tree().physics_frame
		seconds += 1.0 / 60.0
