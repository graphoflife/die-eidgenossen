class_name KitWheel
extends MeshInstance3D
## Wheel of a mill. Turns slowly as long as water runs.

## Turns in a minute.
@export var speed: float = 7.0
var runs: bool = true


func _process(delta: float) -> void:
	if runs:
		rotate_object_local(Vector3.RIGHT, delta * speed * TAU / 60.0)
