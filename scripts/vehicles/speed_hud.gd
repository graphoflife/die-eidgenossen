class_name SpeedHud
extends CanvasLayer
## Speed of any vehicle, one quiet line below on the right, over the small map.

## Above the line with the buttons.
const EDGE: int = 104

## Gives metres per second.
var of: Callable
## Words for a second line, such as the height; may stay empty.
var more: Callable

var _label := Label.new()
var _shown: float = 0.0


func _ready() -> void:
	_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, EDGE)
	_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_label.offset_top -= 40
	_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_label.add_theme_color_override(&"font_color", Color(0.97, 0.95, 0.90))
	_label.add_theme_color_override(&"font_shadow_color", Color(0.05, 0.08, 0.12, 0.75))
	_label.add_theme_constant_override(&"shadow_offset_x", 2)
	_label.add_theme_constant_override(&"shadow_offset_y", 2)
	_label.add_theme_font_size_override(&"font_size", 34)
	add_child(_label)


## "1480 müM": metres above the sea, as people in Switzerland say it.
static func over_sea(height: float) -> String:
	return "%d müM" % roundi(TerrainShape.shared().sea_height(height))


func _process(delta: float) -> void:
	offset.y = -Minimap.lifts(EDGE)
	_shown = lerpf(_shown, float(of.call()) * 3.6, 1.0 - exp(-10.0 * delta))
	var second: String = more.call() if more.is_valid() else ""
	_label.text = "%d km/h" % roundi(_shown) + ("\n" + second if second != "" else "")
