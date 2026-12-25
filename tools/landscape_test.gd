extends Node
## Open tools/landscape_test.tscn and press F6; also works with --headless
## --fixed-fps 60. Plays the bench above Vitznau: is one seated at once, at the
## right place and height, do light and season change, can one get up and walk?

@export var card: StringName = &"maeris_bench"
## The published height is 915 m; our smoothed heights may be a little lower.
@export var height: float = 915.0
@export var height_error: float = 10.0

var _failures: int = 0


func _ready() -> void:
	get_parent().remove_child.call_deferred(self)
	await get_tree().process_frame
	_play.call_deferred(Engine.get_main_loop() as SceneTree)


func _play(tree: SceneTree) -> void:
	tree.root.add_child(self)
	var day_before: float = DayClock.minutes_per_day
	Journey.play(Cards.find(card))
	await Journey.started
	var scene: BenchView = Landscape.running() as BenchView
	await tree.create_timer(0.5).timeout
	var player: Player = scene.player
	var shape: TrueShape = TerrainShape.shared()
	var here := Vector2(player.global_position.x, player.global_position.z)
	var bench: Vector2 = shape.from_swiss(scene.card.middle)
	_check("the bench stands at the given spot", here.distance_to(bench) < 3.0, "%.1f m away" % here.distance_to(bench))
	var above_sea: float = player.global_position.y + TrueShape.SEA_LEVEL_OF_ZERO
	_check("at the right height", absf(above_sea - height) < height_error, "%.0f m" % above_sea)
	_check("one sits at once", player.skill is BenchRest and player.rooted, "")
	_check("the screen is empty", not (player.get_node("Hud") as CanvasLayer).visible, "")
	for i: int in scene.moods().size():
		var mood: Dictionary = scene.moods()[i]
		await scene.use_mood(i)
		_check("light %s" % mood.name, absf(DayClock.hours - float(mood.hour)) < 0.1 and Season.current == StringName(mood.season) and player.skill is BenchRest, "%.1f h, %s" % [DayClock.hours, Season.current])
	var press := InputEventJoypadButton.new()
	press.button_index = JOY_BUTTON_DPAD_RIGHT
	press.pressed = true
	Input.parse_input_event(press)
	await tree.create_timer(3.0).timeout
	_check("the d-pad goes on to the next light", absf(DayClock.hours - float(scene.moods()[0].hour)) < 0.2, "%.1f h" % DayClock.hours)
	scene.set_hour(9.0)
	await tree.create_timer(scene.hour_glide + 0.5).timeout
	_check("the sun wanders to another hour", absf(DayClock.hours - 9.0) < 0.1, "%.2f h" % DayClock.hours)
	await tree.physics_frame
	# With the stick of a controller, as with the keys.
	_stick(1.0)
	await tree.create_timer(3.0).timeout
	_stick(0.0)
	# The bench itself may stand in one direction.
	for key: StringName in [&"move_left", &"move_right"]:
		Input.action_press(key)
		await tree.create_timer(1.0).timeout
		Input.action_release(key)
		if Vector2(player.global_position.x, player.global_position.z).distance_to(here) > 1.2:
			break
	var gone: float = Vector2(player.global_position.x, player.global_position.z).distance_to(here)
	_check("any step gets up and walks on", not player.rooted and gone > 1.0, "%.1f m, %s" % [gone, "still seated" if player.skill is BenchRest else "standing"])
	scene.sit()
	await tree.create_timer(0.3).timeout
	_check("one can sit down again", player.skill is BenchRest, "")
	scene.queue_free()
	await tree.process_frame
	await tree.process_frame
	_check("afterwards the day passes as before", is_equal_approx(DayClock.minutes_per_day, day_before) and Landscape.running() == null, "")
	print("landscape test: %d failure(s)" % _failures)
	tree.quit(1 if _failures > 0 else 0)


func _check(what: String, good: bool, details: String) -> void:
	print("%s  %s   %s" % ["ok  " if good else "FAIL", what, details])
	if not good:
		_failures += 1


func _stick(back: float) -> void:
	var tilt := InputEventJoypadMotion.new()
	tilt.axis = JOY_AXIS_LEFT_Y
	tilt.axis_value = back
	Input.parse_input_event(tilt)
