extends Node3D
## Open tools/steps_yard.tscn and press F6, works headless (not with --fixed-fps: the
## sound runs in real time). Sends the player over one ground after the other,
## records what one hears of it into .godot/steps/, and prints how far each sound
## is from the moment a foot really touches the ground.

const FOLDER: String = "res://.godot/steps/"
## Begins the names of the files.
const TAG: String = "after"
const GROUNDS: Array[StringName] = [&"grass", &"dirt", &"gravel", &"stone", &"bridge", &"wood", &"lab"]
const OTHERS: Array[StringName] = [&"tall_grass", &"cobbles", &"leaves", &"snow", &"mud", &"water", &"lab"]
## A foot without a sound within so many seconds counts as silent.
const NEAR: float = 0.12
## Slower feet are only put down beside the other one, m/s.
const STEPS_FROM: float = 0.6
## Every single foot.
const PRINT_FEET: bool = false

var _player: Player
## Around the boards of GROUNDS.
var _room := RoomZone.new()
var _recorder := AudioEffectRecord.new()
var _feet: Array[float] = []
var _sounds: Array[float] = []
var _heard: Dictionary[String, float] = {}
var _began: float = 0.0
var _left: bool = false
var _last: float = -10.0
var _failures: int = 0


func _init() -> void:
	StepsYardShape.strips = GROUNDS
	TerrainShape.use(&"lab")
	TerrainShape._shared = StepsYardShape.new()
	TerrainShape._shared._build()


func _ready() -> void:
	Options.for_tools = true
	Engine.max_fps = 60
	Weather.auto_change = false
	Weather.jump_to(&"clear")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FOLDER))
	_build()
	await _wait(1.5)
	AudioServer.set_bus_mute(AudioServer.get_bus_index(MoodMusic.BUS), true)
	AudioServer.add_bus_effect(0, _recorder)
	await _tour()
	_room.free()
	Sounds.forget_prepared()
	print("steps yard: %d failure(s)" % _failures)
	get_tree().quit(_failures)


func _tour() -> void:
	await _way("walk", GROUNDS, [])
	await _way("run", GROUNDS, [&"run"])
	await _way("others", OTHERS, [])
	await _way("sneak", [&"grass", &"stone", &"lab"], [&"sneak"])
	await _acts()


func _build() -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	body.add_child(shape)
	add_child(body)
	_furnish()
	_player = (load("res://scenes/player.tscn") as PackedScene).instantiate()
	add_child(_player)
	(_player.get_node("Body") as Figure).motion.feet.touched.connect(_on_touched)
	(_player.get_node("Footsteps") as Footsteps).stepped.connect(func(_at: Vector3, _way_: Vector3, _foot: bool, ground: String) -> void:
		_sounds.append(_now())
		_heard[(_player.get_node("Footsteps") as Footsteps)._surface(ground)] = _now()
	)


func _on_touched(left: bool, speed: float, landing: float) -> void:
	# At a walk the legs report some touches twice, in between the other foot has not come down.
	if speed > STEPS_FROM and landing < 0.25 and not (left == _left and _now() - _last < 0.9):
		if _now() - _last > 0.07:
			_feet.append(_now())
		_left = left
		_last = _now()
	if PRINT_FEET:
		print("    %.3f s %s %.1f m/s, landing %.2f" % [_now(), "left" if left else "right", speed, landing])


func _furnish() -> void:
	_room.size = Vector3(8.0, 3.0, StepsYardShape.LONG)
	_room.position = Vector3(0, 1.4, -StepsYardShape.LONG * (GROUNDS.find(&"wood") + 0.5))
	add_child(_room)


func _physics_process(_delta: float) -> void:
	if _player == null:
		return
	StepsYardShape.now = StepsYardShape.at(_player.global_position.z)
	var now: StringName = StepsYardShape.now
	Weather.wetness = 1.0 if now == &"mud" else 0.0
	Weather._snow.fill(1.0 if now == &"snow" else 0.0)
	Season.current = &"summer" if now == &"tall_grass" else &"spring"


## From one end to the other.
func _way(id: String, grounds: Array[StringName], keys: Array[StringName]) -> void:
	StepsYardShape.strips = grounds
	if grounds != GROUNDS and _room.is_inside_tree():
		remove_child(_room)
	_player.put_at(Vector3(0, 0.02, 0.5), 0.0)
	await _wait(0.6)
	_begin()
	if &"sneak" in keys:
		await _tap(&"sneak")
	if &"run" in keys:
		Input.action_press(&"run")
	Input.action_press(&"move_forward")
	var ends: Dictionary = {}
	while _player.global_position.z > -StepsYardShape.LONG * grounds.size() + 1.2 and _now() < 60.0:
		await get_tree().physics_frame
		ends[StepsYardShape.now] = _now()
	Input.action_release(&"move_forward")
	Input.action_release(&"run")
	await _wait(0.9)
	if &"sneak" in keys:
		await _tap(&"sneak")
	_end(id)
	_compare(id)
	_check(grounds.all(func(one: StringName) -> bool: return _heard.has(String(one))), "%s: every ground sounds of itself: %s" % [id, ", ".join(_heard.keys())])
	print("  leaves each ground after: ", ", ".join(ends.keys().map(func(one: StringName) -> String: return "%s %.2f s" % [one, ends[one]])))


## Start and stop, turning, a small and a deep jump, a roll, on the floor of the lab and on grass.
func _acts() -> void:
	for ground: StringName in [&"lab", &"grass"] as Array[StringName]:
		StepsYardShape.strips = [ground]
		_player.put_at(Vector3(0, 0.02, 0.0), 0.0)
		await _wait(0.6)
		_begin()
		for i: int in 3:
			Input.action_press(&"move_forward")
			await _wait(0.5)
			Input.action_release(&"move_forward")
			await _wait(0.7)
		print("  %s: stands from %.2f s" % [ground, _now()])
		for i: int in 4:
			var key: StringName = [&"move_right", &"move_back", &"move_left", &"move_forward"][i]
			Input.action_press(key)
			await _wait(0.10)
			Input.action_release(key)
			await _wait(0.7)
		print("  %s: jumps at %.2f s" % [ground, _now()])
		await _tap(&"jump")
		await _wait(1.6)
		print("  %s: falls 3 m at %.2f s" % [ground, _now()])
		_player.global_position.y += 3.0
		await _wait(1.8)
		print("  %s: rolls at %.2f s" % [ground, _now()])
		Input.action_press(&"move_forward")
		await _tap(&"roll")
		await _wait(0.7)
		Input.action_release(&"move_forward")
		await _wait(1.0)
		_end("acts_" + ground)
		_compare("acts_" + ground)


func _begin() -> void:
	_recorder.set_recording_active(true)
	_began = Time.get_ticks_usec() / 1e6
	_feet.clear()
	_sounds.clear()
	_heard.clear()
	_last = -10.0


func _end(id: String) -> void:
	_recorder.set_recording_active(false)
	var recording: AudioStreamWAV = _recorder.get_recording()
	recording.save_to_wav(ProjectSettings.globalize_path("%s%s_%s.wav" % [FOLDER, TAG, id]))


## Each foot looks for the sound nearest to it.
func _compare(id: String) -> void:
	var errors: Array[float] = []
	var silent: int = 0
	for foot: float in _feet:
		var best: float = INF
		for sound: float in _sounds:
			if absf(sound - foot) < absf(best):
				best = sound - foot
		if absf(best) > NEAR:
			silent += 1
		else:
			errors.append(best * 1000.0)
	var mean: float = 0.0
	for one: float in errors:
		mean += absf(one) / errors.size()
	print("%s: %d feet touch, %d sounds; %d feet silent, the others off by %.0f ms on average" % [id, _feet.size(), _sounds.size(), silent, mean])
	# Starting and stopping, a foot may come down together with the other one: one sound for both.
	_check(silent <= (1 if id.begins_with("acts") else 0) and mean < 20.0 and _sounds.size() - _feet.size() <= (3 if id.begins_with("acts") else 0), "%s: every foot is heard, and when it comes down" % id)


func _check(good: bool, what: String) -> void:
	print(("ok    " if good else "FAIL  ") + what)
	_failures += 0 if good else 1


func _now() -> float:
	return Time.get_ticks_usec() / 1e6 - _began


func _tap(key: StringName) -> void:
	Input.action_press(key)
	await _wait(0.06)
	Input.action_release(key)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
