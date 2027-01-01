extends Node
## Open tools/camera_way_test.tscn and press F6. The player's camera among trunks and walls: trunks never push it in,
## it goes softly round one that hides the player, walls push it in without a jerk. Works with --headless --fixed-fps 60.

@export_file("*.tscn") var scene: String = "res://scenes/lab.tscn"
@export var start := Vector3(0.0, 0.05, 8.0)
@export var trunk_radius: float = 0.35
## Allowed: nearer than this share of the usual distance among trunks; metres in one picture, and by how much that
## may change from one picture to the next (a jerk).
@export var least_share: float = 0.9
@export var most_step: float = 0.16
@export var most_jerk: float = 0.08
@export var most_jerk_in_wood: float = 0.01

var _player: Player
var _rig: Node3D
var _failures: int = 0
var _things: Array[Node] = []
var _at: Array[Vector3] = []
var _records: bool = false


func _ready() -> void:
	process_priority = 1000
	Options.for_tools = true
	var main: Node = (load(scene) as PackedScene).instantiate()
	main.name = "Main"
	add_child(main)
	_player = main.get_node(^"Player")
	_rig = _player.get_node(^"CameraRig")
	_rig.set("breathes", false)
	await _wait(60)
	for keys: Array in [[&"move_left"], [&"move_left", &"run"]]:
		for turns: float in [0.0, 1.2]:
			_clear()
			for k: int in 14:
				_trunk(start + Vector3(-1.5 - k * 1.7, 0.0, 1.0 + 0.5 * (k % 3)))
				_trunk(start + Vector3(-2.4 - k * 1.7, 0.0, -1.1))
			await _go(keys, turns, 150)
			var name_of: String = "%s along trunks%s" % ["runs" if keys.size() > 1 else "walks", ", the view turns" if turns != 0.0 else ""]
			_check(name_of + ": the camera keeps its distance", _nearest() >= least_share * _far(), "%.2f of %.2f m" % [_nearest(), _far()])
			_check(name_of + ": no jerk", _jerk() < most_jerk_in_wood, "%.1f mm" % (_jerk() * 1000.0))
	for beside: float in [-0.3, 0.0, 0.2, 0.4]:
		_clear()
		await _go([], 0.0, 60)
		_trunk(start + Vector3(beside, 0.0, 1.6))
		await _go([], 0.0, 150, false)
		_check("a trunk %.1f m aside hides nobody who stands" % beside, _gap(start + Vector3(beside, 0.0, 1.6)) > trunk_radius + 0.05, "line of sight %.2f m from its middle" % _gap(start + Vector3(beside, 0.0, 1.6)))
		_check("  and the eye goes round softly", _jerk() < 0.01 and _step() < 0.08, "at most %.0f mm in a picture, jerk %.1f mm" % [_step() * 1000.0, _jerk() * 1000.0])
	_clear()
	_wall(start + Vector3(0.0, 1.5, 2.0), Vector3(12.0, 3.0, 0.3))
	await _go([], 0.0, 90)
	_check("a wall behind the player stops the camera", _at[-1].z + _player.global_position.z < start.z + 1.85, "%.2f m behind the player" % _at[-1].z)
	_clear()
	await _go([], 0.0, 90)
	_wall(start + Vector3(-10.9, 1.5, 1.6), Vector3(6.0, 3.0, 0.4))
	await _go([&"move_left", &"run"], 0.0, 190)
	_check("runs past the corner of a wall: in and out softly", _step() < most_step and _jerk() < most_jerk, "at most %.0f mm in a picture, jerk %.0f mm, nearest %.2f m" % [_step() * 1000.0, _jerk() * 1000.0, _nearest()])
	_clear()
	_wall(start + Vector3(-8.0, 1.5, 1.3), Vector3(24.0, 3.0, 0.4))
	_wall(start + Vector3(-8.0, 1.5, -1.3), Vector3(24.0, 3.0, 0.4))
	await _go([&"move_left"], 0.0, 150)
	_check("walks through a narrow lane: no jerk", _jerk() < 0.03, "%.1f mm" % (_jerk() * 1000.0))
	await _go([], 1.5, 250)
	_check("turns round in the lane", _step() < most_step and _jerk() < 0.1, "at most %.0f mm in a picture, jerk %.0f mm" % [_step() * 1000.0, _jerk() * 1000.0])
	print("camera way test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _process(_delta: float) -> void:
	if _records:
		_at.append(get_viewport().get_camera_3d().global_position - Smooth.place(_player))


func _go(keys: Array, turns: float, pictures: int, anew: bool = true) -> void:
	if anew:
		_player.velocity = Vector3.ZERO
		_player.global_position = start
		_rig.set("yaw", 0.0)
		_rig.call("snap")
	for key: StringName in keys:
		Input.action_press(key)
	var before: int = 25 if anew else 5
	for i: int in pictures + before:
		if i == before:
			_at.clear()
			_records = true
		_rig.set("yaw", float(_rig.get("yaw")) + turns * get_process_delta_time())
		await get_tree().process_frame
	_records = false
	for key: StringName in keys:
		Input.action_release(key)


func _far() -> float:
	return (_rig.get_node(^"Arm") as SpringArm3D).spring_length


func _distance(i: int) -> float:
	return Vector2(_at[i].x, _at[i].z).length()


func _nearest() -> float:
	var least: float = INF
	for i: int in _at.size():
		least = minf(least, _distance(i))
	return least


## Furthest way of the eye against the player in one picture.
func _step() -> float:
	var most: float = 0.0
	for i: int in range(1, _at.size()):
		most = maxf(most, _at[i].distance_to(_at[i - 1]))
	return most


func _jerk() -> float:
	var most: float = 0.0
	for i: int in range(2, _at.size()):
		most = maxf(most, (_at[i] - 2.0 * _at[i - 1] + _at[i - 2]).length())
	return most


## How far the line from the eye to the player passes from an upright line.
func _gap(post: Vector3) -> float:
	var eye := Vector2(_at[-1].x, _at[-1].z)
	var there := Vector2(post.x - _player.global_position.x, post.z - _player.global_position.z)
	return there.distance_to(Geometry2D.get_closest_point_to_segment(there, Vector2.ZERO, eye))


func _trunk(at: Vector3) -> void:
	var form := CylinderShape3D.new()
	form.radius = trunk_radius
	form.height = 6.0
	_put(form, at + Vector3.UP * 3.0)
	# Bumping into it is not what is looked at here.
	_player.add_collision_exception_with(_things[-1] as StaticBody3D)


func _wall(middle: Vector3, size: Vector3) -> void:
	var form := BoxShape3D.new()
	form.size = size
	_put(form, middle)


func _put(form: Shape3D, at: Vector3) -> void:
	var body := StaticBody3D.new()
	var solid := CollisionShape3D.new()
	solid.shape = form
	body.add_child(solid)
	body.position = at
	add_child(body)
	_things.append(body)


func _clear() -> void:
	for thing: Node in _things:
		_player.remove_collision_exception_with(thing)
		thing.free()
	_things.clear()


func _wait(pictures: int) -> void:
	for i: int in pictures:
		await get_tree().process_frame


func _check(what: String, good: bool, detail: String) -> void:
	print("%s  %s (%s)" % ["ok    " if good else "FAILED", what, detail])
	if not good:
		_failures += 1
