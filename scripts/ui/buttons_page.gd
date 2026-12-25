class_name ButtonsPage
extends MenuPage
## All buttons of the device in the hand: on foot, and for what one does now.

const ALWAYS: Array = [[&"mouse_move", "foot.look"], [&"put_away", "put away"], [&"pause", "foot.pause"]]


func _init() -> void:
	super()
	hints = [[&"ui_cancel", "hint.back"]]


func _fill() -> void:
	column.offset_top = 84.0
	heading("set.all_buttons")
	_list(PausePage.ON_FOOT + ALWAYS, column)
	push_down()
	choice("menu.back", done.emit, Ink.TEXT)
	var now: Array = PausePage.what_now(get_tree())
	if now == PausePage.ON_FOOT:
		return
	var right := VBoxContainer.new()
	right.set_anchors_and_offsets_preset(PRESET_RIGHT_WIDE)
	right.offset_left = -LEFT - 520.0
	right.offset_top = 84.0
	right.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(right)
	right.add_child(Ink.label("foot.now", Ink.HEADING, Ink.PAPER, &"light"))
	_list(now, right)


func _list(pairs: Array, into: VBoxContainer) -> void:
	for pair: Array in pairs:
		var row := HintRow.new([pair], 32.0, 20)
		row.alignment = BoxContainer.ALIGNMENT_BEGIN
		row.custom_minimum_size.y = 44.0
		into.add_child(row)
