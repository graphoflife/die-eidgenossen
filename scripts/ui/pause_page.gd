class_name PausePage
extends MenuPage
## Esc while walking. On the right stands what the hands can do right now, so
## that nothing has to stay on the screen while playing.

const ON_FOOT: Array = [
	[[&"move_forward", &"move_left", &"move_back", &"move_right"], "foot.walk"], [&"run", "foot.run"], [&"jump", "foot.jump"],
	[&"sneak", "foot.sneak"], [&"roll", "foot.roll"], [&"interact", "foot.use"], [&"equip", "foot.equip"], [&"creative", "foot.creative"], [&"rest", "foot.rest"], [&"whistle", "foot.whistle"], [&"remind", "foot.remind"], [&"map", "foot.map"], [&"fly", "foot.fly"]]


## Why the game stopped by itself, "" = somebody pressed the button.
var _notice: String = ""


func _init(what_happened: String = "") -> void:
	super()
	_notice = what_happened


func _fill() -> void:
	hints = [[&"ui_accept", "hint.choose"], [&"ui_cancel", "hint.go_on"]]
	if Here.title() != "":
		column.add_child(Ink.label(Here.title(), Ink.HEADING, Ink.PAPER, &"light"))
	column.add_child(Ink.label(Here.moment(), Ink.TEXT, Ink.SOFT))
	if not Prompt.task.is_empty():
		space(14.0)
		text_block(Words.of(Prompt.task, "text"), Ink.TEXT, Ink.GOLD)
	push_down()
	if _notice != "":
		text_block(_notice, Ink.TEXT, Ink.GOLD)
		space(18.0)
	choice("menu.go_on", done.emit)
	if CreativePage.can_open(get_tree()):
		choice("menu.creative", func() -> void: asked.emit(CreativePage.new()))
	if Landscape.running() != null and not Landscape.running().moods().is_empty():
		choice("menu.light", func() -> void: asked.emit(LightPage.new()))
	var hall: LabHall = LabLine.hall_of(get_tree())
	if hall != null:
		choice("lab.all_lanes", func() -> void: asked.emit(LabPage.new(hall)))
	elif get_tree().get_first_node_in_group(LabLight.GROUP) != null:
		choice("menu.light", func() -> void: asked.emit(LabSkyPage.new(get_tree().get_first_node_in_group(LabLight.GROUP))))
	choice("menu.map", _open_map)
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player != null and player.gear != null and player.gear.allowed:
		choice("menu.gear", func() -> void: asked.emit(GearPage.new(player.gear)))
	if player != null and OwnPerson.wears(player.get_node(^"Body") as Figure):
		choice("menu.clothes", func() -> void: asked.emit(ClothesPage.new()))
		choice("menu.person", func() -> void: asked.emit(PersonPage.new()))
	choice("menu.howto", func() -> void: asked.emit(HowToListPage.new()))
	choice("menu.settings", func() -> void: asked.emit(SettingsPage.new()))
	choice("menu.to_title", _leave)
	push_down()
	_write_controls()


func _open_map() -> void:
	if PlacePage.can_open(get_tree().get_first_node_in_group(&"player") as Player):
		asked.emit(PlacePage.new())
	else:
		asked.emit(MapPage.new(MapPage.Kind.WALK))


func _leave() -> void:
	done.emit()
	Journey.to_title()


func _write_controls() -> void:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override(&"panel", StyleBoxEmpty.new())
	frame.mouse_filter = MOUSE_FILTER_IGNORE
	var margin := MarginContainer.new()
	margin.mouse_filter = MOUSE_FILTER_IGNORE
	for side: StringName in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
		margin.add_theme_constant_override(side, 54)
	var list := VBoxContainer.new()
	frame.set_anchors_and_offsets_preset(PRESET_CENTER_RIGHT)
	frame.grow_horizontal = GROW_DIRECTION_BEGIN
	frame.grow_vertical = GROW_DIRECTION_BOTH
	frame.offset_right = -70.0
	list.add_theme_constant_override(&"separation", 15)
	list.mouse_filter = MOUSE_FILTER_IGNORE
	frame.add_child(Ink.shade(0.5))
	frame.add_child(margin)
	margin.add_child(list)
	add_child(frame)
	for pair: Array in what_now(get_tree()):
		var row := HintRow.new([pair], 32.0, 20)
		row.alignment = BoxContainer.ALIGNMENT_BEGIN
		list.add_child(row)


static func what_now(tree: SceneTree) -> Array:
	var player := tree.get_first_node_in_group(&"player") as Player
	if player != null and player.skill != null and not player.skill.hints().is_empty():
		return player.skill.hints()
	if player != null and player.other_way != null and player.other_way.has_meta(&"hints"):
		return player.other_way.get_meta(&"hints")
	return ON_FOOT
