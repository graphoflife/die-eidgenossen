class_name LabPage
extends MenuPage
## The list of the lab: every lane, and at the end the doors to other places. Left
## and right on a lane choose its version, enter goes there.

var _hall: LabHall


func _init(hall: LabHall) -> void:
	super()
	_hall = hall
	hints = [[&"ui_accept", "hint.go_there"], [[&"ui_left", &"ui_right"], "hint.version"], [&"ui_cancel", "hint.back"]]


func _fill() -> void:
	column.offset_top = 84.0
	column.offset_bottom = -104.0
	column.offset_right = LEFT + 700.0
	# Behind the list the lab is white.
	var veil := ColorRect.new()
	veil.color = Color(Ink.DARK, 0.45)
	veil.set_anchors_preset(PRESET_FULL_RECT)
	veil.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(veil)
	move_child(veil, 0)
	heading("lab.title")
	var scroll := ScrollContainer.new()
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.focus_mode = FOCUS_NONE
	column.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.add_theme_constant_override(&"separation", 2)
	scroll.add_child(list)
	for lane: Dictionary in _hall.lanes:
		var line: Control = _line_of(lane)
		list.add_child(line)
		if lane.id == _hall.current:
			last_focus = line
	var light := get_tree().get_first_node_in_group(LabLight.GROUP) as LabLight
	if light != null:
		_add(list, "menu.light", func() -> void: asked.emit(LabSkyPage.new(light)))
	if _hall.current != &"":
		_add(list, "lab.put_back", _put_back)
	for door: Dictionary in _hall.doors:
		_add(list, Words.of(door, "title"), _go_through.bind(_hall, StringName(door.id)))


func _line_of(lane: Dictionary) -> Control:
	var id: StringName = lane.id
	var versions: Array = lane.get("versions", [])
	if versions.is_empty():
		var plain := MenuChoice.new(Words.of(lane, "title"), Ink.TEXT)
		plain.pressed.connect(_go_to.bind(_hall, id))
		return plain
	var row: MenuValue = MenuValue.words_of(Words.of(lane, "title"), versions.map(func(one: Dictionary) -> String: return Words.of(one, "title")),
			versions.map(func(one: Dictionary) -> StringName: return one.id), _hall.chosen(id))
	row.moved.connect(func(version: StringName) -> void: _hall.choose(id, version))
	row.accepts = _go_to.bind(_hall, id)
	return row


func _add(list: Control, text: String, action: Callable) -> void:
	var gap := Control.new()
	gap.custom_minimum_size.y = 14.0
	gap.mouse_filter = MOUSE_FILTER_IGNORE
	list.add_child(gap)
	var line := MenuChoice.new(text, Ink.TEXT)
	line.pressed.connect(action)
	list.add_child(line)


func _put_back() -> void:
	_hall.put_back(_hall.current)
	done.emit()


## Static: the page is gone when the menu has closed.
static func _go_to(hall: LabHall, id: StringName) -> void:
	await Pause.close()
	if is_instance_valid(hall):
		hall.go_to(id)


static func _go_through(hall: LabHall, door: StringName) -> void:
	await Pause.close()
	if is_instance_valid(hall):
		hall.go_through(door)
