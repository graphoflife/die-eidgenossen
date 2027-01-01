extends Node
## Open tools/blows_valley.tscn and press F6. Fighting, pickaxe and bow as one hears them in the
## real game: in the valley, with its wind and birds, through the camera behind the player.
## Real keys, real opponents. Records each group into .godot/steps/ and measures how far the
## blows stand out of the surroundings. In real time, or with --write-movie, where the sound is
## mixed picture by picture and a busy computer does not matter; never with --fixed-fps alone.

const FOLDER: String = "res://.godot/steps/"
## Milliseconds.
const STANDS_STILL: int = 250
const PIECE: float = 0.05
## A blow has to stand so far above the surroundings, dB.
const ABOVE: float = 9.0
## Where a flat place is looked for, metres around the start.
const AROUND: float = 60.0
const FREE_AROUND: float = 9.0

## sword, two_hander, halberd, spear, axe, cudgel, dagger, fist, pickaxe, bow, crossbow; empty = all.
@export var only: Array[StringName] = []

var _player: Player
var _shape: TerrainShape
var _recorder := AudioEffectRecord.new()
var _place := Vector3.ZERO
var _bad: Array[Vector3] = []
var _calm: float = -90.0
var _failures: int = 0
var _began: int = 0
var _last_picture: int = 0
var _said: String = ""
## What the blows of this part should meet, and how many did.
var _wants: StringName = &""
var _right: int = 0
var _wrong: int = 0


func _ready() -> void:
	Options.for_tools = true
	get_tree().node_added.connect(_heard)
	Engine.max_fps = 60
	# Only the sound counts: nothing is drawn, which makes a movie much quicker.
	get_viewport().disable_3d = OS.has_feature("movie")
	var world: Node = (load("res://scenes/valley.tscn") as PackedScene).instantiate()
	add_child(world)
	_player = world.get_node("Player")
	_shape = TerrainShape.shared()
	Weather.auto_change = false
	Weather.jump_to(&"clear")
	DayClock.set_hours(10.0)
	DayClock.running = false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FOLDER))
	await _wait(2.0)
	_player.gear.owned.assign(Gear.INFO.keys())
	# The heights know nothing of ditches and stones: only where one really stays standing it is good.
	for attempt: int in 12:
		_place = _flat_place()
		_stand()
		await _wait(0.6)
		if _player.global_position.distance_to(_place) < 0.15:
			break
		_bad.append(_place)
	AudioServer.set_bus_mute(AudioServer.get_bus_index(MoodMusic.BUS), true)
	AudioServer.add_bus_effect(0, _recorder)
	await _wait(2.5)
	await _silence()
	await _record()
	print("took %d s" % (Time.get_ticks_msec() / 1000))
	Sounds.forget_prepared()
	print("blows valley: %d failure(s)" % _failures)
	get_tree().quit(_failures)


func _record() -> void:
	for id: StringName in [&"sword", &"two_hander", &"halberd", &"spear", &"axe", &"cudgel", &"dagger", &"fist"] as Array[StringName]:
		if _wanted(id):
			await _fight(id)
	if _wanted(&"pickaxe"):
		await _quarry()
	for id: StringName in [&"bow", &"crossbow"] as Array[StringName]:
		if _wanted(id):
			await _shoot(id)


## Tells when the picture stood still, and in which moment of the recording.
func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_msec()
	if _last_picture > 0 and now - _last_picture > STANDS_STILL:
		print("  %5.1f s  THE PICTURE STOOD STILL for %d ms" % [(now - _began) / 1000.0, now - _last_picture])
	_last_picture = now


## The flattest dry place near the start, open towards the north for the arrows.
func _flat_place() -> Vector3:
	var middle: Vector3 = _player.global_position
	var best := middle
	var least: float = INF
	for x: int in range(-int(AROUND), int(AROUND), 4):
		for z: int in range(-int(AROUND), int(AROUND), 4):
			var at := Vector2(middle.x + x, middle.z + z)
			var high: float = _shape.height_at(at.x, at.y)
			var worst: float = 0.0
			for step: Vector2 in [Vector2(3, 0), Vector2(-3, 0), Vector2(0, 3), Vector2(0, -3), Vector2(0, -8), Vector2(0, -16)] as Array[Vector2]:
				worst = maxf(worst, absf(_shape.height_at(at.x + step.x, at.y + step.y) - high) / step.length())
				if _shape.water_level_at(at.x + step.x, at.y + step.y) > _shape.height_at(at.x + step.x, at.y + step.y) - 0.2:
					worst += 9.0
			var from := Vector3(at.x, high + 1.3, at.y)
			var free: Dictionary = _player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3(0, 0, -18)))
			worst += 9.0 if not free.is_empty() else 0.0
			# Not among bees and sheep: every blow would sound like flesh.
			worst += 9.0 if worst < least and not HitFinder.spots(_player, from, FREE_AROUND).is_empty() else 0.0
			for one: Vector3 in _bad:
				worst += 9.0 if one.distance_to(Vector3(at.x, high, at.y)) < 6.0 else 0.0
			if worst < least:
				least = worst
				best = Vector3(at.x, high, at.y)
	print("place %s, steepest %.2f" % [best, least])
	return best


func _stand() -> void:
	_player.put_at(_place + Vector3.UP * 0.05, 0.0)
	_player.get_node("CameraRig").set("yaw", 0.0)
	_player.get_node("CameraRig").set("pitch", 0.0)


## To the old place with the weapon still in the hand.
func _back() -> void:
	_player.global_position = _place + Vector3.UP * 0.05
	_player.velocity = Vector3.ZERO
	(_player.get_node("Body") as Node3D).rotation.y = 0.0
	_player.get_node("CameraRig").set("yaw", 0.0)


func _silence() -> void:
	_begin()
	await _wait(2.5)
	_calm = _middle(_pieces(_end("valley_calm")))
	print("  the surroundings: %.1f dB" % _calm)


## Into the air, on a man, on wood, on stone, on a shield, with all force, and blows of others caught:
## first in time, then in the last moment. The times of the parts are printed.
func _fight(id: StringName) -> void:
	await _take(id)
	_begin()
	(_player.skill as Wielding).landed.connect(_met)
	_part("%s, into the air" % id)
	_wants = &""
	await _row(3)
	await _wait(0.6)
	_part("on a man")
	_wants = &"flesh"
	var man: Figure = _man(1.6)
	await _wait(0.5)
	await _row(3)
	await _wait(0.8)
	man.queue_free()
	for material: StringName in [&"wood", &"stone", &"shield"] as Array[StringName]:
		_part("on " + material)
		_wants = material
		_back()
		var post: StaticBody3D = _post(material)
		post.global_position = _ground(0.0, 1.7) + Vector3.UP
		await _wait(0.4)
		await _row(3)
		await _wait(0.7)
		post.queue_free()
	_part("with all force, into the air and on a man")
	_wants = &""
	_back()
	await _hold(&"use", 1.0)
	await _wait(1.4)
	_back()
	_wants = &"flesh"
	man = _man(1.6)
	await _wait(0.4)
	await _hold(&"use", 1.0)
	await _wait(1.8)
	man.queue_free()
	_back()
	await _guard()
	_check(_wrong == 0, "%s: every blow met what the part is called after, %d others" % [id, _wrong])
	_check(_right >= 13, "%s: %d blows met something" % [id, _right])
	_loud("valley_" + id, 14)
	_right = 0
	_wrong = 0


func _row(blows: int) -> void:
	for i: int in blows:
		await _tap(&"use")
		await _wait(0.75)


## A sword comes down on one's own.
func _guard() -> void:
	if not _player.skill is Wielding:
		return
	for late: float in [0.6, 0.6, 0.1, 0.1] as Array[float]:
		_part("caught" if late == 0.6 else "caught in the last moment")
		await get_tree().process_frame
		Input.action_press(&"aim")
		await _wait(late)
		(_player.skill as Wielding).defend(Hit.make(&"sword", 1.0, _player.get_node("Body").global_basis.z, _player.global_position + Vector3.UP))
		await _wait(0.6)
		Input.action_release(&"aim")
		await _wait(1.0)


func _met(what: Object, made_of: StringName) -> void:
	if made_of == _wants or _wants == &"any":
		_right += 1
	else:
		_wrong += 1
		print("    met %s: %s" % [what, made_of])


## Everything of weapons and tools that is played, with its time.
func _heard(node: Node) -> void:
	var player := node as AudioStreamPlayer3D
	if _began > 0 and player != null and player.stream != null and (player.stream.resource_path.contains("/arms/") or player.stream.resource_path.contains("/tools/")):
		print("    %6.2f  %s  %+.1f dB, pitch %.2f, blow at %s" % [(Time.get_ticks_msec() - _began) / 1000.0, player.stream.resource_path.get_file(), player.volume_db, player.pitch_scale, _player.global_position - _place])


func _part(what: String) -> void:
	if what != _said:
		print("  %5.1f s  %s" % [(Time.get_ticks_msec() - _began) / 1000.0, what])
	_said = what


## A thick board of whatever it is to sound like.
func _post(material: StringName) -> StaticBody3D:
	var post := StaticBody3D.new()
	var form := CollisionShape3D.new()
	form.shape = BoxShape3D.new()
	(form.shape as BoxShape3D).size = Vector3(2.4, 3.0, 0.4)
	post.add_child(form)
	post.set_meta(&"made_of", material)
	add_child(post)
	return post


func _quarry() -> void:
	await _take(&"pickaxe")
	var rock := StruckRock.new(LyingRocks.single(_ground(0.0, 1.5) + Vector3.UP * 0.4, 0.8, 0, 0.3))
	add_child(rock)
	await _wait(1.0)
	_begin()
	var burst: Array[bool] = [false]
	rock.burst.connect(func() -> void: burst[0] = true)
	for i: int in 14:
		await _tap(&"use")
		await _wait(1.1)
		if burst[0]:
			break
	await _wait(1.5)
	_check(burst[0], "the boulder bursts")
	_loud("valley_pickaxe", 3)


## Into wood, into earth, and into a man, from fourteen metres.
func _shoot(id: StringName) -> void:
	var post: StaticBody3D = _post(&"wood")
	await _take(id)
	_begin()
	for turn: int in 3:
		_stand()
		var man: Figure = _man(9.0) if turn == 1 else null
		post.global_position = _ground(0.0, 14.0) + Vector3.UP * (1.0 if turn == 0 else -9.0)
		_player.get_node("CameraRig").set("pitch", -0.22 if turn == 2 else 0.0)
		await _wait(0.6)
		await _hold(&"use", 1.4)
		await _wait(0.3)
		if id == &"crossbow":
			await _tap(&"use")
		await _wait(1.6)
		if man != null:
			man.queue_free()
	_loud("valley_" + id, 4)
	post.queue_free()


func _wanted(id: StringName) -> bool:
	return only.is_empty() or id in only


func _take(id: StringName) -> void:
	_stand()
	_player.gear.choose(id)
	_player.gear.draw()
	await _wait(1.2)


func _ground(aside: float, away: float) -> Vector3:
	var at: Vector3 = _place + Vector3(aside, 0, -away)
	at.y = _shape.height_at(at.x, at.z)
	return at


func _man(away: float) -> Figure:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var man: Figure = Fighters.make(Fighters.Kind.MERCENARY, rng)
	man.position = _ground(0.0, away)
	man.rotation.y = PI
	add_child(man)
	man.wake().stays = true
	return man


func _tap(key: StringName) -> void:
	await _hold(key, 0.05)


## Pressed at the beginning of a picture, or nobody sees it as "just pressed".
func _hold(key: StringName, seconds: float) -> void:
	await get_tree().process_frame
	Input.action_press(key)
	await _wait(seconds)
	Input.action_release(key)


func _begin() -> void:
	_began = Time.get_ticks_msec()
	_recorder.set_recording_active(true)


func _end(id: String) -> AudioStreamWAV:
	_recorder.set_recording_active(false)
	var recording: AudioStreamWAV = _recorder.get_recording()
	recording.save_to_wav(ProjectSettings.globalize_path("%s%s.wav" % [FOLDER, id]))
	return recording


## Counts what clearly stands out of the surroundings, and how loud the loudest is.
func _loud(id: String, least: int) -> void:
	var all: PackedFloat32Array = _pieces(_end(id))
	var begins: int = 0
	var before: float = -90.0
	var most: float = -90.0
	for now: float in all:
		if now > _calm + ABOVE and now > before + 6.0:
			begins += 1
		most = maxf(most, now)
		before = now
	_check(begins >= least, "%s: %d blows stand out in %.1f s, at least %d expected; the loudest %.1f dB above the surroundings" % [id, begins, all.size() * PIECE, least, most - _calm])


func _pieces(wav: AudioStreamWAV) -> PackedFloat32Array:
	var data: PackedByteArray = wav.data
	var frame: int = 4 if wav.stereo else 2
	var piece: int = roundi(wav.mix_rate * PIECE) * frame
	var all := PackedFloat32Array()
	for at: int in range(0, data.size() - piece + 1, piece):
		var sum: float = 0.0
		for i: int in range(at, at + piece, frame * 4):
			sum += pow(data.decode_s16(i) / 32768.0, 2.0)
		all.append(linear_to_db(sqrt(sum / (piece / (frame * 4.0))) + 1e-9))
	return all


func _middle(all: PackedFloat32Array) -> float:
	all.sort()
	return all[all.size() / 2]


func _check(good: bool, what: String) -> void:
	print(("ok   " if good else "FAIL ") + what)
	_failures += 0 if good else 1


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
