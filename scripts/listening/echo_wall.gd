class_name EchoWall
extends Node3D
## A wall that throws a whistle back: a boathouse, a cliff, a town wall. Its
## origin is the middle of the wall, it is `wide` along its x axis and looks to +z and -z.

const GROUP: StringName = &"echo_walls"

@export var wide: float = 6.0
@export var reach: float = 90.0


func _ready() -> void:
	add_to_group(GROUP)


## The point from which the whistle comes back, INF = none: too far, or the
## wall stands with its narrow side to the caller.
func answer_from(caller: Vector3) -> Vector3:
	var local: Vector3 = to_local(caller)
	var spot := Vector3(clampf(local.x, -wide * 0.5, wide * 0.5), 0, 0)
	var way: Vector3 = (local - spot) * Vector3(1, 0, 1)
	if way.length() > reach or way.length() < 1.0 or absf(way.normalized().z) < 0.35:
		return Vector3.INF
	return to_global(spot)
