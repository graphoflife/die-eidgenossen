class_name ClothesPiecesPage
extends MenuPage
## Colours, hat and cloak of the outfit one wears, piece by piece. Opened from ClothesPage.

var _stage := FigureStage.new()
var _time: StringName
var _rows: Dictionary[StringName, MenuValue] = {}


func _init(time: StringName) -> void:
	super()
	_time = time
	hints = [[[&"ui_left", &"ui_right"], "hint.change"], [[&"look_left", &"look_right"], "hint.turn"], [&"ui_cancel", "hint.back"]]


func _fill() -> void:
	PersonPage.set_up_stage(self, _stage)
	column.offset_top = 84.0
	column.offset_bottom = -104.0
	column.offset_right = LEFT + PersonPage.COLUMN
	heading(OwnPerson.name_of(OwnPerson.outfit(OwnPerson.clothes(_time)[&"outfit"])))
	var look: FigureLook = OwnPerson.look(_time)
	var cloths: Array[Color] = OwnPerson.cloths_for(look)
	for piece: Array in [[&"main_color", "clothes.main"], [&"top_color", "clothes.top"], [&"second_color", "clothes.second"], [&"hose_left", "clothes.left_leg"], [&"hose_right", "clothes.right_leg"]]:
		_add(piece[0], PickRow.of(piece[1], cloths, look.get(piece[0]), cloths))
	var hats: Array = _hats()
	_add(&"headwear", MenuValue.words_of("clothes.hat", hats.map(_hat_word), hats, look.headwear))
	_add(&"hat_color", PickRow.of("clothes.hat_color", cloths, look.hat_color, cloths))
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
	var in_one: bool = look.garment in [FigureLook.Garment.SKI_SUIT, FigureLook.Garment.OVERALL]
	_rows[&"top_color"].visible = look.garment in [FigureLook.Garment.KNIT_JACKET, FigureLook.Garment.WINTER_COAT]
	_rows[&"hose_left"].visible = look.shows_legs() and not in_one
	_rows[&"hose_left"].title = "clothes.trousers" if look.is_today() else "clothes.left_leg"
	_rows[&"hose_right"].visible = look.shows_legs() and not look.is_today() and (not look.is_late() or look.legs == FigureLook.Legs.KNICKERBOCKERS)
	_rows[&"hat_color"].visible = look.headwear != FigureLook.Headwear.NONE
	_rows[&"has_cloak"].visible = not look.is_late()
	_rows[&"cloak_color"].visible = look.has_cloak and not look.is_late()
	_stage.show_look(look)

