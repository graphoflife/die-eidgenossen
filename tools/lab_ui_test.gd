extends Node
## Open tools/lab_ui_test.tscn and press F6, works headless. The interface of the lab:
## line, numbers, key line, list, cards. Lanes are read from the hall, new ones too.

var _failures: int = 0
var _errors := ErrorCount.new()
var _hall: LabHall
var _line: LabLine


func _ready() -> void:
	OS.add_logger(_errors)
	Options.for_tools = true
	HowTo.at_boards = false
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	_line = Prompt.find_children("*", "LabLine", false, false)[0]
	_check(LabLine.hall_of(get_tree()) == null and not _line._row.visible, "outside of the lab there is no line")
	get_tree().change_scene_to_file(Journey.SCENES[&"lab"])
	while LabLine.hall_of(get_tree()) == null:
		await get_tree().process_frame
	_hall = LabLine.hall_of(get_tree())
	await _wait(60)
	for lane: Dictionary in _hall.lanes:
		await _lane(lane)
	await _list()
	await _cards()
	await _own_cards()
	var errors: Array[String] = _errors.take()
	_check(errors.is_empty(), "no errors", str(errors))
	print("lab ui test: %d failure(s)" % _failures)
	get_tree().quit(_failures)


func _lane(lane: Dictionary) -> void:
	_hall.go_to(lane.id)
	await _wait(40)
	_check(_line._row.visible and _line._lane.text == Words.of(lane, "title"), "%s: the line names it" % lane.id, _line._lane.text)
	_check(_line._versions.get_child_count() == lane.versions.size(), "%s: all versions stand there" % lane.id)
	var card: Dictionary = HowTo.find(LabLine.card_of(_hall, lane.id))
	_check(not card.is_empty(), "%s: has a card" % lane.id)
	_check(Prompt._all_hints == HowTo.pairs(card), "%s: the key line belongs to it" % lane.id, str(Prompt._all_hints).left(80))
	_check(_hall.numbers(lane.id).all(func(one: Array) -> bool: return _has_word(str(one[0]))), "%s: its numbers have German words" % lane.id, str(_hall.numbers(lane.id)))
	var before: StringName = _hall.chosen(lane.id)
	for version: Dictionary in lane.versions:
		_hall.choose(lane.id, version.id)
		await _wait(6)
		var gold: Array = _line._versions.get_children().filter(func(one: Label) -> bool: return one.get_theme_color(&"font_color") == LabLine.CHOSEN)
		_check(gold.size() == 1 and gold[0].text == Words.of(version, "title"), "%s: %s is the coloured one" % [lane.id, version.id])
		if version.get("card", "") != "":
			_check(Prompt._all_hints == HowTo.pairs(HowTo.find(StringName(version.card))), "%s: %s has its own key line" % [lane.id, version.id], str(Prompt._all_hints).left(90))
	if before != &"":
		_hall.choose(lane.id, before)
	await _wait(6)


func _has_word(id: String) -> bool:
	return TranslationServer.get_translation_object("de_CH").get_message(id) != &""


func _list() -> void:
	_hall.go_to(_hall.lanes[0].id)
	await _wait(30)
	var press := InputEventAction.new()
	press.action = &"lab_list"
	press.pressed = true
	Input.parse_input_event(press)
	await _wait(10)
	var page := Pause.menu.find_children("*", "LabPage", true, false)[0] as LabPage if Pause.menu != null else null
	_check(page != null, "its button opens the list")
	if page == null:
		return
	# The last one with a choice.
	var goal: Dictionary = _hall.lanes.filter(func(lane: Dictionary) -> bool: return lane.versions.size() > 1)[-1]
	var rows: Array[Node] = page.find_children("*", "MenuValue", true, false) + page.find_children("*", "MenuChoice", true, false)
	for lane: Dictionary in _hall.lanes:
		_check(rows.any(func(row: Node) -> bool: return Words.of(lane, "title") in [row.get("title"), row.get("text")]), "%s stands in the list" % lane.id)
	for row: Node in rows:
		if row is MenuValue and row.title == Words.of(goal, "title"):
			var second: Dictionary = goal.versions[1]
			var before: StringName = _hall.chosen(goal.id)
			row.change(1)
			_check(_hall.chosen(goal.id) != before, "right chooses the next version", String(second.id))
			row.change(-1)
			row.accepts.call()
	await _wait(40)
	_check(Pause.menu == null and _hall.current == goal.id, "enter goes there", String(_hall.current))


## Each card comes by itself, once.
func _cards() -> void:
	_hall.go_to(_hall.lanes[0].id)
	await _wait(30)
	HowTo.at_boards = true
	_hall.go_to(_hall.lanes[1].id)
	await _wait(30)
	_check(Pause.menu != null and get_tree().paused, "the first time the card opens")
	await Pause.close()
	_hall.go_to(_hall.lanes[0].id)
	await _wait(30)
	if Pause.menu != null:
		await Pause.close()
	_hall.go_to(_hall.lanes[1].id)
	await _wait(30)
	_check(Pause.menu == null, "the second time it stays away")


## A version with a card of its own shows that one, the first time it is chosen.
func _own_cards() -> void:
	for lane: Dictionary in _hall.lanes:
		for version: Dictionary in lane.versions:
			if version.get("card", "") == "":
				continue
			_hall.go_to(lane.id)
			await _wait(30)
			if Pause.menu != null:
				await Pause.close()
			var before: StringName = _hall.chosen(lane.id)
			_hall.choose(lane.id, version.id)
			await _wait(10)
			var page := Pause.menu.page() as HowToPage if Pause.menu != null else null
			_check(page != null and page._card.id == String(version.card), "%s: %s opens its own card" % [lane.id, version.id])
			if Pause.menu != null:
				await Pause.close()
			_hall.choose(lane.id, before)
			await _wait(10)


func _wait(frames: int) -> void:
	for i: int in frames:
		await get_tree().process_frame


func _check(good: bool, what: String, more: String = "") -> void:
	print("%s  %s   %s" % ["ok  " if good else "FAIL", what, more])
	if not good:
		_failures += 1
