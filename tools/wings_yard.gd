extends Node3D
## Open tools/wings_yard.tscn and press F6. Birds that take off, as they sound in the game, from the
## compressed files, recorded into .godot/steps/wings.wav for the player's ear; then many at once
## into wings_many.wav. Checks that a flock is one recording, that the sound goes with the bird, that
## none is cut short or begun anew and no two in a row are alike. In real time, never with --fixed-fps.

const FOLDER: String = "res://.godot/steps/"
## Title, sound (small, pigeon, big, water), birds, metres away.
const PARTS: Array[Array] = [
	["one small bird", &"small", 1, 5.0], ["a pigeon", &"pigeon", 1, 5.0],
	["a flock of twelve sparrows", &"small", 12, 6.0], ["a flock of eight pigeons", &"pigeon", 8, 6.0],
	["a duck from the water", &"water", 1, 7.0], ["a crow", &"big", 1, 7.0]]
## Seconds of silence after each.
const PAUSE: float = 0.7
const FLIES := Vector3(1.5, 2.5, -6.0)
## Many at once: so many rounds, seconds apart, each with every kind of PARTS.
const ROUNDS: int = 12
const ROUND_EVERY: float = 0.8
## A sound may end so much before its last sample as far as one can see it from here, seconds.
const UNSEEN: float = 0.12

var _sounds := LifeSounds.new()
var _birds: Array[Animal] = []
var _start: int = 0
var _failures: int = 0
var _recorder := AudioEffectRecord.new()
## Player -> [stream, seconds played so far]
var _heard: Dictionary[AudioStreamPlayer3D, Array] = {}
var _begun: int = 0
var _cut: int = 0
var _strayed: int = 0
var _last: Dictionary[String, String] = {}
var _alike: int = 0


func _ready() -> void:
	Options.for_tools = true
	Weather.auto_change = false
	Weather.jump_to(&"clear")
	add_child(Camera3D.new())
	add_child(_sounds)
	for kind: StringName in _sounds.wings_db:
		for i: int in Sounds.variants(LifeSounds.wings_of(kind)):
			var stream: AudioStream = Sounds.load_sound("%s_%d" % [LifeSounds.wings_of(kind), i + 1])
			_check(stream is AudioStreamWAV and (stream as AudioStreamWAV).format == AudioStreamWAV.FORMAT_QOA and not (stream as AudioStreamWAV).stereo, "%s %d is compressed and mono, %d bytes" % [kind, i + 1, (stream as AudioStreamWAV).data.size()])
	AudioServer.add_bus_effect(0, _recorder)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FOLDER))
	await _wait(0.5)
	_record()
	for part: Array in PARTS:
		await _part(part)
	_save("wings.wav")
	await _many()
	_check(_cut == 0, "%d sounds, %d cut short or begun anew" % [_begun, _cut])
	_check(_strayed == 0, "the sound is where its bird is")
	_check(_alike == 0, "no two alike in a row")
	print("wings yard: %d failure(s)" % _failures)
	get_tree().quit(_failures)


func _physics_process(delta: float) -> void:
	for bird: Animal in _birds:
		bird.at += FLIES * delta
	_sounds.live(delta)
	_watch()


func _part(part: Array) -> void:
	var before: int = _begun
	print("  %5.1f s  %s" % [(Time.get_ticks_msec() - _start) * 0.001, part[0]])
	_take_off(part)
	await _wait(0.3)
	while not _playing().is_empty():
		await get_tree().physics_frame
	_check(_begun - before == 1, "%d birds, %d sound" % [part[2], _begun - before])
	await _wait(PAUSE)
	_forget()


func _many() -> void:
	var before: int = _begun
	_record()
	for i: int in ROUNDS:
		for part: Array in PARTS:
			_take_off(part)
		await _wait(ROUND_EVERY)
	while not _playing().is_empty():
		await get_tree().physics_frame
	_save("wings_many.wav")
	_forget()
	_check(_begun - before > PARTS.size(), "many at once: %d sounds" % (_begun - before))


func _take_off(part: Array) -> void:
	var group := LifeGroup.new()
	var wide: float = float(int(part[2]) > 1)
	for i: int in part[2] as int:
		var bird := Animal.new()
		bird.group = group
		group.members.append(bird)
		bird.at = Vector3(randf_range(-2.5, 2.5) * wide, 0, -float(part[3]) - randf_range(0.0, 3.0) * wide)
	for bird: Animal in group.members:
		_birds.append(bird)
		_sounds.wings(part[1], bird)


## Birds and their flock hold each other: apart, so that both go.
func _forget() -> void:
	for bird: Animal in _birds:
		bird.group = null
	_birds.clear()


## What each player does: a new sound may only begin where the one before has come to its end.
func _watch() -> void:
	for one: Node in find_children("*", "AudioStreamPlayer3D", true, false):
		var player := one as AudioStreamPlayer3D
		var at: float = player.get_playback_position() if player.playing else 0.0
		var known: bool = _heard.has(player)
		if known and (not player.playing or player.stream != _heard[player][0] or at < float(_heard[player][1]) - 0.05):
			if float(_heard[player][1]) < player.get_meta(&"length", 0.0) - UNSEEN:
				_cut += 1
				print("cut at %.2f of %.2f s: %s" % [_heard[player][1], player.get_meta(&"length", 0.0), (_heard[player][0] as AudioStream).resource_path.get_file()])
			_heard.erase(player)
			known = false
		if not player.playing:
			continue
		if not known:
			_begun += 1
			player.set_meta(&"length", player.stream.get_length())
			var file: String = player.stream.resource_path.get_file()
			var kind: String = file.get_basename().rstrip("0123456789")
			_alike += int(_last.get(kind, "") == file)
			_last[kind] = file
		_heard[player] = [player.stream, at]
		_strayed += int(_near(player) > 0.3)


func _playing() -> Array[Node]:
	return find_children("*", "AudioStreamPlayer3D", true, false).filter(func(one: Node) -> bool: return (one as AudioStreamPlayer3D).playing)


func _near(player: AudioStreamPlayer3D) -> float:
	var least: float = INF
	for bird: Animal in _birds:
		least = minf(least, bird.at.distance_to(player.global_position))
	return least


func _record() -> void:
	_start = Time.get_ticks_msec()
	_recorder.set_recording_active(true)


func _save(file: String) -> void:
	_recorder.set_recording_active(false)
	_recorder.get_recording().save_to_wav(ProjectSettings.globalize_path(FOLDER + file))


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _check(good: bool, what: String) -> void:
	print("%s %s" % ["ok  " if good else "FAIL", what])
	if not good:
		_failures += 1
