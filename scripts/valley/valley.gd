extends "res://scripts/travel/place.gd"
## The valley of "The closed road". Open scenes/valley.tscn, press F6.

@export var start_hour: float = 9.5
@export var weather: StringName = &"clear"


func _init() -> void:
	TerrainShape.use(&"valley")


func _ready() -> void:
	DayClock.set_hours(start_hour)
	Weather.jump_to(weather)
