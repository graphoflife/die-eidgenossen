extends Node
## Open tools/sound_check.tscn and press F6. Records what the game sounds like
## in several situations to user://sound_check/ and prints how loud each is.
## Also works with --headless, so the mix can be measured without loudspeakers.

const FOLDER: String = "user://sound_check/"
## Seconds per situation, and before the recording starts.
const SECONDS: float = 12.0
const SETTLE: float = 2.5
## Only situations whose name begins with one of these; empty = all.
const ONLY: Array[String] = []

const SCENES: Array[Dictionary] = [
	{name = "clear_noon_hamlet", place = "entlebuch_1478", at = Vector2(-203, 68), weather = &"clear", hour = 11.0, season = &"spring"},
	{name = "clear_dawn_wood", place = "entlebuch_1478", at = Vector2(200, 90), weather = &"clear", hour = 5.3, season = &"spring"},
	{name = "clear_summer_meadow", place = "entlebuch_1478", at = Vector2(-150, 60), weather = &"clear", hour = 14.0, season = &"summer"},
	{name = "clear_winter_noon", place = "entlebuch_1478", at = Vector2(-150, 60), weather = &"clear", hour = 13.5, season = &"winter"},
	{name = "clear_night", place = "entlebuch_1478", at = Vector2(-150, 60), weather = &"clear", hour = 23.0, season = &"autumn"},
	{name = "river_bank", place = "entlebuch_1478", at = Vector2(-318, 96), weather = &"clear", hour = 11.0, season = &"spring"},
	{name = "walk_grass", place = "entlebuch_1478", at = Vector2(-150, 60), weather = &"clear", hour = 11.0, season = &"spring", walk = true},
	{name = "run_grass", place = "entlebuch_1478", at = Vector2(-150, 60), weather = &"clear", hour = 11.0, season = &"spring", walk = true, run = true},
	{name = "rain_hamlet", place = "entlebuch_1478", at = Vector2(-203, 68), weather = &"rain", hour = 11.0, season = &"spring"},
	{name = "rain_inn", place = "entlebuch_1478", at = Vector2(-218.5, 76), weather = &"rain", hour = 11.0, season = &"spring", up = 1.2},
	{name = "thunderstorm", place = "entlebuch_1478", at = Vector2(-150, 60), weather = &"thunderstorm", hour = 16.0, season = &"summer", strike = true},
	{name = "town_noon", place = "lucerne_1478", at = Vector2(-101, 7), weather = &"clear", hour = 11.0, season = &"spring"},
	{name = "town_bridge", place = "lucerne_1478", at = Vector2(55, 31), weather = &"clear", hour = 11.0, season = &"spring", up = 3.0},
	{name = "town_mills", place = "lucerne_1478", at = Vector2(-380, 40), weather = &"clear", hour = 11.0, season = &"spring", up = 3.0},
	{name = "town_rain", place = "lucerne_1478", at = Vector2(-101, 7), weather = &"rain", hour = 11.0, season = &"spring"},
	{name = "town_bell", place = "lucerne_1478", at = Vector2(400, -300), weather = &"clear", hour = 11.995, season = &"spring", up = 3.0},
]


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	Weather.auto_change = false
	await get_tree().process_frame
	get_tree().current_scene = null
	var here: String = ""
	var recorder := AudioEffectRecord.new()
	for scene: Dictionary in SCENES:
		if not ONLY.is_empty() and not ONLY.any(func(start: String) -> bool: return (scene.name as String).begins_with(start)):
			continue
		if scene.place != here:
			here = scene.place
			get_tree().change_scene_to_file("res://scenes/%s.tscn" % here)
			await get_tree().scene_changed
			# After the limiter: exactly what reaches the loudspeakers.
			if AudioServer.get_bus_effect_count(0) < 2:
				AudioServer.add_bus_effect(0, recorder)
		await _record(scene, recorder)
	print("sound check: files in %s" % ProjectSettings.globalize_path(FOLDER))
	get_tree().quit()


func _record(scene: Dictionary, recorder: AudioEffectRecord) -> void:
	Season.use(scene.season)
	DayClock.set_hours(scene.hour)
	Weather.jump_to(scene.weather)
	var player: CharacterBody3D = get_tree().current_scene.get_node("Player")
	player.global_position = TerrainShape.shared().on_ground(scene.at, scene.get("up", 0.4))
	player.velocity = Vector3.ZERO
	if scene.get("walk", false):
		Input.action_press(&"move_forward")
	if scene.get("run", false):
		Input.action_press(&"run")
	await get_tree().create_timer(SETTLE).timeout
	recorder.set_recording_active(true)
	if scene.get("strike", false):
		Weather.strike(700.0)
	await get_tree().create_timer(SECONDS).timeout
	recorder.set_recording_active(false)
	Input.action_release(&"move_forward")
	Input.action_release(&"run")
	var recording: AudioStreamWAV = recorder.get_recording()
	recording.save_to_wav(FOLDER + scene.name + ".wav")
	print("%-22s %s" % [scene.name, _loudness(recording)])


## Average and peak in dB of a 16 bit recording.
func _loudness(recording: AudioStreamWAV) -> String:
	var data: PackedByteArray = recording.data
	var sum: float = 0.0
	var top: float = 0.0
	for i: int in range(0, data.size() - 1, 2):
		var value: float = data.decode_s16(i) / 32768.0
		sum += value * value
		top = maxf(top, absf(value))
	return "average %.1f dB, peak %.1f dB" % [linear_to_db(sqrt(sum / maxf(data.size() * 0.5, 1.0)) + 1e-6), linear_to_db(top + 1e-6)]
