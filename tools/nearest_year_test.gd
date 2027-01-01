extends Node
## Flies to a modelled place in a year in which it was not made: it has to be there all the same,
## and the year stays as it was.

@export var from := Vector2(640400, 161600)
@export var goal := Vector2(638095, 159482)
@export var place: StringName = &"lauberhorn_2026"
## A node that only the finished place has.
@export var shows: String = "CourseRibbon"
@export var year: int = 2025
@export var limit: float = 200.0

var _failures: int = 0
var _errors := ErrorCount.new()


func _ready() -> void:
	OS.add_logger(_errors)
	process_mode = Node.PROCESS_MODE_ALWAYS
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	WorldTime.use(year)
	Season.use(&"winter")
	DayClock.set_hours(12.0)
	Weather.auto_change = false
	Weather.jump_to(&"clear")
	OpenShape.choose(from)
	get_tree().change_scene_to_file(Journey.scene_of(&"open"))
	await get_tree().create_timer(3.0).timeout
	var player: Player = get_tree().get_first_node_in_group(&"player")
	Flying.toggle(player)
	var began: int = Time.get_ticks_msec()
	var here := Vector2.ZERO
	while TerrainShape.place != place and Time.get_ticks_msec() - began < limit * 1000.0:
		player = get_tree().get_first_node_in_group(&"player")
		if player == null:
			await get_tree().process_frame
			continue
		var land: TrueShape = TerrainShape.shared()
		here = land.to_swiss(player.global_position.x, player.global_position.z)
		var way: Vector2 = goal - here
		var over: float = player.global_position.y - land.height_at(player.global_position.x, player.global_position.z)
		player.get_node(^"CameraRig").set("yaw", atan2(-way.x, way.y))
		_hold(&"move_forward", way.length() > 150.0)
		_hold(&"jump", over < 150.0)
		_hold(&"sneak", over > 320.0)
		await get_tree().process_frame
	for action: StringName in [&"move_forward", &"jump", &"sneak"]:
		Input.action_release(action)
	for i: int in 60:
		await get_tree().process_frame
	_check("the place is there", TerrainShape.place == place, "%s after %.0f s, %.0f m from its middle" % [TerrainShape.place, (Time.get_ticks_msec() - began) / 1000.0, here.distance_to(goal)])
	_check("with what belongs to it", shows == "" or not get_tree().root.find_children("*", shows, true, false).is_empty() or get_tree().root.find_child(shows, true, false) != null, shows)
	_check("the year has not changed", WorldTime.year == year, str(WorldTime.year))
	_check("no errors", _errors.take().is_empty(), "")
	print("nearest year test: %d failure(s)" % _failures)
	Journey.farewell.quit(_failures)


func _hold(action: StringName, on: bool) -> void:
	if on:
		Input.action_press(action)
	else:
		Input.action_release(action)


func _check(what: String, good: bool, how: String) -> void:
	_failures += int(not good)
	print("%s  %s  (%s)" % ["ok  " if good else "FAIL", what, how])
