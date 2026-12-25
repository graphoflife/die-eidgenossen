extends "res://scripts/travel/place.gd"
## Test world for movement and skills. Open scenes/dev_world.tscn, press F6.

@export var start_hour: float = 10.5
@export var weather: StringName = &"clear"


func _init() -> void:
	TerrainShape.use(&"dev")


func _ready() -> void:
	# A mission brings its own hour and weather.
	if not Journey.card.is_empty():
		return
	DayClock.set_hours(start_hour)
	Weather.auto_change = false
	Weather.jump_to(weather)


func _exit_tree() -> void:
	super()
	Tools.forget()
