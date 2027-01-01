class_name Sounds
extends RefCounted
## Loads sounds, makes players and builds the buses. A real recording in
## assets/audio/recorded/ with the same name replaces the calculated file.
##
## Near and Far (voices with a little and with much echo) run into Outside,
## which walls muffle. Inside and Steps do not go through walls.

const OUTSIDE: StringName = &"Outside"
const INSIDE: StringName = &"Inside"
const NEAR: StringName = &"Near"
const FAR: StringName = &"Far"
const STEPS: StringName = &"Steps"
const FOLDER: String = "res://assets/audio/"
const RECORDED: String = "res://assets/audio/recorded/"
const ENDINGS: Array[String] = [".wav", ".ogg", ".mp3"]
## The loudest the game may ever get.
const CEILING_DB: float = -1.0

## id > path of the file, and id > number of versions; both are looked up once.
static var _paths: Dictionary = {}
static var _counts: Dictionary = {}
static var _last: Dictionary = {}
## Paths being loaded in the background (false = somebody already waits for it), and path > sound that stays ready.
static var _asked: Dictionary[String, bool] = {}
static var _held: Dictionary[String, AudioStream] = {}
## Parts of a place may be built on several cores at once. Never read from the disk while holding it:
## the player's next step or blow would wait for all of that.
static var _lock := Mutex.new()


## Loads all versions of these sounds in the background and keeps them: the
## first reading from the disk may stop the picture for 20 ms.
static func prepare(ids: Array[StringName]) -> void:
	for id: StringName in ids:
		for i: int in maxi(variants(id), 1):
			var path: String = _path("%s_%d" % [id, i + 1] if variants(id) > 0 else String(id))
			_lock.lock()
			if not _held.has(path) and not _asked.has(path) and ResourceLoader.exists(path) and ResourceLoader.load_threaded_request(path) == OK:
				_asked[path] = true
			_lock.unlock()


## False while a sound without versions is still being read in the background.
static func is_read(id: StringName) -> bool:
	_lock.lock()
	var busy: bool = _is_busy(_path(id))
	_lock.unlock()
	return not busy


static func _is_busy(path: String) -> bool:
	return _asked.has(path) and (not _asked[path] or ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS)


static func forget_prepared() -> void:
	for path: String in _asked.keys():
		_open(path)
	_lock.lock()
	_held.clear()
	_lock.unlock()


static func _open(path: String) -> AudioStream:
	_lock.lock()
	var held: AudioStream = _held.get(path)
	var mine: bool = held == null and _asked.get(path, false)
	if mine:
		_asked[path] = false
	_lock.unlock()
	if held != null:
		return held
	if not mine:
		return load(path)
	held = ResourceLoader.load_threaded_get(path)
	_lock.lock()
	_held[path] = held
	_asked.erase(path)
	_lock.unlock()
	return held


static func load_sound(id: StringName, looped: bool = false) -> AudioStream:
	var stream: AudioStream = _open(_path(id))
	if not looped:
		return stream
	if stream is AudioStreamWAV:
		var wave: AudioStreamWAV = stream
		wave.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wave.loop_begin = 0
		wave.loop_end = int(wave.get_length() * wave.mix_rate)
	else:
		stream.set(&"loop", true)
	return stream


## One of id_1, id_2 and so on, never the same twice in a row. All existing
## versions are used; the number older callers give is not needed any more.
static func pick(id: StringName, _count: int = 0) -> AudioStream:
	_lock.lock()
	var many: int = variants(id)
	var now: int = randi_range(1, many)
	if many > 1 and now == _last.get(id, 0):
		now = now % many + 1
	_last[id] = now
	_lock.unlock()
	return load_sound("%s_%d" % [id, now])


## The same for whoever must not wait: only a version that has been read, else null. While a whole place is
## being read, a sound asked for in that moment comes last, and the picture once stood still for 1.7 s.
static func pick_ready(id: StringName) -> AudioStream:
	_lock.lock()
	var ready: Array[int] = []
	for i: int in variants(id):
		var path: String = _path("%s_%d" % [id, i + 1])
		if not _is_busy(path):
			ready.append(i + 1)
	if ready.size() > 1:
		ready.erase(_last.get(id, 0))
	var now: int = 0 if ready.is_empty() else ready.pick_random()
	if now > 0:
		_last[id] = now
	_lock.unlock()
	return load_sound("%s_%d" % [id, now]) if now > 0 else null


static func variants(id: StringName) -> int:
	_lock.lock()
	if not _counts.has(id):
		# Recorded and calculated versions of one sound are not mixed.
		var recorded: bool = _find(RECORDED, id + "_1") != ""
		var many: int = 0
		while _find(RECORDED if recorded else FOLDER, "%s_%d" % [id, many + 1]) != "":
			many += 1
		_counts[id] = many
	var found: int = _counts[id]
	_lock.unlock()
	return found


static func player(parent: Node, id: StringName, bus: StringName, looped: bool = false) -> AudioStreamPlayer:
	var result := AudioStreamPlayer.new()
	result.stream = load_sound(id, looped)
	result.bus = bus
	parent.add_child(result)
	return result


## unit_size: distance in metres at which it is as loud as recorded.
static func player_3d(parent: Node, id: StringName, volume_db: float, unit_size: float,
		bus: StringName = INSIDE, looped: bool = false) -> AudioStreamPlayer3D:
	var result := AudioStreamPlayer3D.new()
	result.stream = load_sound(id, looped)
	result.volume_db = volume_db
	result.unit_size = unit_size
	result.bus = bus
	parent.add_child(result)
	return result


## A bus may only run into one that was made before it.
static func make_buses() -> void:
	if AudioServer.get_bus_index(OUTSIDE) >= 0:
		return
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = CEILING_DB
	AudioServer.add_bus_effect(0, limiter)
	_add_bus(OUTSIDE, &"Master", [AudioEffectLowPassFilter.new()])
	_add_bus(INSIDE, &"Master", [_echo(0.35, 0.55, 12.0)])
	_add_bus(NEAR, OUTSIDE, [_echo(0.5, 0.6, 25.0)])
	_add_bus(FAR, OUTSIDE, [_echo(0.85, 0.75, 140.0)])
	_add_bus(STEPS, &"Master", [_echo(0.35, 0.55, 12.0)])


static func echo_of(bus: StringName) -> AudioEffectReverb:
	return AudioServer.get_bus_effect(AudioServer.get_bus_index(bus), 0)


static func _add_bus(id: StringName, into: StringName, effects: Array[AudioEffect]) -> void:
	AudioServer.add_bus()
	var index: int = AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, id)
	AudioServer.set_bus_send(index, into)
	for effect: AudioEffect in effects:
		AudioServer.add_bus_effect(index, effect)


static func _echo(size: float, damping: float, pause_ms: float) -> AudioEffectReverb:
	var echo := AudioEffectReverb.new()
	echo.room_size = size
	echo.damping = damping
	echo.predelay_msec = pause_ms
	echo.predelay_feedback = 0.0
	echo.hipass = 0.15
	echo.dry = 1.0
	echo.wet = 0.0
	return echo


static func _path(id: StringName) -> String:
	_lock.lock()
	if not _paths.has(id):
		var recorded: String = _find(RECORDED, id)
		_paths[id] = recorded if recorded != "" else FOLDER + id + ".wav"
	var found: String = _paths[id]
	_lock.unlock()
	return found


static func _find(folder: String, id: String) -> String:
	for ending: String in ENDINGS:
		if ResourceLoader.exists(folder + id + ending):
			return folder + id + ending
	return ""
