class_name MenuValue
extends Control
## One setting: its name on the left, its value on the right. Left and right
## change it, by key, stick, mouse and touch. Either one of some words or a
## number on a stroke.

signal moved(value: Variant)

const TALL: float = 50.0
const BAR: float = 190.0

var title: String = ""
## Words to choose from, and what each means.
var words: Array = []
var values: Array = []
## Or a number from x to y in steps of z.
var reach := Vector3.ZERO
## float -> String for numbers.
var spelled: Callable

## What enter does; without it enter goes on to the next value.
var accepts: Callable

var value: Variant
var _in: float = 0.0
var _held: bool = false


static func words_of(name_of: String, names: Array, means: Array, now: Variant) -> MenuValue:
	var made := MenuValue.new()
	made.title = name_of
	made.words = names
	made.values = means
	made.value = now
	return made


static func number(name_of: String, from: float, to: float, step: float, now: float, spell: Callable) -> MenuValue:
	var made := MenuValue.new()
	made.title = name_of
	made.reach = Vector3(from, to, step)
	made.value = now
	made.spelled = spell
	return made


func _init() -> void:
	focus_mode = FOCUS_ALL
	custom_minimum_size = Vector2(420, TALL)
	size_flags_horizontal = SIZE_EXPAND_FILL
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	mouse_entered.connect(func() -> void:
		if Device.kind == Device.Kind.KEYS:
			grab_focus())


func is_number() -> bool:
	return words.is_empty()


func change(way: int) -> void:
	if is_number():
		_set_to(clampf(snappedf(value + way * reach.z, reach.z), reach.x, reach.y))
	else:
		_set_to(values[posmod(values.find(value) + way, values.size())])


func _set_to(new_value: Variant) -> void:
	if new_value == value:
		return
	value = new_value
	queue_redraw()
	moved.emit(value)


func _gui_input(event: InputEvent) -> void:
	# A stick sends many small movements; only the first counts, Menu repeats.
	if event is InputEventJoypadMotion and not (Input.is_action_just_pressed(&"ui_left") or Input.is_action_just_pressed(&"ui_right")):
		return
	if event.is_action_pressed(&"ui_left", true) or event.is_action_pressed(&"ui_right", true):
		change(-1 if event.is_action_pressed(&"ui_left", true) else 1)
		accept_event()
	elif event.is_action_pressed(&"ui_accept"):
		if accepts.is_valid():
			accepts.call()
		elif not is_number():
			change(1)
		accept_event()
	elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_held = event.is_pressed()
		if _held:
			_touch((event as InputEventMouseButton).position.x)
		accept_event()
	elif event is InputEventMouseMotion and _held and is_number():
		_touch((event as InputEventMouseMotion).position.x)


func _touch(x: float) -> void:
	if is_number():
		if x > size.x - BAR - 30.0:
			var share: float = clampf((x - (size.x - BAR)) / BAR, 0.0, 1.0)
			_set_to(snappedf(lerpf(reach.x, reach.y, share), reach.z))
	elif accepts.is_valid() and x < size.x - _value_wide() - 24.0:
		accepts.call()
	else:
		change(-1 if x < size.x - _value_wide() + 14.0 and x > size.x - _value_wide() - 24.0 else 1)


func _value_wide() -> float:
	return 32.0 + Ink.font().get_string_size(_word(), HORIZONTAL_ALIGNMENT_LEFT, -1, Ink.TEXT).x


func _word() -> String:
	return spelled.call(value) if is_number() else tr(str(words[maxi(values.find(value), 0)]))


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		queue_redraw()


func _process(delta: float) -> void:
	var wanted: float = 1.0 if has_focus() else 0.0
	if _in != wanted:
		_in = move_toward(_in, wanted, delta * 7.0)
		queue_redraw()


func _draw() -> void:
	var font: Font = Ink.font()
	var line: float = (size.y + font.get_ascent(Ink.TEXT) - font.get_descent(Ink.TEXT)) * 0.5
	var color: Color = Ink.PAPER.lerp(Ink.GOLD, _in)
	draw_string(font, Vector2(0, line), tr(title), HORIZONTAL_ALIGNMENT_LEFT, -1, Ink.TEXT, color)
	draw_line(Vector2(0, size.y - 1), Vector2(size.x, size.y - 1), Ink.FAINT.lerp(Color(Ink.GOLD, 0.5), _in), 1.0)
	var word: String = _word()
	var wide: float = font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, Ink.TEXT).x
	if is_number():
		var from := Vector2(size.x - BAR, size.y * 0.5)
		var share: float = inverse_lerp(reach.x, reach.y, value)
		draw_line(from, from + Vector2(BAR, 0), Ink.FAINT, 2.0)
		draw_line(from, from + Vector2(BAR * share, 0), color, 3.0)
		draw_circle(from + Vector2(BAR * share, 0), 6.0 + 1.5 * _in, color, true, -1.0, true)
		draw_string(font, Vector2(size.x - BAR - 22.0 - wide, line), word, HORIZONTAL_ALIGNMENT_LEFT, -1, Ink.TEXT, color)
		return
	draw_string(font, Vector2(size.x - wide - 16.0 * _in, line), word, HORIZONTAL_ALIGNMENT_LEFT, -1, Ink.TEXT, color)
	if _in > 0.0:
		_arrow(Vector2(size.x - 4.0, size.y * 0.5), 1.0)
		_arrow(Vector2(size.x - wide - 28.0, size.y * 0.5), -1.0)


func _arrow(at: Vector2, way: float) -> void:
	draw_colored_polygon(PackedVector2Array([at + Vector2(way * 5.0, 0), at + Vector2(-way * 2.0, -5.0), at + Vector2(-way * 2.0, 5.0)]), Color(Ink.GOLD, _in))
