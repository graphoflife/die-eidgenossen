extends Node
## Whoever turns back while the next place stands ready keeps the one they are in: with all its trees, on the
## screen and in the register an axe asks. Works with --headless.

@export var from := Vector2(668600, 233500)
## Along z, towards the end of the place, metres before it.
@export var begins: float = 60.0
@export var limit: float = 200.0

var _failures: int = 0


func _ready() -> void:
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	Season.use(&"summer")
	Weather.auto_change = false
	Weather.jump_to(&"clear")
	get_tree().create_timer(limit, true, false, true).timeout.connect(func() -> void:
		_check(false, "in time, %s %s" % [WorldStream.State.keys()[Journey.stream.state], Journey.stream.doing])
		_end())
	OpenShape.choose(from)
	get_tree().change_scene_to_file(Journey.scene_of(&"open"))
	await get_tree().create_timer(3.0).timeout
	var stream: WorldStream = Journey.stream
	var shape := TerrainShape.shared() as TrueShape
	var player: Player = get_tree().get_first_node_in_group(&"player")
	player.put_at(shape.on_ground(Vector2(0.0, shape.half - begins), 0.1), PI)
	player.get_node(^"CameraRig").set("yaw", PI)
	var before: int = _known()
	_check(before > 100, "a wood stands here, %d trees" % before)
	Input.action_press(&"move_forward")
	while stream.doing != "wait":
		await get_tree().process_frame
	Input.action_release(&"move_forward")
	var place: Node = get_tree().current_scene
	player.global_position = shape.on_ground(Vector2.ZERO, 0.1)
	while stream.state != WorldStream.State.HOME:
		await get_tree().process_frame
	# What was built for nothing is taken away some milliseconds in each picture.
	while stream.get_children().any(func(one: Node) -> bool: return one is PlaceLoader):
		await get_tree().process_frame
	_check(get_tree().current_scene == place and stream.arrived == 0, "it is still the same place")
	_check(_known() == before, "and all its trees are known, %d of %d" % [_known(), before])
	_end()


func _known() -> int:
	return StandingTrees.around(Vector3.ZERO, 400.0).size()


func _check(good: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if good else "FAIL", what])
	_failures += 0 if good else 1


func _end() -> void:
	print("given up test: %d failure(s)" % _failures)
	Journey.farewell.quit(_failures)
