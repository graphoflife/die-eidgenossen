extends "res://tools/jump_out_test.gd"
## Open tools/jet_down_test.tscn and press F6. A long flight at full speed, then down with the jet itself on open
## land. How long does one sit in it before the real place stands? Works with --headless.

## The brake is held from so far before the spot, metres.
@export var brakes_from: float = 2600.0
## Longest a landing may take, seconds.
@export var lands_within: float = 90.0


func _jump_over(what: String, spot: Vector2) -> void:
	if not await _fly_to(what, spot, brakes_from):
		return
	var steps: int = Engine.get_physics_frames()
	var arrived: int = _stream.arrived
	var place_from: float = -1.0
	var down: float = -1.0
	var rests: float = -1.0
	var lowest: float = INF
	Input.action_press(&"sneak")
	while (place_from < 0.0 or rests < 0.0) and _since(steps) < lands_within + 60.0:
		await get_tree().physics_frame
		lowest = minf(lowest, _jet.above())
		# From higher up the brake only makes it slow: nose down first, as a player does.
		if _jet.flying and _jet.above() > _jet.lands_from * 0.8:
			Input.action_press(&"move_forward", 0.5)
		else:
			Input.action_release(&"move_forward")
		if _jet.flying and _since(steps) > lands_within:
			break
		if down < 0.0 and not _jet.flying:
			down = _since(steps)
		if rests < 0.0 and down >= 0.0 and _jet.velocity.length() < 1.0:
			rests = _since(steps)
		if place_from < 0.0 and (_stream.arrived > arrived or _stream.is_changed()):
			place_from = _since(steps)
	Input.action_release(&"sneak")
	Input.action_release(&"move_forward")
	_check(what + ": the jet lands", down >= 0.0, "wheels down after %.1f s, stands after %.1f s, lowest %.1f m over the land" % [down, rests, lowest])
	_check(what + ": never through the ground", lowest > -0.6, "%.1f m" % lowest)
	var says: String = "after %.1f s, %.1f s after the jet stands" % [place_from, place_from - rests]
	_check(what + ": the real place comes", place_from >= 0.0 and (DisplayServer.get_name() == "headless" or place_from < rests + place_within), says)
	_check(what + ": still in the jet", _player.other_way is Piloting and (_player.other_way as Piloting).craft == _jet, "")
	var said: Array = _errors.take()
	_check(what + ": no errors", said.is_empty(), str(said.slice(0, 3)))
