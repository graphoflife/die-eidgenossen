class_name JugBarrel
extends Node3D
## A barrel with a tap: whoever carries empty jugs past it fills them.

func _ready() -> void:
	add_to_group(Tray.FILLS)


func fills(thing: Carried) -> bool:
	return thing is WineJug and (thing as WineJug).full < 0.5


func fill(thing: Carried) -> void:
	(thing as WineJug).full = 1.0
