extends Node
## Two tests: this one, and aeroplane_valley_test_wild.tscn, which flies about without a plan.
## Open tools/aeroplane_valley_test.tscn and press F6, works headless. Flies the
## small aeroplane through the valley; with a window also pictures in .godot/lab/.

const FOLDER: String = "res://.godot/lab/"
const KEYS: Array[StringName] = [&"move_forward", &"move_back", &"move_left", &"move_right", &"run", &"interact"]

## Only fly about, straight at the walls.
@export var wild: bool = false

var _failures: int = 0
var _player: Player
var _plane: Aeroplane
var _heard: Array[StringName] = []
var _eye := Camera3D.new()
var _has_window: bool = DisplayServer.get_name() != "headless"


func _ready() -> void:
	Options.for_tools = true
	HowTo.at_boards = false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FOLDER))
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	get_tree().change_scene_to_file(Journey.SCENES[&"valley"])
	await get_tree().scene_changed
	add_child(_eye)
	_player = get_tree().current_scene.get_node("Player")
	var meadow: ValleyMeadow = get_tree().current_scene.get_node("World/Meadow")
	await _until(func() -> bool: return is_instance_valid(meadow.plane), 10.0)
	_plane = meadow.plane
	await _wait(1.0)
	_plane.happened.connect(func(what: StringName) -> void: _heard.append(what))
	_player.put_at(_plane.global_position + _plane.global_basis * Vector3(-1.9, 0.1, 0.3), _plane.heading())
	await _wait(1.0)
	_check(_plane.above() < 0.3 and _plane.above() > -0.3, "stands on the meadow (%.2f m)" % _plane.above())
	await _look_from("valley_plane", Vector3(-7.0, 1.4, -7.0))
	if not _has_window and not wild:
		await _forbidden(meadow)
	await _rises()
	if wild:
		await _wild()
	else:
		await _lands()
	print("aeroplane valley test: %d failure(s)" % _failures)
	get_tree().quit(_failures)


## A quest may forbid vehicles: then the meadow is empty, and afterwards it is there again.
func _forbidden(meadow: ValleyMeadow) -> void:
	OwnCar.of(_player).allowed = false
	await _wait(1.2)
	_check(not is_instance_valid(meadow.plane) and meadow.get_child_count() == 0, "a quest without vehicles: no aeroplane, no wind sock")
	OwnCar.of(_player).allowed = true
	await _wait(1.2)
	_check(is_instance_valid(meadow.plane), "after it the aeroplane is back")
	_plane = meadow.plane
	_plane.happened.connect(func(what: StringName) -> void: _heard.append(what))


func _rises() -> void:
	await _wait(1.0)
	await _press(&"interact")
	await _wait(0.8)
	_check(_player.other_way is Piloting, "one sits in it")
	var from: Vector3 = _plane.global_position
	_hold([&"move_forward"])
	await _until(func() -> bool: return _plane.flying, 8.0)
	_check(_plane.flying and &"bumped" not in _heard, "rises after %.0f m of meadow" % from.distance_to(_plane.global_position))
	await _wait(2.0)
	await _picture("valley_rises")
	_hold([])


## Straight at the walls all the time, and round about without a plan: it always gets round.
func _wild() -> void:
	var seconds: float = 0.0
	var farthest: float = 0.0
	var bumps: int = 0
	var shots: int = 0
	var random := RandomNumberGenerator.new()
	random.seed = 4
	# With a window every second takes longer.
	while seconds < (30.0 if _has_window else 80.0):
		var keys: Array[StringName] = []
		match random.randi_range(0, 5):
			0: keys = [&"move_left"]
			1: keys = [&"move_right"]
			2: keys = [&"move_back"]
			3: keys = [&"move_forward", &"run"]
		_hold(keys)
		_heard.clear()
		await _wait(1.6)
		seconds += 1.6
		bumps += _heard.count(&"bumped")
		farthest = maxf(farthest, Vector2(_plane.global_position.x, _plane.global_position.z - 36.0).length())
		if shots < 5 and seconds > 3.0 + shots * 5.0:
			shots += 1
			await _picture("valley_fly_%d" % shots)
		if _player.other_way == null or not _plane.flying and _plane.speed < 1.0 and seconds > 20.0:
			break
	_hold([])
	print("      %.0f s, %d bumps, %.0f m from the middle at most, %.0f m high now" % [seconds, bumps, farthest, _plane.above()])
	_check(_player.other_way is Piloting and farthest < 480.0, "never thrown out, never lost")
	_check(bumps <= 6, "seldom touches anything")


func _lands() -> void:
	# From the west along the meadow, as the first time.
	var from: Vector2 = ValleyPlan.point("meadow_start") + Vector2(-150, 6)
	_plane.put_at(TerrainShape.shared().on_ground(from, 34.0), -PI * 0.5)
	_plane.flying = true
	_plane.pace = 26.0
	_plane._in_air = 1.0
	_heard.clear()
	_hold([&"move_forward"])
	await _until(func() -> bool: return &"landed" in _heard, 20.0)
	_hold([])
	await _wait(0.1)
	_hold([&"move_back"])
	await _until(func() -> bool: return _plane.speed < 0.5, 8.0)
	_hold([])
	await _look_from("valley_landed", Vector3(-7.0, 2.4, 6.0))
	_check(&"landed" in _heard and not _plane.flying, "lands on the valley floor (%s)" % ", ".join(_heard))
	await _press(&"interact")
	await _wait(1.2)
	_check(_player.other_way == null and _player.is_on_floor(), "and one gets out")


func _look_from(id: String, from: Vector3) -> void:
	if not _has_window:
		return
	var before: Camera3D = get_viewport().get_camera_3d()
	_eye.far = before.far
	var heart: Vector3 = _plane.global_position + Vector3.UP * 1.3
	_eye.global_position = heart + Basis(Vector3.UP, _plane.heading()) * from
	_eye.look_at(heart)
	_eye.make_current()
	await _picture(id)
	before.make_current()


func _hold(keys: Array) -> void:
	for key: StringName in KEYS:
		if key in keys:
			Input.action_press(key)
		else:
			Input.action_release(key)


func _press(key: StringName) -> void:
	Input.action_press(key)
	await get_tree().physics_frame
	await get_tree().process_frame
	await get_tree().physics_frame
	Input.action_release(key)


func _until(done: Callable, longest: float) -> void:
	var seconds: float = 0.0
	while not done.call() and seconds < longest:
		await get_tree().physics_frame
		seconds += 1.0 / 60.0


func _wait(seconds: float) -> void:
	for i: int in ceili(seconds * 60.0):
		await get_tree().physics_frame


func _picture(id: String) -> void:
	if not _has_window:
		return
	get_tree().paused = true
	for i: int in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(FOLDER + id + ".png")
	get_tree().paused = false


func _check(good: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if good else "FAIL", what])
	if not good:
		_failures += 1
