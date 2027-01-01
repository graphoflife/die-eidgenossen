extends Node
## Open tools/lauberhorn_way_test.tscn and press F6. From the title into the
## mission: the skier stands at the start on skis, and can go back to the title.

## Mission and region <course>_2026, and how high above the sea its start lies at least.
@export var course: String = "lauberhorn"
@export var start_above: float = 2300.0

var _failures: int = 0
var _errors := ErrorCount.new()


func _ready() -> void:
	Options.for_tools = true
	OS.add_logger(_errors)
	_go.call_deferred()


func _go() -> void:
	# The test must outlive the scenes it opens.
	get_parent().remove_child(self)
	get_tree_root().add_child(self)
	await get_tree().process_frame
	get_tree().change_scene_to_file(Journey.TITLE_SCENE)
	await _wait(2.0)
	var pins: Array = MapPage.cards(Cards.all(Cards.MISSIONS)).filter(func(one: Dictionary) -> bool: return one.card.id == course)
	_check("the mission stands on the map and can be begun", pins.size() == 1 and pins[0].has("middle") and pins[0].versions[0].ready, "")
	_check("the place too, with its year", MapPage.walks().any(func(one: Dictionary) -> bool: return one.versions.any(func(version: Dictionary) -> bool: return version.region == course + "_2026" and version.year == 2026)), "")
	_no_errors("the title")
	Journey.play(Cards.find(course))
	var began: int = Time.get_ticks_msec()
	var player: Player = null
	while Time.get_ticks_msec() - began < 400000:
		await get_tree().process_frame
		player = get_tree().get_first_node_in_group(&"player") as Player
		if TerrainShape.place == StringName(course + "_2026") and not Journey.is_busy() and player != null and player.other_way is AlpineSkiing:
			break
	var there: bool = player != null and player.other_way is AlpineSkiing
	_check("on skis at the start", there and TerrainShape.shared().sea_height(player.global_position.y) > start_above, "after %.0f s, %s" % [(Time.get_ticks_msec() - began) / 1000.0, Journey.last_way])
	_check("winter 2026", Season.current == &"winter" and WorldTime.year == 2026, "")
	await _wait(3.0)
	_no_errors("the journey there")
	Journey.to_title()
	await _wait(1.0)
	while Journey.is_busy():
		await get_tree().process_frame
	_check("back to the title", get_tree().current_scene != null and get_tree().current_scene.scene_file_path == Journey.TITLE_SCENE, "")
	_no_errors("the way back")
	OS.remove_logger(_errors)
	print("lauberhorn way test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


## Of scripts and engine: a picture can look right and still be drawn twice.
func _no_errors(part: String) -> void:
	var found: Array[String] = _errors.take()
	_check("no errors on %s" % part, found.is_empty(), "%d: %s" % [found.size(), found[0]] if not found.is_empty() else "")


func get_tree_root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _check(what: String, good: bool, details: String) -> void:
	if not good:
		_failures += 1
	print("%s  %s   %s" % ["ok  " if good else "FAIL", what, details])
