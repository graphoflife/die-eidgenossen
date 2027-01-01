class_name OutfitTile
extends Button
## A small picture of one outfit in the wardrobe. Gold frame: looked at; gold spot: worn.

const TALL: float = 138.0
const WIDE: float = 100.0
const ROUND: int = 8

var worn: bool = false:
	set(value):
		worn = value
		queue_redraw()

var _picture: Texture2D
var _box := StyleBoxFlat.new()
var _in: float = 0.0


func _init(picture: Texture2D) -> void:
	_picture = picture
	flat = true
	focus_mode = FOCUS_ALL
	custom_minimum_size = Vector2(WIDE, TALL)
	mouse_filter = MOUSE_FILTER_PASS
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_box.set_corner_radius_all(ROUND)
	for state: StringName in [&"normal", &"hover", &"pressed", &"focus", &"disabled", &"hover_pressed"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	mouse_entered.connect(func() -> void:
		if Device.kind == Device.Kind.KEYS:
			grab_focus())


func _process(delta: float) -> void:
	var wanted: float = 1.0 if has_focus() else 0.0
	if _in != wanted:
		_in = move_toward(_in, wanted, delta * 7.0)
		queue_redraw()


func _draw() -> void:
	_box.bg_color = Color(Ink.PAPER, lerpf(0.07, 0.17, _in))
	_box.border_color = Color(Ink.GOLD, _in)
	_box.set_border_width_all(2 if _in > 0.0 else 0)
	draw_style_box(_box, Rect2(Vector2.ZERO, size))
	if _picture != null:
		var tall: float = size.y - 8.0
		var wide: float = tall * _picture.get_width() / _picture.get_height()
		draw_texture_rect(_picture, Rect2((size.x - wide) * 0.5, 4.0, wide, tall), false, Color.WHITE if _in > 0.0 or worn else Color(0.86, 0.86, 0.86))
	if worn:
		draw_circle(Vector2(size.x - 14.0, 14.0), 6.0, Ink.GOLD, true, -1.0, true)
