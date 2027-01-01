class_name LessonsPage
extends MenuPage
## What the teachers have said while the hands were busy, to be read again in peace.
## On the left the topics, on the right all lines of the chosen one.

## Word, and where the lines come from: topics of Lesson, groups of Lines.
const TOPICS: Array[Array] = [
	["lessons.ski", ["ski"], []], ["lessons.piste", ["piste"], []], ["lessons.sledge", ["sledge"], []], ["lessons.horse", ["ride"], []],
	["lessons.boat", ["boat"], []], ["lessons.diving", ["dive"], []],
	["lessons.fight", [], ["lesson_guard", "lesson_parry", "lesson_early", "lesson_answer", "lesson_step", "lesson_done"]],
	["lessons.felling", [], ["fell_easy", "fell_intro"]], ["lessons.rock", [], ["rock_intro"]], ["lessons.swinging", [], ["swing_intro"]]]

@export var words_wide: float = 900.0

var _shade := PanelContainer.new()
var _words := VBoxContainer.new()


func _fill() -> void:
	heading("howto.lessons")
	for topic: Array in TOPICS:
		var row: MenuChoice = choice(topic[0], _show.bind(topic), Ink.TEXT)
		row.focus_entered.connect(_show.bind(topic))
	_shade.add_theme_stylebox_override(&"panel", StyleBoxEmpty.new())
	_shade.mouse_filter = MOUSE_FILTER_IGNORE
	_shade.add_child(Ink.shade(0.5))
	var margin := MarginContainer.new()
	margin.mouse_filter = MOUSE_FILTER_IGNORE
	for side: StringName in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
		margin.add_theme_constant_override(side, 50)
	_shade.add_child(margin)
	margin.add_child(_words)
	_words.mouse_filter = MOUSE_FILTER_IGNORE
	_words.add_theme_constant_override(&"separation", 6)
	_shade.size_flags_horizontal = SIZE_SHRINK_END
	_shade.size_flags_vertical = SIZE_SHRINK_CENTER
	var frame := MarginContainer.new()
	frame.mouse_filter = MOUSE_FILTER_IGNORE
	frame.add_theme_constant_override(&"margin_right", 70)
	add_child(frame)
	frame.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	frame.add_child(_shade)
	_show(TOPICS[0])


static func lines_of(topic: Array) -> Array:
	var found: Array = []
	for one: String in topic[1]:
		found.append_array(Lesson.of(one))
	for group: String in topic[2]:
		found.append_array(Lines.of(group))
	return found


func _show(topic: Array) -> void:
	for old: Node in _words.get_children():
		_words.remove_child(old)
		old.queue_free()
	for line: Dictionary in lines_of(topic):
		_write("«%s»" % line.gsw, Ink.TEXT, Ink.PAPER)
		if not Words.is_swiss():
			_write(line.en, Ink.SMALL, Ink.SOFT)
		if line.get("keys"):
			var row := HintRow.new(line.keys, 30.0, Ink.SMALL)
			row.alignment = BoxContainer.ALIGNMENT_BEGIN
			_words.add_child(row)
		var gap := Control.new()
		gap.custom_minimum_size.y = 8.0
		_words.add_child(gap)


func _write(text: String, size_of: int, color: Color) -> void:
	var made: Label = Ink.label(text, size_of, color)
	made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	made.custom_minimum_size.x = words_wide
	_words.add_child(made)
