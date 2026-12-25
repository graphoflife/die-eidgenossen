class_name RoomZone
extends Node3D
## A roofed room. The one nearest to the camera tells the shaders where no rain or fog may be, and everyone
## else how far the camera is inside. It may be turned around the upright axis.

## 0 = outside, 1 = well inside.
signal inside_changed(amount: float)

const GROUP: StringName = &"rooms"

var size := Vector3(8.0, 2.4, 8.0)
var inside: float = 0.0


func _ready() -> void:
	add_to_group(GROUP)


func _process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	if _is_nearest(camera.global_position):
		var half: Vector3 = size * 0.5
		var turn: float = global_rotation.y
		RenderingServer.global_shader_parameter_set(&"room_turn", Vector2(cos(turn), sin(turn)))
		RenderingServer.global_shader_parameter_set(&"room_min", global_position - half)
		RenderingServer.global_shader_parameter_set(&"room_max", global_position + half)
	var p: Vector3 = to_local(camera.global_position).abs() - size * 0.5
	var depth: float = -maxf(p.x, maxf(p.y - 0.3, p.z))
	var now: float = smoothstep(-0.5, 0.7, depth)
	if not is_equal_approx(now, inside):
		inside = now
		inside_changed.emit(inside)


func _is_nearest(to: Vector3) -> bool:
	var mine: float = global_position.distance_squared_to(to)
	for room: RoomZone in get_tree().get_nodes_in_group(GROUP):
		if room.global_position.distance_squared_to(to) < mine:
			return false
	return true
