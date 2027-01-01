class_name ClothesPage
extends MenuPage
## The wardrobe: a small picture of every outfit, sorted by time, the present one first.
## The large figure shows at once what one looks at; the button puts it on, and pressed
## again leads to its colours. Everything can be worn everywhere. Kept for each time.

const IN_A_ROW: int = 5
const GAP: int = 6

## False while nobody walks about: then one says for which time one chooses.
var _in_a_world: bool = true
var _time: StringName = OwnPerson.time_of(WorldTime.year)
var _stage := FigureStage.new()
var _name := Ink.label("", Ink.TEXT, Ink.GOLD)
var _scroll := ScrollContainer.new()
var _tiles: Dictionary[StringName, OutfitTile] = {}
## What the large figure wears.
var _shown: StringName


func _init() -> void:
	super()
	hints = [[&"ui_accept", "hint.wear"], [[&"look_left", &"look_right"], "hint.turn"], [&"ui_cancel", "hint.back"]]


func _fill() -> void:
	_in_a_world = get_tree().get_first_node_in_group(&"player") != null
	PersonPage.set_up_stage(self, _stage)
	column.offset_top = 64.0
	column.offset_bottom = -104.0
	column.offset_right = LEFT + PersonPage.COLUMN
	column.add_child(Ink.label("menu.clothes", Ink.HEADING, Ink.PAPER, &"light"))
	column.add_child(_name)
	if not _in_a_world:
		var times: Array = OwnPerson.TIMES.map(func(one: StringName) -> String: return "clothes.time_" + one)
		var when: MenuValue = MenuValue.words_of("clothes.when", times, OwnPerson.TIMES, _time)
		when.moved.connect(func(time: StringName) -> void:
			_time = time
			_refresh())
		column.add_child(when)
	space(8.0)
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	column.add_child(_scroll)
	_build_tiles()
	space(8.0)
	choice("clothes.pieces", _open_pieces, Ink.TEXT)
	_refresh()
	last_focus = _tiles.get(_worn())


func _build_tiles() -> void:
	var list := VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.mouse_filter = MOUSE_FILTER_PASS
	_scroll.add_child(list)
	var time: String = ""
	var grid: GridContainer
	for one: Dictionary in OwnPerson.outfits(_time):
		if one.time != time:
			time = one.time
			list.add_child(Ink.label("clothes.time_" + time, Ink.SMALL, Ink.SOFT))
			grid = GridContainer.new()
			grid.columns = IN_A_ROW
			grid.mouse_filter = MOUSE_FILTER_PASS
			grid.add_theme_constant_override(&"h_separation", GAP)
			grid.add_theme_constant_override(&"v_separation", GAP)
			list.add_child(grid)
		var id := StringName(one.id)
		var tile := OutfitTile.new(OwnPerson.picture_of(id))
		tile.focus_entered.connect(_show.bind(id))
		tile.pressed.connect(_wear.bind(id))
		grid.add_child(tile)
		_tiles[id] = tile


func _worn() -> StringName:
	return StringName(OwnPerson.clothes(_time)[&"outfit"])


func _show(id: StringName) -> void:
	_shown = id
	_name.text = OwnPerson.name_of(OwnPerson.outfit(id))
	_stage.show_look(OwnPerson.look(_time) if id == _worn() else OwnPerson.look_in({&"outfit": id}))


func _wear(id: StringName) -> void:
	if id == _worn():
		_open_pieces()
		return
	OwnPerson.put_on(_time, id)
	_refresh()


func _open_pieces() -> void:
	asked.emit(ClothesPiecesPage.new(_time))


## The worn outfit is marked, and the figure has it on.
func _refresh() -> void:
	for id: StringName in _tiles:
		_tiles[id].worn = id == _worn()
	_show(_worn())


## Comes back from the colours, too.
func first_focus() -> Control:
	_refresh()
	var target: Control = _tiles.get(_worn(), super())
	_scroll.ensure_control_visible.call_deferred(target)
	return target


## What was only looked at is not put on.
func _exit_tree() -> void:
	PersonPage.dress_player(get_tree(), _stage if _shown == _worn() else null)
