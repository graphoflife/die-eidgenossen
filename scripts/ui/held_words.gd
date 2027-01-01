class_name HeldWords
extends PanelContainer
## A line that stays until the player goes on. It is written letter by letter;
## when it is complete, the button that goes on stands below it.

@export var letters_per_second: float = 48.0
## Longer lines are broken here, pixels at usual letters.
@export var widest: float = 1250.0
@export var fade_seconds: float = 0.15
@export var sign_height: float = 30.0

var _words: Label = Ink.over_picture(Ink.label(""))
var _meaning: Label = Ink.over_picture(Ink.label("", Ink.TEXT, Ink.SOFT))
var _sign := HintRow.new([[&"interact", ""]])
var _written: float = 0.0
var _held: bool = false
var _asks: bool = true
var _seconds: float = 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override(&"panel", StyleBoxEmpty.new())
	modulate.a = 0.0
	visible = false
	for one: Label in [_words, _meaning]:
		one.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		one.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		# The line keeps its place while it is written.
		one.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING


func rows() -> Array:
	return [_words, _meaning, _sign]


func use_sizes(words: float, meaning: float, by: float) -> void:
	_words.add_theme_font_size_override(&"font_size", roundi(words * by))
	_meaning.add_theme_font_size_override(&"font_size", roundi(meaning * by))
	_sign.resize(sign_height * by, roundi(sign_height * 0.7 * by))
	_fit()


## asks: whether the sign appears; answers have a sign of their own. from: so many
## letters stand there already.
func hold(words: String, meaning: String, asks: bool = true, from: int = 0) -> void:
	_words.text = words
	_meaning.text = meaning
	_words.visible = words != ""
	_meaning.visible = meaning != ""
	_written = from
	_held = true
	_asks = asks
	_seconds = 0.0
	_fit()
	_show_letters()


func let_go() -> void:
	_held = false


func is_held() -> bool:
	return _held


func is_written() -> bool:
	return _written >= _words.text.length()


func write_out() -> void:
	_written = INF
	_show_letters()


## At once: another place.
func vanish() -> void:
	_held = false
	modulate.a = 0.0
	visible = false


func _process(delta: float) -> void:
	modulate.a = move_toward(modulate.a, 1.0 if _held else 0.0, delta / fade_seconds)
	visible = modulate.a > 0.0
	if not _held:
		return
	_seconds += delta
	if not is_written():
		_written += delta * letters_per_second
		_show_letters()
	_sign.modulate.a = (0.75 + 0.25 * sin(_seconds * 4.0)) if _asks and is_written() else 0.0


## Both languages are complete at the same moment.
func _show_letters() -> void:
	var share: float = 1.0 if is_written() else _written / _words.text.length()
	_words.visible_ratio = share
	_meaning.visible_ratio = share


func _fit() -> void:
	for one: Label in [_words, _meaning]:
		var size_now: int = one.get_theme_font_size(&"font_size")
		var wide: float = one.get_theme_font(&"font").get_multiline_string_size(one.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_now).x
		one.custom_minimum_size.x = minf(wide + 4.0, widest * Options.text_scale())
