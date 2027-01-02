class_name CreativePage
extends MenuPage
## Everything there is, on one page: a word, and one has it. G opens and closes it.
## What it does stands in Creative.

const COLUMNS: Array = [["creative.vehicles", Creative.VEHICLES + Creative.GAMES], ["creative.worn", Creative.WORN], ["creative.weapons", Creative.WEAPONS], ["creative.tools", Creative.TOOLS]]
const COLUMN_WIDE: float = 350.0
const GAP: float = 60.0

## The page opens where one was the last time.
static var _last: StringName = &"car"


## Not while a story wants empty hands.
static func can_open(tree: SceneTree) -> bool:
	var player := tree.get_first_node_in_group(&"player") as Player
	return player != null and player.gear != null and player.gear.allowed and not player.life.is_down()


func _fill() -> void:
	hints = [[&"ui_accept", "creative.take"], [&"ui_cancel", "hint.back"]]
	column.offset_top = 96.0
	column.offset_bottom = -96.0
	column.offset_right = LEFT + COLUMN_WIDE * COLUMNS.size() + GAP * (COLUMNS.size() - 1)
	var veil := ColorRect.new()
	veil.color = Color(Ink.DARK, 0.55)
	veil.set_anchors_preset(PRESET_FULL_RECT)
	veil.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(veil)
	move_child(veil, 0)
	heading("menu.creative")
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", int(GAP))
	row.mouse_filter = MOUSE_FILTER_IGNORE
	column.add_child(row)
	for part: Array in COLUMNS:
		row.add_child(_list(part[0], part[1]))
	_join_columns(row)


## Left and right lead to the column beside, also from a line below its last one; up and down stay in
## the column, they would jump aslant into a longer one and leave the short ones out.
func _join_columns(row: Control) -> void:
	var columns: Array = row.get_children().map(func(list: Node) -> Array: return list.get_children().filter(func(one: Node) -> bool: return one is MenuChoice))
	for c: int in columns.size():
		for i: int in columns[c].size():
			var line: MenuChoice = columns[c][i]
			if i == 0:
				line.focus_neighbor_top = ^"."
			if i == columns[c].size() - 1:
				line.focus_neighbor_bottom = ^"."
			for way: Array in [[SIDE_LEFT, c - 1], [SIDE_RIGHT, c + 1]]:
				var beside: Array = columns[way[1]] if way[1] >= 0 and way[1] < columns.size() else [line]
				line.set_focus_neighbor(way[0], line.get_path_to(beside[mini(i, beside.size() - 1)]))


func _list(title: String, things: Array) -> Control:
	var list := VBoxContainer.new()
	list.custom_minimum_size.x = COLUMN_WIDE
	list.mouse_filter = MOUSE_FILTER_IGNORE
	list.add_theme_constant_override(&"separation", 4)
	list.add_child(Ink.label(title, Ink.TEXT, Ink.SOFT))
	var gap := Control.new()
	gap.custom_minimum_size.y = 14.0
	gap.mouse_filter = MOUSE_FILTER_IGNORE
	list.add_child(gap)
	for id: StringName in things:
		var line := MenuChoice.new(Creative.title(id), Ink.TEXT)
		line.pressed.connect(_take.bind(id))
		list.add_child(line)
		if id == _last:
			last_focus = line
	return list


func _take(id: StringName) -> void:
	_last = id
	_give_when_closed(get_tree(), id)


## Static: the page is gone when the menu has closed.
static func _give_when_closed(tree: SceneTree, id: StringName) -> void:
	await Pause.close()
	var player := tree.get_first_node_in_group(&"player") as Player
	if player != null:
		Creative.give(player, id)
