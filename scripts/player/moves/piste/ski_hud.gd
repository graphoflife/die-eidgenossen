class_name SkiHud
extends CanvasLayer
## Speed, and while a race runs its time. Two quiet lines below on the right, over the small map.

const EDGE: int = 60

var way: AlpineSkiing

var _speed := Label.new()
var _time := Label.new()
var _shown: float = 0.0


func _ready() -> void:
	for label: Label in [_speed, _time]:
		label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, EDGE)
		label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		label.add_theme_color_override(&"font_color", Color(0.97, 0.95, 0.90))
		label.add_theme_color_override(&"font_shadow_color", Color(0.05, 0.08, 0.12, 0.75))
		label.add_theme_constant_override(&"shadow_offset_x", 2)
		label.add_theme_constant_override(&"shadow_offset_y", 2)
		add_child(label)
	_speed.add_theme_font_size_override(&"font_size", 34)
	_time.add_theme_font_size_override(&"font_size", 26)
	_speed.offset_top -= 40
	_time.offset_top -= 82
	_time.offset_bottom -= 48


func _process(delta: float) -> void:
	offset.y = -Minimap.lifts(EDGE)
	_shown = lerpf(_shown, way.run.speed() * 3.6, 1.0 - exp(-8.0 * delta))
	_speed.text = "%d km/h" % roundi(_shown)
	_speed.modulate.a = smoothstep(4.0, 14.0, _shown)
	_time.text = ""
	for race: Node in get_tree().get_nodes_in_group(Race.GROUP):
		if (race as Race).running:
			_time.text = Race.clock((race as Race).seconds)
