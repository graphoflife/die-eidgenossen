class_name SettingsPage
extends MenuPage
## Everything one can set, on one page. Changes work at once and are kept.

const LEVEL_NAMES: Array[String] = ["set.low", "set.medium", "set.high", "set.very_high"]
const SWITCH: Array[String] = ["set.off", "set.on"]


func _init() -> void:
	super()
	hints = [[[&"ui_left", &"ui_right"], "hint.change"], [&"ui_cancel", "hint.back"]]


func _fill() -> void:
	column.offset_top = 56.0
	column.offset_bottom = -104.0
	column.offset_right = LEFT + 580.0
	heading("menu.settings")
	_add(&"language", MenuValue.words_of("set.language", Words.NAMES, Words.LANGUAGES, Options.language))
	_switch(&"subtitles", "set.subtitles")
	_add(&"text_size", MenuValue.words_of("set.text_size", ["set.small", "set.normal", "set.large"], Options.TEXT_SIZES.keys(), Options.text_size))
	_add(&"minimap", MenuValue.words_of("set.minimap", ["set.on", "set.moving", "set.off"], Minimap.WAYS, Options.minimap))
	_add(&"minimap_turns", MenuValue.words_of("set.minimap_up", ["set.north_up", "set.view_up"], [false, true], Options.minimap_turns))
	space(GAP)
	_percent(&"volume", "set.volume")
	_percent(&"music", "set.music")
	_percent(&"nature", "set.nature")
	space(GAP)
	var graphics: MenuValue = MenuValue.words_of("set.graphics", LEVEL_NAMES, Quality.LEVELS.keys(), Quality.level)
	graphics.moved.connect(func(level: StringName) -> void:
		if Options.remembers:
			Quality.choose(level)
		else:
			Quality.use(level))
	column.add_child(graphics)
	_switch(&"full_screen", "set.full_screen")
	_switch(&"vsync", "set.vsync")
	_switch(&"soft_flashes", "set.soft_flashes")
	space(GAP)
	_add(&"look_speed", MenuValue.number("set.look_speed", 0.3, 2.5, 0.1, Options.look_speed, func(v: float) -> String: return "%.1f" % v))
	_add(&"invert_look", MenuValue.words_of("set.invert_look", ["set.usual", "set.inverted"], [false, true], Options.invert_look))
	space(GAP)
	choice("menu.playing", func() -> void: asked.emit(PlayPage.new()), Ink.TEXT)
	choice("set.controller", func() -> void: asked.emit(ControllerPage.new()), Ink.TEXT)
	push_down()
	text_block("set.credit", Ink.SMALL, Ink.FADED)


## Space between things that do not belong together.
const GAP: float = 13.0


func _switch(id: StringName, title: String) -> void:
	_add(id, MenuValue.words_of(title, SWITCH, [false, true], Options.get(id)))


func _percent(id: StringName, title: String) -> void:
	_add(id, MenuValue.number(title, 0.0, 1.0, 0.05, Options.get(id), func(v: float) -> String: return "%d" % roundi(v * 100.0)))


func _add(id: StringName, row: MenuValue) -> void:
	row.moved.connect(func(value: Variant) -> void: Options.choose(id, value))
	column.add_child(row)
