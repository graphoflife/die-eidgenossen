class_name MenuChoice
extends Button
## One line of a menu: only a word. What is chosen turns to gold, moves in a
## little and gets a stroke of the pen in front of it.

const MOVES: float = 26.0

var note: String = ""
## Stays gold, also while something else has the focus.
var chosen: bool = false:
	set(now):
		chosen = now
		queue_redraw()
## The focus comes from the mouse that only passes over: a list may wait for the click.
var is_passed_over: bool = false
var _in: float = 0.0
var _big: int


func _init(words: String, big: int = Ink.BIG, small_note: String = "") -> void:
	text = words
	note = small_note
	_big = big
	flat = true
	alignment = HORIZONTAL_ALIGNMENT_LEFT
	focus_mode = Control.FOCUS_ALL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	custom_minimum_size.y = big * 1.9
	for state: StringName in [&"normal", &"hover", &"pressed", &"focus", &"disabled", &"hover_pressed"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	for state: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color", &"font_disabled_color", &"font_hover_pressed_color"]:
		add_theme_color_override(state, Color.TRANSPARENT)
	add_theme_font_override(&"font", Ink.font(&"light"))
	add_theme_font_size_override(&"font_size", big)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	# Mouse and keys always mean the same line.
	mouse_entered.connect(func() -> void:
		if not disabled and Device.kind == Device.Kind.KEYS:
			is_passed_over = true
			grab_focus()
			is_passed_over = false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		queue_redraw()


func _process(delta: float) -> void:
	var wanted: float = 1.0 if has_focus() else 0.0
	if _in != wanted:
		_in = move_toward(_in, wanted, delta * 7.0)
		queue_redraw()


func _draw() -> void:
	var ease_in: float = smoothstep(0.0, 1.0, _in)
	var font: Font = Ink.font(&"light")
	var line: float = (size.y + font.get_ascent(_big) - font.get_descent(_big)) * 0.5
	var color: Color = Ink.FAINT if disabled else Ink.PAPER.lerp(Ink.GOLD, 1.0 if chosen else ease_in)
	if ease_in > 0.0:
		var y: float = size.y * 0.5 + 1.0
		var long: float = 15.0 * ease_in
		draw_colored_polygon(PackedVector2Array([Vector2(0, y - 2.2), Vector2(long, y - 0.7), Vector2(long, y + 0.7), Vector2(0, y + 2.2)]), Color(Ink.GOLD, ease_in))
	draw_string(font, Vector2(MOVES * ease_in, line), tr(text), HORIZONTAL_ALIGNMENT_LEFT, -1, _big, color)
	var wide: float = Ink.font().get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, Ink.SMALL).x
	# The note gives way to a long name.
	if note != "" and MOVES + font.get_string_size(tr(text), HORIZONTAL_ALIGNMENT_LEFT, -1, _big).x + 14.0 < size.x - wide:
		draw_string(Ink.font(), Vector2(size.x - wide - 6.0, line), note, HORIZONTAL_ALIGNMENT_LEFT, -1, Ink.SMALL, Color(color, color.a * 0.62))
