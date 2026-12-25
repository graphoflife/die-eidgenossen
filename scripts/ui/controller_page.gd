class_name ControllerPage
extends SettingsPage
## The part of the settings that belongs to the controller.

const HOLD: Array[String] = ["set.hold", "set.press"]


func _fill() -> void:
	column.offset_top = 84.0
	column.offset_bottom = -104.0
	column.offset_right = LEFT + 580.0
	heading("set.controller")
	_add(&"stick_speed", MenuValue.number("set.stick_speed", 0.3, 2.5, 0.1, Options.stick_speed, func(v: float) -> String: return "%.1f" % v))
	_add(&"invert_look", MenuValue.words_of("set.invert_look", ["set.usual", "set.inverted"], [false, true], Options.invert_look))
	_add(&"dead_zone", MenuValue.number("set.dead_zone", 0.05, 0.5, 0.05, Options.dead_zone, func(v: float) -> String: return "%d" % roundi(v * 100.0)))
	_switch(&"swap_sticks", "set.swap_sticks")
	space(GAP)
	_add(&"run_press", MenuValue.words_of("set.run", HOLD, [false, true], Options.run_press))
	_add(&"aim_press", MenuValue.words_of("set.aim", HOLD, [false, true], Options.aim_press))
	_switch(&"vibration", "set.vibration")
	space(GAP)
	choice("set.all_buttons", func() -> void: asked.emit(ButtonsPage.new()), Ink.TEXT)
