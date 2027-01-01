extends Node
## Open tools/music_test_sound.tscn, music_test_people.tscn or music_test_animals.tscn and press F6, or run
## them with --headless. Plays every
## instrument by itself: notes, tuning as it leaves the loudspeaker, delay from
## key to sound, endings, echoes.

@export var with_sound: bool = true
@export var with_people: bool = true
@export var with_animals: bool = true

var _player: Player
var _ground: PracticeGround
var _yard: MusicYard
var _failures: int = 0
var _ear := AudioEffectCapture.new()
var _rough: bool = false


func _ready() -> void:
	var world: Node = (load("res://scenes/dev_world.tscn") as PackedScene).instantiate()
	add_child(world)
	_player = world.get_node("Player")
	_ground = world.get_node("World/PracticeGround")
	_yard = _ground.find_children("*", "MusicYard", true, false)[0]
	Sounds.make_buses()
	InstrumentVoice.new(Instrument.named(&"fife"), false).free()
	_ear.buffer_length = 4.0
	# It listens before the loudspeaker; nobody has to hear it.
	AudioServer.set_bus_mute(0, true)
	# Without a sound card Godot mixes only every 93 ms.
	_rough = AudioServer.get_driver_name() == "Dummy"
	await _wait(1.0)
	if with_people:
		await _test_lesson()
		await _test_people()
	if with_animals:
		await _test_animals()
	if with_sound:
		for id: StringName in [&"fife", &"truempi", &"alphorn", &"oergeli"]:
			await _test_instrument(id)
		await _test_stuck()
		await _test_mouse_and_pad()
		await _test_echo_rocks()
		await _test_echo_plain()
		await _test_echo_wall()
	print("music test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _take(id: StringName, at: Vector2) -> Playing:
	_player.put_away()
	_player.global_position = TerrainShape.shared().on_ground(at, 0.05)
	_player.velocity = Vector3.ZERO
	var playing := Playing.new(id)
	_player.take_up(playing)
	_listen(InstrumentVoice.OWN_BUS)
	await _wait(0.4)
	return playing


func _listen(bus: StringName) -> void:
	for i: int in AudioServer.bus_count:
		for k: int in range(AudioServer.get_bus_effect_count(i) - 1, -1, -1):
			if AudioServer.get_bus_effect(i, k) == _ear:
				AudioServer.remove_bus_effect(i, k)
	AudioServer.add_bus_effect(AudioServer.get_bus_index(bus), _ear)
	_ear.clear_buffer()


func _key(note: int, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = (KEY_1 + note) as Key
	event.pressed = down
	Input.parse_input_event(event)


func _test_instrument(id: StringName) -> void:
	var playing: Playing = await _take(id, Vector2(-40, 60))
	var worst: float = 0.0
	var waits: Array[float] = []
	var tune: String = ""
	for i: int in playing.instrument.count():
		_ear.clear_buffer()
		var pressed_at: int = Time.get_ticks_usec()
		_key(i, true)
		while _ear.get_frames_available() < 1 or _loudest(_ear.get_buffer(_ear.get_frames_available())) < 0.001:
			await get_tree().process_frame
			if Time.get_ticks_usec() - pressed_at > 1000000:
				break
		waits.append((Time.get_ticks_usec() - pressed_at) / 1000.0)
		await _wait(0.35)
		_ear.clear_buffer()
		await _wait(0.45)
		var sound: PackedVector2Array = _ear.get_buffer(_ear.get_frames_available())
		var cents: float = _out_of_tune(sound, playing.instrument.hz[i])
		worst = maxf(worst, absf(cents))
		tune += "%+.0f " % cents
		_key(i, false)
		await _wait(0.12)
	_check("%s: nine notes in tune" % id, worst < (12.0 if id == &"alphorn" or id == &"oergeli" else 8.0), "cents: " + tune)
	waits.sort()
	# A key is read once a picture, so a slow machine answers later.
	var picture: float = 1000.0 / Engine.get_frames_per_second()
	_check("%s: sounds soon after the key" % id, waits[4] < (100.0 if _rough else 25.0 + 1.5 * picture), "usually %.0f ms from key to mixer, at most %.0f, plus %.0f ms of the sound card; a picture took %.0f ms" % [waits[4], waits[8], AudioServer.get_output_latency() * 1000.0, picture])
	await _wait(0.6 if playing.instrument.blown else 3.2)
	_check("%s: ends" % id, playing.voice.is_silent() and playing.voice.note() < 0, "")


func _loudest(sound: PackedVector2Array) -> float:
	var top: float = 0.0
	for v: Vector2 in sound:
		top = maxf(top, absf(v.x))
	return top


## Turning of the phase between the two halves of the recording, in cents.
func _out_of_tune(sound: PackedVector2Array, hz: float) -> float:
	var rate: float = AudioServer.get_mix_rate()
	var half: int = mini(sound.size() / 2, int(rate * 0.18))
	if half < 1000:
		return 999.0
	var gap: int = int(rate * 0.02)
	var turned: float = wrapf(_phase(sound, gap, half, hz) - _phase(sound, 0, half, hz) - TAU * hz * gap / rate, -PI, PI)
	return 1200.0 * log((hz + turned * rate / (TAU * gap)) / hz) / log(2.0)


func _phase(sound: PackedVector2Array, from: int, count: int, hz: float) -> float:
	var step: float = TAU * hz / AudioServer.get_mix_rate()
	var sum := Vector2.ZERO
	for i: int in count:
		var v: float = sound[from + i].x * (0.5 - 0.5 * cos(TAU * i / count))
		sum += Vector2(v * cos(step * i), -v * sin(step * i))
	return sum.angle()


func _test_stuck() -> void:
	var playing: Playing = await _take(&"fife", Vector2(-40, 60))
	_key(2, true)
	_key(4, true)
	_key(4, false)
	await _wait(0.1)
	_check("the older key sounds again", playing.voice.note() == 2, "note %d" % playing.voice.note())
	playing.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await _wait(0.3)
	_check("ends when the window loses the keyboard", playing.voice.is_silent(), "")
	_key(2, false)
	playing.instrument.breath_seconds = 0.5
	_key(3, true)
	await _wait(1.0)
	_check("ends when the breath does", playing.voice.is_silent(), "")
	_key(3, false)
	_key(5, true)
	await _wait(0.1)
	var voice: InstrumentVoice = playing.voice
	_player.put_away()
	await _wait(0.6)
	_check("putting it away ends the note", _player.skill == null and (not is_instance_valid(voice) or voice.is_silent()), "")
	_key(5, false)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	playing = await _take(&"truempi", Vector2(-40, 60))
	for i: int in 120:
		_key(rng.randi() % 9, rng.randf() < 0.6)
		if i % 6 == 0:
			await get_tree().process_frame
	for i: int in 9:
		_key(i, false)
	# A crowded machine mixes late.
	for i: int in 80:
		await _wait(0.1)
		if playing.voice.is_silent():
			break
	_check("a storm of keys leaves silence", playing.voice.is_silent() and playing.voice.note() < 0, "")
	_player.put_away()
	await _wait(0.2)
	Input.action_press(&"move_forward")
	await _wait(0.8)
	var speed: float = _player.velocity.length()
	Input.action_release(&"move_forward")
	_check("afterwards one can walk", speed > 1.5, "%.1f m/s" % speed)


func _test_mouse_and_pad() -> void:
	var playing: Playing = await _take(&"alphorn", Vector2(-40, 60))
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	Input.parse_input_event(click)
	await _wait(0.1)
	var first: int = playing.voice.note()
	var move := InputEventMouseMotion.new()
	move.relative = Vector2(170, -60)
	move.screen_relative = move.relative
	Input.parse_input_event(move)
	await _wait(0.4)
	_check("the mouse plays", first >= 0 and playing.voice.note() > first and playing.voice.loudness() > 0.65, "note %d, then %d, loudness %.2f" % [first, playing.voice.note(), playing.voice.loudness()])
	click.pressed = false
	Input.parse_input_event(click)
	await _wait(0.4)
	_check("the mouse lets go", playing.voice.is_silent(), "")
	_axis(JOY_AXIS_LEFT_Y, -1.0)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.5)
	await _wait(0.4)
	var soft: float = playing.voice.loudness()
	var note: int = playing.voice.note()
	_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _wait(0.4)
	_check("the gamepad plays", note == 5 and playing.voice.loudness() > soft + 0.3, "note %d, loudness %.2f, then %.2f" % [note, soft, playing.voice.loudness()])
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	_axis(JOY_AXIS_LEFT_Y, 0.0)
	await _wait(0.4)
	_check("the gamepad lets go", playing.voice.is_silent(), "")


func _axis(axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	Input.parse_input_event(event)


func _echoes(playing: Playing) -> Array[Dictionary]:
	while not playing.echo.finder.done:
		await get_tree().physics_frame
	await _wait(0.1)
	return playing.echo.finder.echoes


func _tell(echoes: Array[Dictionary]) -> String:
	return ", ".join(echoes.map(func(e: Dictionary) -> String: return "%.0f m %.2f s %.0f dB %.0f Hz" % [e.distance, e.delay, e.gain, e.bright]))


func _test_echo_rocks() -> void:
	var playing: Playing = await _take(&"alphorn", MusicYard.HORN)
	var echoes: Array[Dictionary] = await _echoes(playing)
	_check("the rocks of the alp answer", echoes.size() >= 2 and echoes.any(func(e: Dictionary) -> bool: return absf(e.distance - 122.0) < 16.0), _tell(echoes))


## A land without any hill, high above everything that is built.
class Plain extends TerrainShape:
	const LEVEL: float = 700.0

	func height_at(_x: float, _z: float) -> float:
		return LEVEL

	func compute_height(_x: float, _z: float) -> float:
		return LEVEL


func _find_on(shape: TerrainShape, from: Vector3) -> Array[Dictionary]:
	var finder := EchoFinder.new()
	finder.shape = shape
	finder.begin(from)
	while not finder.done:
		await get_tree().physics_frame
		finder.advance(_player.get_world_3d().direct_space_state)
	return finder.echoes


func _test_echo_plain() -> void:
	var echoes: Array[Dictionary] = await _find_on(Plain.new(), Vector3(0, Plain.LEVEL, 0))
	_check("the open plain is silent", echoes.is_empty(), _tell(echoes))


func _test_echo_wall() -> void:
	const FAR: float = 90.0
	var wall := StaticBody3D.new()
	add_child(wall)
	BuildingParts.add_box(wall, Vector3(FAR + 0.5, Plain.LEVEL + 5, 0), Vector3(1.0, 30, 60))
	await _wait(0.1)
	var echoes: Array[Dictionary] = await _find_on(Plain.new(), Vector3(0, Plain.LEVEL, 0))
	_check("a wall at 90 m answers once, after 0.52 s", echoes.size() == 1 and absf(echoes[0].delay - 2.0 * FAR / 343.0) < 0.01, _tell(echoes))
	wall.queue_free()
	# Birds and cows would disturb the measurement.
	_player.get_parent().get_node("Soundscape").free()
	_yard.pasture.free()
	var playing: Playing = await _take(&"alphorn", MusicYard.HORN)
	await _echoes(playing)
	# The wall of before now stands beside the player.
	echoes[0].at = _player.global_position + Vector3(FAR, 1.5, 0)
	playing.echo.finder.echoes = echoes
	playing.echo.call("_place_answers")
	await _wait(0.1)
	# Measured in the sound itself: from the first sound to the second.
	_listen(Sounds.OUTSIDE)
	# The last answers from before have to die away.
	await _wait(4.0)
	var own: float = await _level(0.3)
	var wish: float = echoes[0].delay
	# Mixed in blocks of up to 93 ms, one note alone says too little: the middle of five.
	var after: Array[float] = []
	for i: int in 5:
		var starts: Array[float] = await _hear_answer(playing.instrument.hz[6])
		after.append(starts[1] - starts[0] if starts.size() >= 2 else INF)
		await _wait(1.0)
	after.sort()
	_check("the echo comes back in time", absf(after[2] - wish) < (0.10 if _rough else 0.03),
			"should be %.3f s, five notes: %s, noise %.4f" % [wish, after, own])


## Plays one note and listens until it has come back. The answer is sent by the
## clock of the game, the sound runs by the real one: with --fixed-fps or on a busy
## computer these are not the same. So every piece of sound is dated by the clock
## of the game when it was heard, and the game never hurries ahead of the sound.
func _hear_answer(hz: float) -> Array[float]:
	const LONGEST: float = 3.0
	var sound := PackedVector2Array()
	var heard: Array[Vector2] = [Vector2.ZERO]  # seconds of sound, seconds of the game
	var rate: float = AudioServer.get_mix_rate()
	_ear.clear_buffer()
	var clock: float = 0.0
	var starts: Array[float] = []
	_key(6, true)
	while clock < LONGEST and starts.size() < 2:
		var began: int = Time.get_ticks_usec()
		await get_tree().process_frame
		var step: float = get_process_delta_time()
		clock += step
		OS.delay_usec(maxi(int(step * 1.0e6) - (Time.get_ticks_usec() - began), 0))
		if clock > 0.12:
			_key(6, false)
		var ready_now: int = _ear.get_frames_available()
		if ready_now > 0:
			sound.append_array(_ear.get_buffer(ready_now))
			heard.append(Vector2(sound.size() / rate, clock))
		# Long enough to be sure of the beginning that was found.
		if clock > 1.12 and sound.size() > 4000:
			starts = _starts(sound, hz)
	return Array(starts.map(func(start: float) -> float: return _clock_at(heard, start)), TYPE_FLOAT, &"", null)


func _clock_at(heard: Array[Vector2], second: float) -> float:
	for i: int in range(1, heard.size()):
		if heard[i].x >= second:
			return remap(second, heard[i - 1].x, heard[i].x, heard[i - 1].y, heard[i].y)
	return heard[-1].y


func _level(seconds: float) -> float:
	_ear.clear_buffer()
	await _wait(seconds)
	return _loudest(_ear.get_buffer(_ear.get_frames_available()))


## Times at which this tone begins, seconds.
func _starts(sound: PackedVector2Array, hz: float) -> Array[float]:
	const BLOCK: int = 882
	var rate: float = AudioServer.get_mix_rate()
	var levels := PackedFloat32Array()
	for from: int in range(0, sound.size() - BLOCK, BLOCK / 2):
		var sum := Vector2.ZERO
		for i: int in BLOCK:
			sum += Vector2.from_angle(TAU * hz * i / rate) * sound[from + i].x
		levels.append(sum.length() / BLOCK)
	var found: Array[float] = []
	var top: float = Array(levels).max()
	var silent: bool = true
	for i: int in levels.size():
		if silent and levels[i] > top * (0.25 if found.is_empty() else 0.05):
			silent = false
			# It begins at a quarter of its own loudness, soft or not.
			var peak: float = Array(levels.slice(i, i + 12)).max()
			var at: int = i
			while at < levels.size() - 1 and levels[at] < peak * 0.25:
				at += 1
			found.append(at * BLOCK * 0.5 / rate)
		elif levels[i] < top * 0.025:
			silent = true
	return found


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _check(what: String, good: bool, details: String) -> void:
	print("%s  %s   %s" % ["ok  " if good else "FAIL", what, details])
	if not good:
		_failures += 1


# --- People and animals -----------------------------------------------------------

func _test_lesson() -> void:
	for id: StringName in _yard.teachers:
		var teacher: MusicTeacher = _yard.teachers[id]
		_player.put_away()
		_player.global_position = teacher.global_position + Vector3(1.5, 0.1, 0.5)
		teacher.teach(_player)
		var done: Array[StringName] = []
		teacher.learned.connect(func(tune: StringName) -> void: done.append(tune))
		var second: int = 0
		var wrong_left: int = 2
		var tries: int = 0
		while done.is_empty() and tries < 4000:
			tries += 1
			if not Prompt.reading.is_empty():
				# At the beginning of a frame, or nobody sees it.
				await get_tree().process_frame
				Input.action_press(&"interact")
				await _wait(0.06)
				Input.action_release(&"interact")
				await _wait(0.06)
				continue
			if teacher.state != MusicTeacher.State.LISTEN and teacher.state != MusicTeacher.State.TOGETHER:
				await get_tree().process_frame
				continue
			var strip: NoteStrip = (_player.skill as Playing).strip
			if strip.reached >= strip.phrase.size():
				await get_tree().process_frame
				continue
			var note: int = strip.phrase[strip.reached]
			if wrong_left > 0 and strip.reached == 1:
				wrong_left -= 1
				note = (note + 3) % 9
			_key(note, true)
			await _wait(0.06)
			second += 1 if teacher.state == MusicTeacher.State.TOGETHER and teacher.voice.note() >= 0 else 0
			_key(note, false)
			await _wait(0.04)
		await _wait(0.4)
		_check("%s is learned, then played by two" % id, done.has(id) and second > 8 and teacher.voice.note() < 0, "%d notes with a second voice" % second)
	_player.put_away()


func _test_people() -> void:
	var dancers: Dancers = _yard.dancers
	await _take(&"fife", MusicYard.FIRE + Vector2(3.0, 7.0))
	var danced: bool = false
	# The lesson before may have earned one already.
	var had: int = dancers.coins
	for i: int in 60:
		_key(i % 6, true)
		await _wait(0.16)
		_key(i % 6, false)
		await _wait(0.06)
		danced = danced or dancers.state == Dancers.State.DANCE
	_check("people dance to lively music", danced, "state %d" % dancers.state)
	await _wait(9.0)
	_check("somebody throws a coin, then they rest", dancers.coins == had + 1 and dancers.state == Dancers.State.REST, "%d coins, state %d" % [dancers.coins - had, dancers.state])


func _test_animals() -> void:
	DayClock.set_hours(11.0)
	await _take(&"alphorn", MusicYard.HORN)
	var pasture: MusicPasture = _yard.pasture
	pasture.howls = 0
	for i: int in 100:
		if pasture.cows.animals.size() > 2:
			break
		await _wait(0.1)
	await _wait(0.5)
	var before: float = _nearest_cows()
	for i: int in 18:
		_key(3 + i % 3, true)
		await _wait(1.7)
		_key(3 + i % 3, false)
		await _wait(0.3)
	await _wait(6.0)
	var after: float = _nearest_cows()
	var closest: float = pasture.cows.animals.map(func(cow: Animal) -> float: return cow.at.distance_to(_player.global_position)).min()
	_check("the cows come to the horn", pasture.cows.animals.size() >= 2 and after < before - 8.0 and closest > 2.5, "%d cows, on average %.0f m, then %.0f m, nearest %.1f m" % [pasture.cows.animals.size(), before, after, closest])
	await _take(&"fife", MusicYard.FIRE + Vector2(-1.0, -4.5))
	for i: int in 80:
		if not pasture.dogs.animals.is_empty():
			break
		await _wait(0.1)
	_key(8, true)
	await _wait(2.5)
	_key(8, false)
	_check("the dog howls along", pasture.howls > 0, "%d dogs" % pasture.dogs.animals.size())


func _nearest_cows() -> float:
	var sum: float = 0.0
	for cow: Animal in _yard.pasture.cows.animals:
		sum += cow.at.distance_to(_player.global_position)
	return sum / maxf(_yard.pasture.cows.animals.size(), 1.0)
