extends "res://scripts/lab/platforms/platform.gd"
## Platform "Rock and snow" of the lab. Open scenes/lab_high.tscn, press F6.


func _init() -> void:
	TerrainShape.use(&"lab_high")
