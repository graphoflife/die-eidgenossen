extends "res://scripts/travel/place.gd"
## The lab: every mechanic in a lane of its own, in an artificial hall without
## end. Open scenes/lab.tscn, press F6, or "Practice ground" in the title.


func _init() -> void:
	TerrainShape.use(&"lab")


func _exit_tree() -> void:
	super()
	Tools.forget()
