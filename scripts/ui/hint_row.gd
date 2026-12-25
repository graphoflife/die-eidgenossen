class_name HintRow
extends HBoxContainer
## Buttons with a word each: [[&"use", "swing"], [[&"move_left", &"move_right"], "lean"]].
## Follows the device that was used last.

var tall: float = 34.0
var text_size: int = Ink.TEXT
var pairs: Array = []
## Dark writing without a shadow, for a light ground.
var on_light: bool = false


func _init(what: Array = [], height: float = 34.0, letters: int = Ink.TEXT) -> void:
	tall = height
	text_size = letters
	alignment = BoxContainer.ALIGNMENT_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override(&"separation", 34)
	show_pairs(what)


func _ready() -> void:
	Device.changed.connect(func(_kind: Device.Kind) -> void: _build())


func resize(height: float, letters: int) -> void:
	if height == tall and letters == text_size:
		return
	tall = height
	text_size = letters
	_build()


func show_pairs(what: Array) -> void:
	if what == pairs:
		return
	pairs = what
	_build()


func _build() -> void:
	for old: Node in get_children():
		remove_child(old)
		old.queue_free()
	for pair: Array in pairs:
		var both := HBoxContainer.new()
		both.mouse_filter = Control.MOUSE_FILTER_IGNORE
		both.add_theme_constant_override(&"separation", 11)
		var icons := HBoxContainer.new()
		icons.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icons.add_theme_constant_override(&"separation", 4)
		for mark: Dictionary in ButtonSign.of(pair[0], Device.kind):
			icons.add_child(ButtonIcon.new(mark, tall))
		both.add_child(icons)
		both.add_child(Ink.label(pair[1], text_size, Ink.DARK) if on_light else Ink.over_picture(Ink.label(pair[1], text_size)))
		add_child(both)
