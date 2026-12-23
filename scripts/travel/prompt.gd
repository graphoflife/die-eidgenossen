extends CanvasLayer
## One line at the bottom of the picture: what the interact key would do now,
## or a short message.

var _label := Label.new()
var _offered_at: int = -1
var _message_until: int = 0


func _ready() -> void:
	_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, 110)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override(&"font_size", 22)
	_label.add_theme_color_override(&"font_color", Color(0.96, 0.92, 0.82))
	_label.add_theme_color_override(&"font_shadow_color", Color(0, 0, 0, 0.8))
	add_child(_label)


func _process(_delta: float) -> void:
	var talking: bool = Time.get_ticks_msec() < _message_until
	_label.visible = talking or Engine.get_process_frames() - _offered_at <= 2 and _offered_at >= 0


## Call every frame while the offer stands.
func offer(text: String) -> void:
	_offered_at = Engine.get_process_frames()
	if Time.get_ticks_msec() >= _message_until:
		_label.text = "E   " + text


func tell(text: String, seconds: float = 2.2) -> void:
	_label.text = text
	_message_until = Time.get_ticks_msec() + int(seconds * 1000.0)
