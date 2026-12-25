extends Node
## Open tools/boat_land_test.tscn and press F6, works headless. The motor boat on
## a lake with real shores, the one of the valley, in calm and in storm. With a
## window it takes pictures into .godot/car_land/.

const FOLDER: String = "res://.godot/car_land/"
const KEYS: Array[StringName] = [&"move_forward", &"move_back", &"move_left", &"move_right", &"run", &"jump", &"interact"]

var _failures: int = 0
var _player: Player
var _shape: ValleyShape
var _boat := MotorBoat.new()
var _has_window: bool = DisplayServer.get_name() != "headless"


func _ready() -> void:
	Options.for_tools = true
	HowTo.at_boards = false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FOLDER))
	var world: Node = (load("res://scenes/valley.tscn") as PackedScene).instantiate()
	add_child(world)
	_player = world.get_node("Player")
	_shape = TerrainShape.shared() as ValleyShape
	await _wait(1.0)
	world.add_child(_boat)
	var middle: Vector2 = ValleyPlan.point("lake")
	var level: float = _shape.water_level_at(middle.x, middle.y)
	_boat.put_at(Vector3(middle.x, level, middle.y), 0.6)
	_player.go_by(Driving.new(_boat))
	await _wait(1.0)
	_check(_boat.driver == _player and absf(_boat.global_position.y - level) < 0.6, "lies on the lake: %.2f m" % (_boat.global_position.y - level))
	await _round_and_round("calm", level)
	Weather.jump_to(&"storm")
	await _round_and_round("storm", level)
	await _shores(middle, level)
	print("boat land test: %d failure(s)" % _failures)
	get_tree().quit(_failures)


func _round_and_round(id: String, level: float) -> void:
	_hold([&"move_forward", &"move_left"])
	var highest: float = 0.0
	var pace: float = 0.0
	for i: int in 480:
		await get_tree().physics_frame
		highest = maxf(highest, absf(_boat.global_position.y - level))
		pace += _boat.velocity.length() / 480.0
		if i == 300 and _has_window:
			await _picture("boat_" + id)
	_check(pace > 7.0 and highest < 3.0, "%s: round and round, %.0f km/h, never more than %.1f m from the level" % [id, pace * 3.6, highest])


## Full speed at every shore: it stops, and it always gets off again.
func _shores(middle: Vector2, level: float) -> void:
	for i: int in 6:
		_hold([])
		var yaw: float = TAU * i / 6.0 + 0.2
		_boat.put_at(Vector3(middle.x, level, middle.y), yaw)
		_player.get_node(^"CameraRig").set("yaw", yaw)
		_hold([&"move_forward", &"run"])
		await _wait(8.0)
		var there: Vector3 = _boat.global_position
		if i == 0 and _has_window:
			await _picture("boat_ashore")
		_hold([&"move_back"])
		await _wait(7.0)
		var back: Vector3 = _boat.global_position
		var deep: float = _shape.water_level_at(back.x, back.z) - _shape.height_at(back.x, back.z)
		_check(there.y < level + 6.0 and back.distance_to(there) > 5.0 and deep > 0.5,
				"shore %d: up to %.1f m over the lake, back %.0f m into %.1f m of water" % [i, there.y - level, back.distance_to(there), deep])
	_hold([])


# --- Helpers ----------------------------------------------------------------------

func _hold(keys: Array) -> void:
	for key: StringName in KEYS:
		if key in keys:
			Input.action_press(key)
		else:
			Input.action_release(key)


func _wait(seconds: float) -> void:
	for i: int in ceili(seconds * 60.0):
		await get_tree().physics_frame


func _picture(id: String) -> void:
	get_tree().paused = true
	for i: int in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(FOLDER + id + ".png")
	get_tree().paused = false


func _check(good: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if good else "FAIL", what])
	if not good:
		_failures += 1
