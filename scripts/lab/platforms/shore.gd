extends "res://scripts/lab/platforms/platform.gd"
## Platform "Lake shore" of the lab. Open scenes/lab_shore.tscn, press F6.


func _init() -> void:
	TerrainShape.use(&"lab_shore")
