extends Node
## Open tools/car_town_test.tscn and press F6, works headless. Calls the car in
## the narrow streets of Lucerne in 1478 and drives through one. With a window
## it takes pictures into .godot/car_land/.

const FOLDER: String = "res://.godot/car_land/"
const STREETS: Array[String] = ["Kapellgasse", "Weggisgasse", "Krongasse", "Burgergasse"]
const LONGEST: float = 16.0

var _failures: int = 0
var _player: Player
var _has_window: bool = DisplayServer.get_name() != "headless"


func _ready() -> void:
	Options.for_tools = true
	HowTo.at_boards = false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FOLDER))
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	Weather.auto_change = false
	get_tree().change_scene_to_file(Journey.scene_of(&"lucerne_1478"))
	await get_tree().scene_changed
	_player = get_tree().current_scene.get_node("Player")
	await _wait(2.0)
	for called: String in STREETS:
		await _call(called)
	await _drive(STREETS[0])
	print("car town test: %d failure(s)" % _failures)
	get_tree().quit(_failures)


func _call(street: String) -> void:
	var line: PackedVector2Array = Plan1478.street(street)
	var middle: Vector2 = line[line.size() / 2]
	_player.on_foot()
	_player.put_at(_on_street(middle), 0.0)
	await _wait(0.8)
	var own := OwnCar.of(_player)
	if is_instance_valid(own.car):
		# As if it had stayed far away.
		own.car.put_at(own.car.global_position + Vector3(0, 60, 0), 0.0)
	var hearts: bool = _player.life.is_down()
	var comes: bool = own.call_it()
	_check(comes, "%s: the car hears the whistle" % street)
	if not comes:
		return
	var from: Vector3 = own.car.global_position
	var seconds: float = 0.0
	while own.is_coming() and seconds < LONGEST:
		await get_tree().physics_frame
		seconds += 1.0 / 60.0
		hearts = hearts or _player.life.is_down()
		if _has_window and absf(seconds - 1.5) < 0.005:
			await _picture("town_" + street, own.car.global_position)
	var far: float = own.car.global_position.distance_to(_player.global_position)
	_check(far < 9.0 and not hearts, "%s: starts %.0f m away and stands %.1f m from the player after %.1f s" % [street, from.distance_to(_player.global_position), far, seconds])
	_check(own.car.global_basis.y.y > 0.9 and not own.car.in_water(), "%s: on its wheels, on land" % street)


## Along the whole street, steered from point to point.
func _drive(street: String) -> void:
	var line: PackedVector2Array = Plan1478.street(street)
	var car: Car = OwnCar.of(_player).car
	var way: Vector2 = line[1] - line[0]
	OwnCar.of(_player).stop()
	car.put_at(_on_street(line[0]), atan2(-way.x, -way.y))
	_player.go_by(Driving.new(car))
	await _wait(0.8)
	var bumps: Array[StringName] = []
	car.happened.connect(func(what: StringName) -> void: bumps.append(what))
	var done: int = 1
	var seconds: float = 0.0
	while done < line.size() and seconds < 40.0:
		var at := Vector2(car.global_position.x, car.global_position.z)
		if at.distance_to(line[done]) < 4.0:
			done += 1
			continue
		way = line[done] - at
		var off: float = wrapf(atan2(-way.x, -way.y) - car.heading(), -PI, PI)
		_hold([&"move_forward"] if car.speed < 9.0 else [])
		if absf(off) > 0.05:
			Input.action_press(&"move_left" if off > 0.0 else &"move_right")
		if _has_window and absf(seconds - 3.0) < 0.005:
			await _picture("town_drive", Vector3.INF)
		await get_tree().physics_frame
		seconds += 1.0 / 60.0
	_hold([])
	_check(done == line.size(), "drives through the %s: %d of %d points, %.0f s, %d bumps" % [street, done, line.size(), seconds, bumps.count(&"bumped")])
	await _wait(1.0)
	_player.on_foot()


func _on_street(at: Vector2) -> Vector3:
	var from: Vector3 = TerrainShape.shared().on_ground(at, 2.4)
	var down := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 5.0)
	down.exclude = [_player.get_rid()]
	var hit: Dictionary = _player.get_world_3d().direct_space_state.intersect_ray(down)
	return (hit.position if not hit.is_empty() else from) + Vector3.UP * 0.1


func _hold(keys: Array) -> void:
	for key: StringName in [&"move_forward", &"move_left", &"move_right"]:
		if key in keys:
			Input.action_press(key)
		else:
			Input.action_release(key)


func _picture(id: String, at: Vector3) -> void:
	if at != Vector3.INF:
		var off: Vector3 = at - _player.global_position
		_player.get_node(^"CameraRig").set("yaw", atan2(-off.x, -off.z) - 0.2)
		_player.get_node(^"CameraRig").call("snap")
		await _wait(0.1)
	get_tree().paused = true
	for i: int in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(FOLDER + id + ".png")
	get_tree().paused = false


func _wait(seconds: float) -> void:
	for i: int in ceili(seconds * 60.0):
		await get_tree().physics_frame


func _check(good: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if good else "FAIL", what])
	if not good:
		_failures += 1
