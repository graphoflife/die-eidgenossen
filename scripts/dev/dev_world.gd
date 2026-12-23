extends "res://scripts/travel/place.gd"
## Test world for movement and skills. Open scenes/dev_world.tscn, press F6.

@export var start_hour: float = 10.5
@export var weather: StringName = &"clear"

const KEYS: String = """WASD  walk        Shift  run
Space  jump, over walls, up edges
Ctrl or C  sneak      Q  roll
run + Ctrl downhill  slide
E  use      F  put away
X  sit down      H  whistle, hold: call
left mouse  use tool
right mouse  aim, parry, turn
F1  weather, time, season

In a fight:
left mouse  cut, hold: heavy
mouse  choose the side
right mouse  guard; late: parry
Space  step      Q  roll
E  next opponent"""


func _init() -> void:
	TerrainShape.use(&"dev")


func _ready() -> void:
	DayClock.set_hours(start_hour)
	Weather.auto_change = false
	Weather.jump_to(weather)
	var layer := CanvasLayer.new()
	add_child(layer)
	var label := Label.new()
	label.text = KEYS
	label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 22)
	label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	label.add_theme_font_size_override(&"font_size", 14)
	label.add_theme_color_override(&"font_shadow_color", Color(0, 0, 0, 0.7))
	label.modulate.a = 0.8
	layer.add_child(label)


func _exit_tree() -> void:
	super()
	Tools.forget()
