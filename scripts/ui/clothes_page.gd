class_name ClothesPage
extends MenuPage
## Clothes: first a whole outfit, below its single pieces. What suits the time one is in
## comes first, but everything can be worn everywhere. Kept for each time.

var _stage := FigureStage.new()
var _time: StringName = OwnPerson.time_of(WorldTime.year)
var _rows: Dictionary[StringName, MenuValue] = {}


func _init() -> void:
	super()
	hints = [[[&"ui_left", &"ui_right"], "hint.change"], [[&"look_left", &"look_right"], "hint.turn"], [&"ui_cancel", "hint.back"]]


func _fill() -> void:
	PersonPage.set_up_stage(self, _stage)
	column.offset_top = 84.0
	column.offset_bottom = -104.0
	column.offset_right = LEFT + PersonPage.COLUMN
	heading("menu.clothes")
	var look: FigureLook = OwnPerson.look(_time)
	var all: Array[Dictionary] = OwnPerson.outfits(_time)
	var ids: Array = all.map(func(one: Dictionary) -> StringName: return StringName(one.id))
	var outfit: MenuValue = MenuValue.words_of("clothes.outfit", all.map(OwnPerson.name_of), ids, StringName(OwnPerson.clothes(_time)[&"outfit"]))
	outfit.moved.connect(func(id: StringName) -> void:
		OwnPerson.put_on(_time, id)
		_show_pieces())
	column.add_child(outfit)
	space(18.0)
	for piece: Array in [[&"main_color", "clothes.main"], [&"top_color", "clothes.top"], [&"second_color", "clothes.second"], [&"hose_left", "clothes.left_leg"], [&"hose_right", "clothes.right_leg"]]:
		_add(piece[0], PickRow.of(piece[1], OwnPerson.CLOTHS, look.get(piece[0]), OwnPerson.CLOTHS))
	var hats: Array = _hats()
	_add(&"headwear", MenuValue.words_of("clothes.hat", hats.map(_hat_word), hats, look.headwear))
	_add(&"hat_color", PickRow.of("clothes.hat_color", OwnPerson.CLOTHS, look.hat_color, OwnPerson.CLOTHS))
	_add(&"has_cloak", MenuValue.words_of("clothes.cloak", SettingsPage.SWITCH, [false, true], look.has_cloak))
	_add(&"cloak_color", PickRow.of("clothes.cloak_color", OwnPerson.CLOTHS, look.cloak_color, OwnPerson.CLOTHS))
	space(14.0)
	choice("clothes.done", done.emit, Ink.TEXT)
	_show_pieces()


## All of the time the outfit comes from, and the one it has.
func _hats() -> Array:
	var outfit: Dictionary = OwnPerson.outfit(OwnPerson.clothes(_time)[&"outfit"])
	var now: int = OwnPerson.look(_time).headwear
	var found: Array = OwnPerson.HATS[StringName(outfit.time)].map(func(id: String) -> int: return FigureLook.Headwear[id])
	if not found.has(now):
		found.append(now)
	return found


static func _hat_word(id: int) -> String:
	return "hat." + (FigureLook.Headwear.find_key(id) as String).to_lower()


func _add(what: StringName, row: MenuValue) -> void:
	_rows[what] = row
	row.custom_minimum_size.y = 46.0
	row.moved.connect(func(value: Variant) -> void:
		OwnPerson.change_piece(_time, what, value)
		_show_pieces())
	column.add_child(row)


## Only pieces that can be seen on this outfit.
func _show_pieces() -> void:
	var look: FigureLook = OwnPerson.look(_time)
	var hats: Array = _hats()
	_rows[&"headwear"].values = hats
	_rows[&"headwear"].words = hats.map(_hat_word)
	for what: StringName in _rows:
		var row: MenuValue = _rows[what]
		row.value = (row as PickRow).nearest(look.get(what)) if row is PickRow else look.get(what)
		row.queue_redraw()
	var long: bool = look.has_long_skirt() or look.woman and look.is_late()
	_rows[&"top_color"].visible = look.garment in [FigureLook.Garment.KNIT_JACKET, FigureLook.Garment.WINTER_COAT]
	_rows[&"hose_left"].visible = not long
	_rows[&"hose_right"].visible = not long and (not look.is_late() or look.legs == FigureLook.Legs.KNICKERBOCKERS)
	_rows[&"hat_color"].visible = look.headwear != FigureLook.Headwear.NONE
	_rows[&"has_cloak"].visible = not look.is_late()
	_rows[&"cloak_color"].visible = look.has_cloak and not look.is_late()
	_stage.show_look(look)


func _exit_tree() -> void:
	PersonPage.dress_player(get_tree(), _stage)
