class_name HowToListPage
extends MenuPage
## All cards again, by group.


func _fill() -> void:
	column.offset_top = 84.0
	column.offset_bottom = -104.0
	heading("menu.howto")
	choice("howto.lessons", func() -> void: asked.emit(LessonsPage.new()), Ink.TEXT)
	space(10.0)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	column.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.add_theme_constant_override(&"separation", 2)
	scroll.add_child(list)
	var group: String = ""
	for card: Dictionary in HowTo.all():
		if card.group != group:
			group = card.group
			var title: Label = Ink.label("howto." + group, Ink.SMALL, Ink.GOLD)
			title.custom_minimum_size.y = 46.0
			title.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
			list.add_child(title)
		var line := MenuChoice.new(Words.of(card, "title"), Ink.TEXT)
		line.pressed.connect(func() -> void: asked.emit(HowToPage.new(StringName(card.id))))
		list.add_child(line)
