class_name RestSeat
extends Node3D
## A place to sit on that somebody made: bench, log, stone at a fire. Its local
## z axis points where one looks. Everything else that is flat enough is found
## by SeatFinder.

const GROUP: StringName = &"seats"

## Length of the seat along x, height over the ground in front, and how far
## from its middle the hips rest, metres.
var width: float = 1.9
var height: float = 0.49
var hips_ahead: float = 0.07
## The fire in front of it, or null.
var fire: Node3D


func _init(ground: Vector3, view: Vector3, p_width: float, p_height: float, p_fire: Node3D = null) -> void:
	position = ground
	rotation.y = atan2(view.x, view.z)
	width = p_width
	height = p_height
	fire = p_fire


func _ready() -> void:
	add_to_group(GROUP)
