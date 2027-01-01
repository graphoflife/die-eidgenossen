extends "res://tools/steps_yard.gd"
## Open tools/moves_yard.tscn and press F6. Like the steps yard, for everything else on
## foot : water, sand, jump, roll, slide, edges, strokes, breath, and the echo of rooms.
## Prints when each sound came and in which moment of the movement.

const WATERS: Array[StringName] = [&"grass", &"water", &"wade", &"sand", &"grass"]

## Only the water, for a quick look.
const WET_ONLY: bool = false
## The end of the breath recording in which no foot is heard any more, seconds.
const RESTS: float = 7.0
## Softer than this nobody hears a breath next to the wind, dB.
const BREATH_HEARD: float = -44.0
const SLIDE_HEARD: float = -48.0
## Length of a piece that is measured, seconds.
const PIECE: float = 0.05

## When which sound came: [seconds, name].
var _played: Array[Array] = []


func _tour() -> void:
	for id: String in ["BodySounds", "SwimSounds"] as Array[String]:
		_player.get_node(id).connect(&"played", func(what: String) -> void: _played.append([_now(), what]))
	_player.get_node("Body/Breath").connect(&"breathed", func(what: String) -> void: _played.append([_now(), what]))
	if WET_ONLY:
		await _way("water", WATERS, [])
		await _way("water_run", WATERS, [&"run"])
		await _strokes()
		await _dives()
		return
	await _way("water", WATERS, [])
	await _way("water_run", WATERS, [&"run"])
	StepsYardShape.strips = [&"grass"]
	await _jumps()
	await _slides()
	await _edges()
	await _strokes()
	await _dives()
	await _breathes()
	await _echoes()


func _furnish() -> void:
	super()
	_room.position.y = -50.0
	var angle: float = deg_to_rad(StepsYardShape.SLOPE_DEG)
	var long: float = StepsYardShape.SLOPE.size.y / cos(angle)
	var middle := Vector3(StepsYardShape.SLOPE.get_center().x, 0, 0)
	LabParts.box(self, middle + Vector3(0, sin(angle), -cos(angle)) * long * 0.5 - Vector3(0, cos(angle), sin(angle)) * 0.5, Vector3(StepsYardShape.SLOPE.size.x, 0.5, long), LabParts.WHITE, Vector3(angle, 0, 0))
	LabParts.box(self, Vector3(10.0, 0, -6.0), Vector3(3.0, 1.7, 3.0))
	LabParts.box(self, Vector3(14.0, 0, -6.0), Vector3(2.5, 0.95, 0.35))


func _jumps() -> void:
	_player.put_at(Vector3(0, 0.02, 5.0), 0.0)
	await _wait(0.6)
	_start()
	await _tap(&"jump")
	await _wait(1.4)
	Input.action_press(&"move_forward")
	await _wait(0.8)
	await _tap(&"jump")
	await _wait(1.2)
	await _tap(&"roll")
	await _wait(0.8)
	Input.action_release(&"move_forward")
	await _wait(0.8)
	_finish("jump_roll", {"jump": 2, "rustle": 1, "tumble": 2})


func _slides() -> void:
	for x: float in [23.0, 33.0]:
		_player.put_at(Vector3(x, 0.05 + 24.0 * tan(deg_to_rad(StepsYardShape.SLOPE_DEG)), -24.0), PI)
		await _wait(0.6)
		var fastest: float = 0.0
		_start()
		Input.action_press(&"move_forward")
		Input.action_press(&"run")
		await _wait(0.45)
		Input.action_release(&"run")
		await _tap(&"sneak")
		var from: float = -1.0
		var to: float = 0.0
		while _now() < 9.0 and (from < 0.0 or _player.moves.kind == Moves.Kind.SLIDE):
			await get_tree().physics_frame
			if _player.moves.kind == Moves.Kind.SLIDE:
				from = _now() if from < 0.0 else from
				to = _now()
				fastest = maxf(fastest, _player.velocity.length())
		Input.action_release(&"move_forward")
		await _wait(1.0)
		if _player.sneaking:
			await _tap(&"sneak")
		var id: String = "slide_grass" if x < 28.0 else "slide_stone"
		print("  slid for %.1f s, up to %.1f m/s" % [to - from, fastest])
		_check(to - from > 0.8, "it is a slide")
		_finish(id, {"slide": 1})
		var heard: int = 0
		var parts: Array[float] = _levels(id).slice(ceili((from + 0.15) / PIECE), floori((to - 0.1) / PIECE))
		for part: float in parts:
			heard += int(part > SLIDE_HEARD)
		_check(heard >= parts.size() * 0.95, "%s: heard as long as it lasts, %d of %d pieces (softest %.0f dB)" % [id, heard, parts.size(), parts.min()])


func _edges() -> void:
	for x: float in [10.0, 14.0]:
		_player.put_at(Vector3(x, 0.02, -2.6 if x < 12.0 else -4.3), 0.0)
		await _wait(0.6)
		_start()
		Input.action_press(&"move_forward")
		await _wait(0.45)
		await _tap(&"jump")
		await _wait(1.3)
		Input.action_release(&"move_forward")
		await _wait(0.6)
		_check(x > 12.0 or _player.global_position.y > 1.5, "stands on the edge")
		_finish("climb" if x < 12.0 else "vault", {"hand": 1, "rustle": 1, "haul": 1 if x < 12.0 else 0})


func _strokes() -> void:
	_player.put_at(Vector3(-45.0, 0.5, 20.0), 0.0)
	await _wait(4.0)
	_start()
	Input.action_press(&"move_forward")
	await _wait(4.0)
	Input.action_press(&"run")
	await _wait(3.0)
	Input.action_release(&"run")
	Input.action_release(&"move_forward")
	await _wait(1.0)
	_check(_player.other_way is Swimmer, "it swims")
	_finish("swim", {"stroke": 8})


## Lying still, under, up again, a leap out of the water and in again.
func _dives() -> void:
	_player.put_at(Vector3(-45.0, 0.5, 20.0), 0.0)
	# UnderWater changes the effects of the main bus, which would empty the recorder there. So this
	# recording lacks the muffling.
	var steps: int = AudioServer.get_bus_index(Sounds.STEPS)
	AudioServer.remove_bus_effect(0, AudioServer.get_bus_effect_count(0) - 1)
	AudioServer.add_bus_effect(steps, _recorder)
	await _wait(4.0)
	_start()
	await _wait(3.0)
	await _tap(&"sneak")
	await _wait(1.6)
	Input.action_press(&"jump")
	await _wait(1.5)
	Input.action_release(&"jump")
	await _wait(1.5)
	await _tap(&"jump")
	await _wait(4.0)
	_finish("dive", {"plunge": 2, "come_up": 1})
	AudioServer.remove_bus_effect(steps, AudioServer.get_bus_effect_count(steps) - 1)
	AudioServer.add_bus_effect(0, _recorder)


func _breathes() -> void:
	_player.put_at(Vector3(0, 0.02, 60.0), 0.0)
	await _wait(0.6)
	_start()
	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	await _wait(17.0)
	Input.action_release(&"run")
	Input.action_release(&"move_forward")
	await _wait(9.0)
	_finish("breath", {"breath_out": 3})
	var end: Array[float] = _levels("breath")
	var loud: float = end.slice(end.size() - roundi(RESTS / PIECE)).max()
	_check(loud > BREATH_HEARD, "the breath after the run can be heard (%.0f dB)" % loud)


## How loud each piece of a recording is, dB: that a sound was started does not say that
## anybody hears it.
func _levels(id: String) -> Array[float]:
	var wav := AudioStreamWAV.load_from_file(ProjectSettings.globalize_path("%s%s_%s.wav" % [FOLDER, TAG, id]))
	var data: PackedByteArray = wav.data
	var frame: int = 4 if wav.stereo else 2  # bytes, 16 bit
	var piece: int = roundi(wav.mix_rate * PIECE) * frame
	var result: Array[float] = []
	for at: int in range(0, data.size() - piece + 1, piece):
		var sum: float = 0.0
		for i: int in range(at, at + piece, frame):
			sum += pow(data.decode_s16(i) / 32768.0, 2.0)
		result.append(linear_to_db(sqrt(sum / (piece / float(frame))) + 1e-9))
	return result


## The same steps dry, in a narrow street and in a room, as Acoustics sets the bus.
func _echoes() -> void:
	StepsYardShape.strips = [&"stone"]
	var acoustics := Acoustics.new()
	var ear := Ear.new()
	for id: String in ["dry", "street", "room"] as Array[String]:
		ear.walls = float(id == "street")
		ear.inside = float(id == "room")
		ear.cover = ear.inside
		acoustics.live(ear)
		_player.put_at(Vector3(0, 0.02, 5.0), 0.0)
		await _wait(0.8)
		_start()
		Input.action_press(&"move_forward")
		await _wait(2.5)
		Input.action_release(&"move_forward")
		await _wait(1.2)
		_finish("echo_" + id, {})


func _start() -> void:
	_begin()
	_played.clear()


## least: name > how often it must be heard.
func _finish(id: String, least: Dictionary) -> void:
	_end(id)
	print("%s: %s" % [id, ", ".join(_played.map(func(one: Array) -> String: return "%.2f %s" % one))])
	for what: String in least:
		var many: int = _played.filter(func(one: Array) -> bool: return (one[1] as String).begins_with(what)).size()
		_check(many >= int(least[what]), "%s: %s is heard %d times" % [id, what, many])
