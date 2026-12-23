extends Node
## Open tools/pilatus_test.tscn and press F6. Walks from the saddle to the top
## of the Pilatus, or of another summit. The view is checked by view_test.
## pilatus_test_look, _low, _middle and _high do one part each, at the same time if you like.

const TIME_SCALE: float = 4.0
## The path is climbed from the first share of its length to the second.
@export var climb_from: float = 0.02
@export var climb_to: float = 1.0
@export var summit: StringName = &"pilatus"
@export var look_around: bool = true
@export var climb: bool = true

var _player: CharacterBody3D
var _shape: TrueShape
var _failures: int = 0


func _ready() -> void:
	var place: Node = (load(Journey.scene_of(summit)) as PackedScene).instantiate()
	add_child(place)
	# Travelling on at the border would unload this test; map_test walks there.
	for child: Node in place.get_children():
		if child is WorldEdge:
			child.process_mode = Node.PROCESS_MODE_DISABLED
	_player = place.get_node("Player")
	_shape = TerrainShape.shared()
	Season.use(&"summer")
	Weather.auto_change = false
	Weather.jump_to(&"clear")
	Engine.time_scale = TIME_SCALE
	Engine.physics_ticks_per_second = int(60 * TIME_SCALE)
	Engine.max_physics_steps_per_frame = 40
	# The ground needs a moment until one can stand on it.
	await get_tree().create_timer(1.0).timeout
	if look_around:
		_test_path()
		await _test_border()
		await _test_animals()
	if climb:
		await _test_climb()
	print("pilatus test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


## On a summer morning somebody must be up here besides us.
func _test_animals() -> void:
	DayClock.running = false
	DayClock.set_hours(10.0)
	var life: Node = _player.get_node("../World/SmallLife")
	var seen: Dictionary = {}
	for share: float in [0.15, 0.5, 0.95]:
		var line: PackedVector2Array = _shape.ways[0].line
		_player.global_position = _shape.on_ground(line[int(share * line.size())], 0.2)
		for i: int in 8:
			await get_tree().create_timer(3.0).timeout
			for id: StringName in life.get("kinds"):
				var kind: LifeKind = life.get("kinds")[id]
				if not kind.groups.is_empty():
					seen[id] = maxi(seen.get(id, 0), kind.groups.size())
	_check("mountain animals live here", seen.has(&"choughs") or seen.has(&"marmots") or seen.has(&"chamois"), str(seen))
	_check("no hens on the summit", not (life.get("kinds") as Dictionary).has(&"hens"), "")


func _test_path() -> void:
	var way: GradedWay = _shape.ways[0]
	var steepest: float = 0.0
	for i: int in way.line.size() - 3:
		var a: Vector2 = way.line[i]
		var b: Vector2 = way.line[i + 3]
		steepest = maxf(steepest, absf(_shape.height_at(b.x, b.y) - _shape.height_at(a.x, a.y)) / a.distance_to(b))
	_check("the path is never too steep", steepest < 0.50, "at most %.0f %%" % (steepest * 100.0))


func _test_climb() -> void:
	var line: PackedVector2Array = _shape.ways[0].line
	var first: int = int(climb_from * line.size())
	var last: int = mini(int(climb_to * line.size()), line.size() - 1)
	_player.global_position = _shape.on_ground(line[first], 0.1)
	var rig: Node3D = _player.get_node("CameraRig")
	Input.action_press(&"move_forward")
	var seconds: float = 0.0
	var index: int = first
	var stuck: float = 0.0
	while index < last and stuck < 6.0:
		await get_tree().physics_frame
		seconds += 1.0 / 60.0
		stuck += 1.0 / 60.0
		var here := Vector2(_player.global_position.x, _player.global_position.z)
		while index < last and here.distance_to(line[index]) < 1.8:
			index += 1
			stuck = 0.0
		var to: Vector2 = line[index] - here
		rig.set("yaw", atan2(-to.x, -to.y))
	Input.action_release(&"move_forward")
	await get_tree().create_timer(1.0).timeout
	var there := Vector2(_player.global_position.x, _player.global_position.z)
	_check("one can walk up the path", there.distance_to(line[last]) < 9.0, "at %s after %.0f s" % [there.round(), seconds])


func _test_border() -> void:
	_player.global_position = _shape.on_ground(Vector2(-500, 40), 0.2)
	(_player.get_node("CameraRig") as Node3D).set("yaw", PI * 0.5)
	Input.action_press(&"move_forward")
	await get_tree().create_timer(12.0).timeout
	Input.action_release(&"move_forward")
	# One may slide down along the border, but not over it and not through the ground.
	var end: Vector3 = _player.global_position
	_check("the wall behind the border holds", end.x > -513.0 and end.y > _shape.height_at(end.x, end.z) - 0.6, "at %s, ground %.1f" % [end.round(), _shape.height_at(end.x, end.z)])


func _check(what: String, passed: bool, detail: String) -> void:
	if not passed:
		_failures += 1
	print("%s  %s (%s)" % ["ok  " if passed else "FAIL", what, detail])
