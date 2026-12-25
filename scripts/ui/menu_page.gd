class_name MenuPage
extends Control
## One page of a menu. The left column holds a heading and the lines; Menu
## shows one page at a time and leads back.

@warning_ignore("unused_signal")
signal asked(page: MenuPage)     ## open this one over me
@warning_ignore("unused_signal")
signal done                      ## back to where one came from

## Distance of the column from the left edge, and its width.
const LEFT: float = 132.0
const WIDE: float = 440.0

var column := VBoxContainer.new()
## What the focus returns to when the page comes back.
var last_focus: Control
var hints: Array = [[&"ui_accept", "hint.choose"], [&"ui_cancel", "hint.back"]]


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	column.position = Vector2(LEFT, 0)
	column.anchor_bottom = 1.0
	column.offset_left = LEFT
	column.offset_right = LEFT + WIDE
	column.offset_top = 120.0
	column.offset_bottom = -120.0
	column.mouse_filter = MOUSE_FILTER_IGNORE
	column.add_theme_constant_override(&"separation", 2)


## Called by Menu; fills the page.
func build() -> void:
	add_child(column)
	_fill()


## For the page itself.
func _fill() -> void:
	pass


## A page can use "hint.back" for itself first. True = it did.
func goes_back() -> bool:
	return false


## True while the stick does something else than walk through the lines.
func uses_stick() -> bool:
	return false


func first_focus() -> Control:
	if is_instance_valid(last_focus) and last_focus.is_inside_tree() and last_focus.is_visible_in_tree():
		return last_focus
	for child: Node in column.find_children("*", "Control", true, false):
		if (child as Control).focus_mode == FOCUS_ALL and not (child is Button and (child as Button).disabled):
			return child as Control
	return null


func heading(text: String) -> void:
	column.add_child(Ink.label(text, Ink.HEADING, Ink.PAPER, &"light"))
	space(26.0)


func space(tall: float) -> void:
	var gap := Control.new()
	gap.custom_minimum_size.y = tall
	gap.mouse_filter = MOUSE_FILTER_IGNORE
	column.add_child(gap)


func push_down() -> void:
	var gap := Control.new()
	gap.size_flags_vertical = SIZE_EXPAND_FILL
	gap.mouse_filter = MOUSE_FILTER_IGNORE
	column.add_child(gap)


func choice(text: String, action: Callable, big: int = Ink.BIG) -> MenuChoice:
	var made := MenuChoice.new(text, big)
	made.pressed.connect(action)
	column.add_child(made)
	return made


func text_block(text: String, size_of: int = Ink.TEXT, color: Color = Ink.SOFT) -> Label:
	var made: Label = Ink.label(text, size_of, color)
	made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	made.custom_minimum_size.x = WIDE
	made.add_theme_constant_override(&"line_spacing", 7)
	column.add_child(made)
	return made
