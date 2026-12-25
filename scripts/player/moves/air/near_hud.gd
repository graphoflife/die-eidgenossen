class_name NearHud
extends CanvasLayer
## Points that grow while one flies close to the rock, under the middle of the picture.

var _label := Label.new()
var _shown: float = 0.0


func _ready() -> void:
	_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.offset_top = 150
	_label.add_theme_color_override(&"font_color", Color(1.0, 0.80, 0.30))
	_label.add_theme_color_override(&"font_shadow_color", Color(0.05, 0.08, 0.12, 0.75))
	_label.add_theme_constant_override(&"shadow_offset_x", 2)
	_label.add_theme_constant_override(&"shadow_offset_y", 2)
	_label.add_theme_font_size_override(&"font_size", 40)
	_label.modulate.a = 0.0
	add_child(_label)


## share: how near, 0 to 1.
func show_state(share: float, streak: float) -> void:
	_shown = move_toward(_shown, 1.0 if streak > 8.0 else 0.0, 0.06)
	_label.modulate.a = _shown
	if streak > 1.0:
		_label.text = "+%d" % int(streak)
	_label.add_theme_font_size_override(&"font_size", 34 + int(16.0 * share))
