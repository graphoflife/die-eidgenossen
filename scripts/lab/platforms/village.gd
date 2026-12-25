extends "res://scripts/lab/platforms/platform.gd"
## Platform "Village street" of the lab. Open scenes/lab_village.tscn, press F6.


func _init() -> void:
	TerrainShape.use(&"lab_village")
