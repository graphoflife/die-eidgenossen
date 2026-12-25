class_name PlayPage
extends MenuPage
## How everything plays: one level for all, on a second page one for each mechanic
## that has a card with a level, the ways of fighting and shooting, and blood.

const LEVELS: Array[String] = ["level.playful", "level.middle", "level.real"]
const KINDS: Array = [Levels.Kind.PLAYFUL, Levels.Kind.MIDDLE, Levels.Kind.REAL]

## The second page: only the levels of the single mechanics.
var _single: bool = false


func _init(single: bool = false) -> void:
	super()
	_single = single
	hints = [[[&"ui_left", &"ui_right"], "hint.change"], [&"ui_cancel", "hint.back"]]


func _fill() -> void:
	column.offset_top = 84.0
	column.offset_bottom = -104.0
	column.offset_right = LEFT + 640.0
	if _single:
		heading("set.each_level")
		_single_levels()
		return
	heading("menu.playing")
	_add(&"play_level", MenuValue.words_of("set.level", LEVELS, KINDS, Options.play_level))
	space(16.0)
	_add(&"fight_way", MenuValue.words_of("set.fight_way", FightWay.ALL.map(func(id: StringName) -> String: return FightWay.get_way(id).title), FightWay.ALL, Options.fight_way))
	_add(&"bow_way", MenuValue.words_of("set.bow_way", BowWay.ALL.map(func(id: StringName) -> String: return BowWay.get_way(id).title), BowWay.ALL, Options.bow_way))
	_add(&"blood", MenuValue.words_of("set.blood", SettingsPage.SWITCH, [false, true], Options.blood))
	space(16.0)
	choice("set.each_level", func() -> void: asked.emit(PlayPage.new(true)), Ink.TEXT)


func _single_levels() -> void:
	var known: Array[String] = []
	for card: Dictionary in HowTo.all():
		var level: String = card.get("level", "")
		# Two cards may explain the same mechanic, like two ways of being on foot.
		if level != "" and level not in known:
			known.append(level)
			column.add_child(level_row(StringName(level), Words.of(card, "title")))


func _add(id: StringName, row: MenuValue) -> void:
	row.moved.connect(func(value: Variant) -> void: Options.choose(id, value))
	column.add_child(row)


## The level of one mechanic; also stands on its card. The same level as all others
## means: it goes along with them.
static func level_row(mechanic: StringName, title: String) -> MenuValue:
	var row: MenuValue = MenuValue.words_of(title, LEVELS, KINDS, int(Levels.of(mechanic)))
	row.moved.connect(func(value: int) -> void:
		if value == Options.play_level:
			Levels.choose_as_all(mechanic)
		else:
			Levels.choose(mechanic, value as Levels.Kind))
	return row
