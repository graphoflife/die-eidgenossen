extends Node
## Open tools/trail_test.tscn and press F6; also works with --headless
## --fixed-fps 60. Lets the walk above Stoos lead the player from end to end,
## faster than a person walks: does it stay on the path, stop at the views,
## let itself be stopped and left, and is there no break on the way?
## trail_test walks the first eighth, _2 to _8 the others, four at a time.

@export var card: StringName = &"stoos_ridge"
@export var test_pace: float = 7.0
## The part of the way that is walked, as shares of its length.
@export var part_from: float = 0.0
@export var part_to: float = 0.125
## Published heights of the view points, metres; our data are smoothed.
@export var summits: Dictionary[String, float] = {"Klingenstock": 1935.0, "Huser Stock": 1904.0, "Fronalpstock": 1922.0}
@export var height_error: float = 16.0
@export var farthest_off: float = 1.6
## Steepest climb along the path that still looks walked, metres per metre.
@export var steepest: float = 1.0

var _failures: int = 0
var _tree: SceneTree
var _walk: TrailWalk


func _ready() -> void:
	get_parent().remove_child.call_deferred(self)
	await get_tree().process_frame
	_play.call_deferred(Engine.get_main_loop() as SceneTree)


func _play(tree: SceneTree) -> void:
	_tree = tree
	tree.root.add_child(self)
	Journey.play(Cards.find(card))
	await Journey.started
	_walk = Landscape.running() as TrailWalk
	await _pass(0.5)
	if part_from == 0.0:
		await _check_hands()
	await _check_way()
	_walk.queue_free()
	await _pass(0.1)
	_check("afterwards the player is free", _player().led == Vector3.ZERO and _player().speed_limit == INF, "")
	print("trail test: %d failure(s)" % _failures)
	tree.quit(1 if _failures > 0 else 0)


func _player() -> Player:
	return _tree.get_first_node_in_group(&"player")


func _pass(seconds: float) -> void:
	await _tree.create_timer(seconds).timeout


func _check_hands() -> void:
	var from: float = _walk.walked
	await _pass(6.0)
	_check("it walks by itself", _walk.walked - from > 5.0, "%.1f m in 6 s" % (_walk.walked - from))
	await _press(JOY_BUTTON_X)
	from = _walk.walked
	await _pass(2.0)
	_check("a button stops it", _walk.mode == TrailWalk.Mode.STILL and _player().velocity.length() < 0.2, "")
	await _press(JOY_BUTTON_X)
	await _pass(1.0)
	_check("the same button goes on", _walk.mode == TrailWalk.Mode.LED, "")
	await _press(JOY_BUTTON_LEFT_STICK)
	await _pass(3.0)
	_check("another pace", _player().velocity.length() > 1.6, "%.2f m/s" % _player().velocity.length())
	_stick(JOY_AXIS_LEFT_X, 1.0)
	await _pass(1.5)
	_stick(JOY_AXIS_LEFT_X, 0.0)
	_check("the stick takes over", _walk.mode == TrailWalk.Mode.FREE and _player().led == Vector3.ZERO, "")
	var yaw: float = _walk.rig.get("yaw")
	_stick(JOY_AXIS_RIGHT_X, 1.0)
	await _pass(0.6)
	_stick(JOY_AXIS_RIGHT_X, 0.0)
	_check("the other stick looks around", absf(angle_difference(yaw, _walk.rig.get("yaw"))) > 0.3, "")
	await _pass(2.5)
	await _press(JOY_BUTTON_X)
	await _pass(0.5)
	_check("one can be led on again", _walk.mode == TrailWalk.Mode.LED, "")


func _check_way() -> void:
	var player: Player = _player()
	player.walk_speed = test_pace
	_walk.paces.assign([test_pace])
	_walk.set_pace(0)
	_walk.view_seconds = 0.2
	for stop: Dictionary in _walk.stops():
		stop.seconds = 0.2
		if summits.has(stop.name):
			var high: float = TerrainShape.shared().sea_height(TerrainShape.shared().trails.trail_heights[_walk._nearest((TerrainShape.shared() as TrueShape).from_swiss(Vector2(stop.at[0], stop.at[1])))])
			_check("height of %s" % stop.name, absf(high - summits[stop.name]) < height_error, "%.0f m, published %.0f m" % [high, summits[stop.name]])
	_walk.go_to(part_from)
	var goal: float = _walk.length() * part_to
	var visited: Array[String] = []
	_walk.arrived_at.connect(func(stop: Dictionary) -> void: visited.append(stop.name))
	var stuck: float = 0.0
	var worst_stuck: float = 0.0
	var stuck_at := Vector2.ZERO
	var off: float = 0.0
	var off_at := Vector2.ZERO
	var fell: int = 0
	var fell_at := Vector2.ZERO
	var was: float = _walk.walked
	var scene: Node = _tree.current_scene
	for step: int in 1200:
		await _pass(0.5)
		var here := Vector2(player.global_position.x, player.global_position.z)
		var away: float = _walk._line[_walk._nearest(here)].distance_to(here) - 1.0
		if away > off:
			off = away
			off_at = here
		if player.moves.busy():
			fell += 1
			fell_at = here
		stuck = stuck + 0.5 if _walk.walked - was < 0.4 and _walk.mode == TrailWalk.Mode.LED else 0.0
		if stuck > worst_stuck:
			worst_stuck = stuck
			stuck_at = here
		if stuck > 6.0:
			_check("free way", false, "stuck at %s, %.0f m" % [here.round(), _walk.walked])
			_walk.go_to((_walk.walked + 6.0) / _walk.length())
			stuck = 0.0
		was = _walk.walked
		if _walk.mode == TrailWalk.Mode.STILL or (part_to < 1.0 and _walk.walked >= goal):
			break
	_check("it reaches the end of this part", _walk.walked > goal - 4.0, "%.0f of %.0f m" % [_walk.walked, goal])
	_check("it stays on the path", off < farthest_off, "at most %.1f m beside it, at %s" % [off, off_at.round()])
	_check("it never gets stuck", worst_stuck < 3.0, "longest %.1f s at %s" % [worst_stuck, stuck_at.round()])
	_check("no fall, no climbing", fell == 0, "%d half seconds, last at %s" % [fell, fell_at.round()])
	# Where the part begins or ends just at a view, it need not stop there.
	var missed: Array[String] = []
	for stop: Dictionary in _walk.stops():
		if stop.far > _walk.length() * part_from + 15.0 and stop.far < goal - 15.0 and stop.name not in visited:
			missed.append(stop.name)
	_check("it stops at every view", missed.is_empty(), "stopped: %s; missed: %s" % [", ".join(visited), ", ".join(missed)])
	_check("no other place was loaded", _tree.current_scene == scene, "")
	var way: GradedWay = TerrainShape.shared().ways[0]
	var climb: float = 0.0
	var climb_at := Vector2.ZERO
	for i: int in range(1, way.line.size() - 1):
		if absf(way.grade_at(i)) > climb:
			climb = absf(way.grade_at(i))
			climb_at = way.line[i]
	_check("nowhere too steep", climb < steepest, "%.0f %% at %s" % [climb * 100.0, climb_at.round()])


func _press(button: JoyButton) -> void:
	for down: bool in [true, false]:
		await _tree.physics_frame
		var press := InputEventJoypadButton.new()
		press.button_index = button
		press.pressed = down
		Input.parse_input_event(press)
		await _tree.physics_frame


func _stick(axis: JoyAxis, tilt: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = tilt
	Input.parse_input_event(event)


func _check(what: String, good: bool, details: String) -> void:
	print("%s  %s   %s" % ["ok  " if good else "FAIL", what, details])
	if not good:
		_failures += 1
