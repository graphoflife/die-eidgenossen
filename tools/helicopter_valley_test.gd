extends Node
## Open tools/helicopter_valley_test.tscn and press F6, works headless. The place
## of the helicopter in the valley; with a window also pictures in .godot/lab/.

const FOLDER: String = "res://.godot/lab/"

var _failures: int = 0
var _player: Player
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
	var place: HeliPlace = get_tree().current_scene.get_node("World/HeliPlace")
	await _until(func() -> bool: return is_instance_valid(place.craft), 10.0)
	var craft: Helicopter = place.craft
	var town: float = Vector2(craft.global_position.x, craft.global_position.z).length()
	_player.put_at(craft.global_position + craft.global_basis * Vector3(-2.6, 0.1, -0.6), craft.heading())
	await _wait(1.5)
	_check(absf(craft.above()) < 0.3 and craft.global_basis.y.y > 0.99, "stands level on the grass (%.2f m), %.0f m from the well" % [craft.above(), town])
	_free_around(craft.global_position)
	await _look_from("heli_place", craft, Vector3(-15.0, 6.0, 14.0))
	await _look_from("heli_place_low", craft, Vector3(-9.0, 1.7, -11.0))
	var allowed := OwnCar.of(_player)
	allowed.allowed = false
	await _wait(1.2)
	_check(not is_instance_valid(place.craft) and place.get_child_count() == 0, "a quest without vehicles: no helicopter, no ring, no sock")
	allowed.allowed = true
	await _wait(1.2)
	_check(is_instance_valid(place.craft), "after it all is back")
	craft = place.craft
	await _wait(0.5)
	Input.action_press(&"interact")
	await _wait(0.1)
	Input.action_release(&"interact")
	await _wait(0.9)
	_check(_player.other_way != null and craft.driver == _player, "E: one sits in it")
	Input.action_press(&"jump")
	await _wait(3.0)
	Input.action_release(&"jump")
	_check(craft.flying and craft.above() > 4.0, "rises: %.0f m" % craft.above())
	await _look_from("heli_place_up", craft, Vector3(-16.0, 5.0, 14.0))
	allowed.allowed = false
	await _wait(1.2)
	_check(is_instance_valid(craft) and craft.driver == _player, "nobody loses it in the middle of the air")
	allowed.allowed = true
	print("helicopter valley test: %d failure(s)" % _failures)
	get_tree().quit(_failures)


## No tree, wall or stone where it lands.
func _free_around(at: Vector3) -> void:
	var ball := SphereShape3D.new()
	ball.radius = 6.0
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.transform.origin = at + Vector3.UP * 7.0
	var found: Array[Dictionary] = _eye.get_world_3d().direct_space_state.intersect_shape(query)
	var other: Array = found.map(func(hit: Dictionary) -> Object: return hit.collider).filter(func(one: Object) -> bool: return one is not Vehicle and one is not Player)
	_check(other.is_empty(), "nothing stands in its way %s" % str(other))


func _until(done: Callable, longest: float) -> void:
	var seconds: float = 0.0
	while not done.call() and seconds < longest:
		await get_tree().physics_frame
		seconds += 1.0 / 60.0


func _wait(seconds: float) -> void:
	for i: int in ceili(seconds * 60.0):
		await get_tree().physics_frame


func _look_from(id: String, craft: Node3D, from: Vector3) -> void:
	if not _has_window:
		return
	var before: Camera3D = get_viewport().get_camera_3d()
	_eye.global_position = craft.global_transform * from
	_eye.look_at(craft.global_position + Vector3.UP * 1.0)
	_eye.make_current()
	get_tree().paused = true
	for i: int in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(FOLDER + id + ".png")
	get_tree().paused = false
	before.make_current()


func _check(good: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if good else "FAIL", what])
	if not good:
		_failures += 1
