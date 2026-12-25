class_name HowToPage
extends MenuPage
## One card, see HowTo.

## The button that goes on was taken, not "back".
signal tried

const BROAD: float = 1080.0
const PICTURE := Vector2(800, 450)

var _card: Dictionary
var _pictures: Array[Texture2D] = []
var _screen := TextureRect.new()
var _seconds: float = 0.0


func _init(id: StringName) -> void:
	super()
	_card = HowTo.find(id)
	hints = [[&"ui_accept", "hint.choose"], [&"ui_cancel", "hint.back"]]


func _fill() -> void:
	column.anchor_left = 0.5
	column.anchor_right = 0.5
	column.offset_left = -BROAD * 0.5
	column.offset_right = BROAD * 0.5
	column.offset_top = 60.0
	column.offset_bottom = -110.0
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	var veil := ColorRect.new()
	veil.color = Color(Ink.DARK, 0.62)
	veil.set_anchors_preset(PRESET_FULL_RECT)
	veil.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(veil)
	move_child(veil, 0)
	var title: Label = Ink.label(Words.of(_card, "title"), Ink.HEADING, Ink.PAPER, &"light")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	space(18.0)
	for path: String in _card.get("pictures", []):
		if ResourceLoader.exists(path):
			_pictures.append(load(path))
	if not _pictures.is_empty():
		_screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_screen.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_screen.custom_minimum_size = PICTURE
		_screen.size_flags_horizontal = SIZE_SHRINK_CENTER
		_screen.mouse_filter = MOUSE_FILTER_IGNORE
		_screen.texture = _pictures[0]
		column.add_child(_screen)
		space(18.0)
	var words: Label = text_block(Words.of(_card, "text"), 26, Ink.PAPER)
	words.custom_minimum_size.x = BROAD
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	space(16.0)
	column.add_child(HintRow.new(HowTo.pairs(_card), 44.0, 26))
	space(26.0)
	var mechanic := StringName(_card.get("level", ""))
	if mechanic != &"":
		var level: MenuValue = PlayPage.level_row(mechanic, "set.level")
		level.custom_minimum_size.x = 560.0
		level.size_flags_horizontal = SIZE_SHRINK_CENTER
		column.add_child(level)
	last_focus = choice("howto.go", func() -> void:
		tried.emit()
		done.emit())
	last_focus.size_flags_horizontal = SIZE_SHRINK_CENTER
	# The word moves in when it is chosen.
	last_focus.custom_minimum_size.x = Ink.font(&"light").get_string_size(tr("howto.go"), HORIZONTAL_ALIGNMENT_LEFT, -1, Ink.BIG).x + MenuChoice.MOVES + 4.0


func _process(delta: float) -> void:
	_seconds += delta
	if _pictures.size() > 1:
		_screen.texture = _pictures[int(_seconds * float(_card.get("per_second", 6))) % _pictures.size()]
