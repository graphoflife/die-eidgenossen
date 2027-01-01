class_name WingedBody
extends Node3D
## What an aeroplane or a jet asks of the body one sees. Nose towards -z, the wheels stand on y = 0.

var _shell := Node3D.new()


func _init() -> void:
	add_child(_shell)


## orders: roll, nose, throttle.
func show_state(lies: Transform3D, _orders: Vector3, _delta: float) -> void:
	_shell.transform = lies


func seat_space() -> Transform3D:
	return _shell.global_transform.orthonormalized()


## A hand on the stick, in the space of the seat.
func on_wheel(_side: float) -> Vector3:
	return Vector3.ZERO


## A tip of the wing, in the world.
func tip(_side: float) -> Vector3:
	return _shell.global_position
