extends Node
## Open tools/lab_sky_test.tscn and press F6, works headless. The real sky in the
## lab: weather, hour and season arrive from the menu and from F1, the lane with
## snow keeps its winter, and "back to lab light" really restores everything. In a
## window it also takes pictures into .godot/lab/.

const FOLDER: String = "res://.godot/lab/"
## name, weather, time, season
const PICTURES: Array[Array] = [["noon", &"fair", &"noon", &"summer"], ["dusk", &"fair", &"dusk", &"summer"], ["night", &"clear", &"night", &"summer"],
	["rain", &"rain", &"afternoon", &"summer"], ["storm", &"thunderstorm", &"night", &"summer"], ["snow", &"snowfall", &"noon", &"winter"]]

## Lane that is seen in the pictures.
@export var lane: StringName = &"carry"

var _failures: int = 0
var _errors := ErrorCount.new()
var _light: LabLight
var _hall: LabHall


func _ready() -> void:
	OS.add_logger(_errors)
	Options.for_tools = true
	HowTo.at_boards = false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FOLDER))
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	get_tree().change_scene_to_file(Journey.SCENES[&"lab"])
	while get_tree().get_first_node_in_group(&"lab") == null:
		await get_tree().process_frame
	_hall = get_tree().get_first_node_in_group(&"lab")
	_light = get_tree().get_first_node_in_group(LabLight.GROUP)
	while not _hall._waiting.is_empty():
		await get_tree().process_frame
	_hall.go_to(lane)
	await _wait(1.5)
	_check(not _light.is_open and _skies() == 1 and _is_calm(), "it begins in the light of the lab", _state())
	await _picture("sky_lab")
	var before: String = _state()

	# As the menu does it, with the game stopped.
	var page: LabSkyPage = await _open_page()
	for one: Array in PICTURES:
		var from: int = Time.get_ticks_msec()
		_choose(page, 0, one[1])
		_choose(page, 1, one[2])
		_choose(page, 2, one[3])
		while not _light.is_open and Time.get_ticks_msec() - from < 20000:
			await get_tree().process_frame
		if one == PICTURES[0]:
			print("      the first real sky after %d ms" % (Time.get_ticks_msec() - from))
		_check(_light.is_open and _skies() == 1, "%s: one sky, the real one" % one[0], str(_skies()))
		_check(Weather.weights[one[1]] == 1.0 and Season.current == one[3] and absf(DayClock.hours - LabSkyPage.hour_of(one[2])) < 1.1, "%s: weather, hour and season arrive" % one[0], _state())
		if one[0] == "snow":
			_check(Weather.snow_cover_at(0.0) > 0.7 and Weather.snowfall_at(0.0) > 0.3, "snow falls and lies", "%.2f" % Weather.snow_cover_at(0.0))
		if one[0] in ["rain", "storm"]:
			_check(Weather.rainfall_at(0.0) > 0.5 and Weather.wetness > 0.9, "rain falls and the floor is wet", "")
		Pause.close()
		await _wait(2.5)
		await _picture("sky_" + one[0])
		page = await _open_page()
	_check(LabParts._open == 1.0, "the shapes know of the open air", "")
	_choose(page, 0, LabSkyPage.LAB)
	Pause.close()
	await _wait(0.5)
	var clothes: Array[Node] = get_tree().current_scene.find_children("*", "Figure", true, false)
	_check(not clothes.is_empty() and clothes.all(func(one: Node) -> bool: return (one as Figure)._snowed < 0.01), "no snow is left on the clothes", "%d figures" % clothes.size())
	_check(not _light.is_open and _skies() == 1 and _is_calm() and _state() == before, "back to lab light restores it", "%s, was %s" % [_state(), before])
	_check(LabParts._open == 0.0 and LabParts._dark == 0.0 and is_zero_approx(Weather.snow_cover_at(0.0)) and is_zero_approx(Weather.wetness), "dry, bare and even again", "")
	await _picture("sky_lab_again")

	# As F1 does it: it only tells the owners.
	Weather.change_to(&"overcast")
	await _until_open()
	_check(_light.is_open, "F1, weather: the real sky comes", "")
	_light.to_lab()
	DayClock.set_hours(20.0)
	await _until_open()
	_check(_light.is_open and absf(DayClock.hours - 20.0) < 0.1, "F1, hour: the real sky comes, the hour stays", _state())
	_light.to_lab()
	Weather.change_to(&"clear")
	await _until_open()
	_check(_light.is_open, "F1, clear: also that is the real sky", "")
	_light.to_lab()
	Season.use(&"autumn")
	await _until_open()
	_check(_light.is_open and Season.current == &"autumn", "F1, season: the real sky comes", _state())
	var row: Array[Node] = get_tree().current_scene.find_children("*", "Button", true, false).filter(func(one: Node) -> bool: return (one as Button).text == "Back to lab light")
	_check(row.size() == 1, "F1 has the way back", str(row.size()))

	# The lane with snow brings its winter and gives back what was there.
	_hall.go_to(&"snow")
	await _wait(0.5)
	_check(Season.current == &"winter", "winter on the hill", _state())
	_hall.go_to(lane)
	await _wait(0.5)
	_check(Season.current == &"autumn", "and autumn again beside it", _state())
	_hall.go_to(&"snow")
	await _wait(0.5)
	if not row.is_empty():
		(row[0] as Button).pressed.emit()
	await _wait(0.5)
	_check(not _light.is_open and Season.current == &"winter", "lab light on the hill leaves it winter", _state())
	_hall.go_to(lane)
	await _wait(0.5)
	_check(not _light.is_open and _is_calm(), "and summer beside it, still in lab light", _state())

	# Leaving while the sky is just being built.
	_light.use_weather(&"rain")
	get_tree().current_scene.queue_free()
	await _wait(0.5)
	_check(LabParts._open == 0.0, "leaving in the middle of it leaves nothing", "")
	var found: Array[String] = _errors.take().filter(func(one: String) -> bool: return not one.begins_with("NO GRAB"))
	_check(found.is_empty(), "no errors", "" if found.is_empty() else str(found.slice(0, 4)))
	print("lab sky test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _open_page() -> LabSkyPage:
	var page := LabSkyPage.new(_light)
	Pause.open("", page)
	for i: int in 3:
		await get_tree().process_frame
	return page


func _choose(page: LabSkyPage, row: int, what: StringName) -> void:
	page._rows[row]._set_to(what)


func _until_open() -> void:
	var from: int = Time.get_ticks_msec()
	while not _light.is_open and Time.get_ticks_msec() - from < 20000:
		await get_tree().process_frame
	await _wait(0.2)


func _skies() -> int:
	return get_tree().current_scene.find_children("*", "WorldEnvironment", true, false).size()


func _is_calm() -> bool:
	return Weather.target_state == &"clear" and Weather.weights[&"clear"] == 1.0 and Season.current == &"summer" and absf(DayClock.hours - _light.hour) < 0.05


func _state() -> String:
	return "%s %s %.1f h" % [Weather.target_state, Season.current, DayClock.hours]


func _picture(what: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(FOLDER + what + ".jpg", 0.9)
	print("      %s: %d fps" % [what, Engine.get_frames_per_second()])


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _check(good: bool, what: String, detail: String) -> void:
	print("%s  %s   %s" % ["ok  " if good else "FAIL", what, detail])
	if not good:
		_failures += 1
