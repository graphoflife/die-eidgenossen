extends "res://scripts/lab/platforms/platform.gd"
## Platform "Brook in the gorge" of the lab. Open scenes/lab_gorge.tscn, press F6.


func _init() -> void:
	TerrainShape.use(&"lab_gorge")
