extends "res://scripts/lab/platforms/platform.gd"
## Platform "Meadow with wood's edge" of the lab. Open scenes/lab_meadow.tscn, press F6.


func _init() -> void:
	TerrainShape.use(&"lab_meadow")
