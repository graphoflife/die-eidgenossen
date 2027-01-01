extends CanvasLayer
## Autoload "Prompt": everything the game says to the player while walking.
## Nobody else writes on the open picture.
##
##   offer("Sit down", &"interact", place)   what a button does here; every frame while it stands
##   tell("The basket is empty.")            a short remark of the game
##   say(line)                               a spoken line: Swiss German and its translation
##                                           may go by itself: only for what is called out in passing
##   teach(line)                             the same from a teacher while the hands are busy: nothing
##                                           cuts it short, see LessonsPage for reading it again
##   hold(line)                              a line of a talk: stays until let_go(), see HeldWords
##   read(text), read_line(line)             stays until the player presses a button, see Reading
##   hints([[&"use", "swing"], [&"aim", "other bait"]])   what the hands can do now
##
##   task = {text = "...", text_de = "..."}   what the present side quest is about, one line; shown in the
##                                           pause and when somebody asks for it (remind), never by itself
##
## Offers are only seen when one looks at the thing; hints stay away once they
## have been followed three times, see Learned.
##
## Buttons are named by their action, never by their letter: the icon comes
## from ButtonSign. Several actions that belong together: [[&"move_left", &"move_right"], "lean"].

## An offer stands this far above the thing it belongs to, metres.
@export var offer_above: float = 1.25
## And never closer to the edge of the picture than this, pixels.
@export var edge: float = 150.0
@export var fade_seconds: float = 0.18
## Darkness behind the writing.
@export var breath: float = 0.60
## A thing is looked at within this share of the picture, from the middle.
@export var looked_at: float = 0.34
@export var remind_seconds: float = 4.0
## What is called out in passing stands at least so long, seconds.
@export var reading_least: float = 1.6
@export var reading_per_letter: float = 0.065
## Heights of icons and letters for a picture 1080 high, before Options.text_scale().
@export var offer_size := Vector2i(44, 29)
@export var hint_size := Vector2i(38, 25)
@export var spoken_size := Vector2i(33, 27)

var _offer := _panel()
var _offer_row := HintRow.new()
var _spoken := _panel()
var _words: Label = Ink.over_picture(Ink.label(""))
var _meaning: Label = Ink.over_picture(Ink.label("", Ink.TEXT, Ink.SOFT))
var _held := HeldWords.new()
var reading := Reading.new(_held)
var _hint := _panel()
var _hint_row := HintRow.new()

## Where one is, and what the side quest is about.
var _reminder := _panel()
var _where: Label = Ink.over_picture(Ink.label("", Ink.TEXT, Ink.PAPER, &"light"))
var _when: Label = Ink.over_picture(Ink.label("", Ink.TEXT, Ink.SOFT))
var _what: Label = Ink.over_picture(Ink.label("", Ink.TEXT, Ink.GOLD))

## The present side quest, see above; empty = none.
var task: Dictionary = {}
var learned := Learned.new()
var _strap := EquipStrap.new()

var _offered_at: int = -10
var _remind_until: int = 0
var _all_hints: Array = []
var _place := Vector3.INF
## Seconds of play; stands still in the pause, so nobody misses a line there.
var _clock: float = 0.0
var _spoken_until: float = 0.0
## What a teacher says now, [words, meaning, seconds], and what waits behind it.
var _taught: Array = []
var _lessons: Array[Array] = []
var _readable_at: float = 0.0
var _hint_until: int = 0


func _ready() -> void:
	for label: Label in [_words, _meaning]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fill(_offer, [_offer_row], 0)
	_fill(_spoken, [_words, _meaning], 4)
	_fill(_held, _held.rows(), 4)
	_fill(_hint, [_hint_row], 0)
	_fill(_reminder, [_where, _when, _what], 2)
	add_child(reading)
	add_child(FirstHints.new())
	add_child(learned)
	add_child(_strap)
	add_child(Minimap.new())
	add_child(MapButton.new())
	add_child(LabLine.new())
	Options.changed.connect(_use_sizes)
	get_window().size_changed.connect(_use_sizes)
	_use_sizes()


func _use_sizes() -> void:
	var by: float = Options.text_scale()
	_offer_row.resize(offer_size.x * by, roundi(offer_size.y * by))
	_hint_row.resize(hint_size.x * by, roundi(hint_size.y * by))
	_held.use_sizes(spoken_size.x, spoken_size.y, by)
	for pair: Array in [[_words, spoken_size.x], [_meaning, spoken_size.y], [_where, 34], [_when, 23], [_what, 26]]:
		(pair[0] as Label).add_theme_font_size_override(&"font_size", roundi(pair[1] * by))


## Call every frame while the offer stands. `at` is the thing itself in the world.
func offer(text: String, action: Variant = &"interact", at := Vector3.INF) -> void:
	_offered_at = Engine.get_process_frames()
	# A new thing: do not glide over from the last one.
	if _offer.modulate.a <= 0.0 or at != _place:
		_place = at
	_offer_row.show_pairs([[action, text]])


func tell(text: String, seconds: float = 2.2) -> void:
	if not _taught.is_empty() and _clock < _readable_at:
		_lessons.push_front(_taught)
	_taught = []
	_write(text, "", seconds)
	_readable_at = _spoken_until


## Something to read in peace: it goes only when the player presses a button.
## No button but `interact` belongs to it.
func read(text: String) -> void:
	reading.add(tr(text))


## The same for something that is said to the player.
func read_line(line: Dictionary) -> void:
	var both: PackedStringArray = _spoken_words(line)
	reading.add(both[0], both[1], true)


## A line of a talk. asks: whether the sign of the button appears below it.
func hold(line: Dictionary, asks: bool = true) -> void:
	var both: PackedStringArray = _spoken_words(line) if Options.subtitles else PackedStringArray(["", ""])
	_held.hold(both[0], both[1], asks)


func let_go() -> void:
	_held.let_go()


func is_written() -> bool:
	return _held.is_written()


func write_out() -> void:
	_held.write_out()


## `line` as in the dialogue files: gsw, en, de. People always speak Swiss
## German; who reads English gets it below. Drunk people have it slurred before.
func say(line: Dictionary, seconds: float = 3.4, words: String = "") -> void:
	if not Options.subtitles:
		return
	var both: PackedStringArray = _spoken_words(line, words)
	# A teacher who is interrupted says it once more afterwards.
	if not _taught.is_empty() and _clock < _readable_at:
		_lessons.push_front(_taught)
	_taught = []
	_write(both[0], both[1], maxf(seconds, _time_for(both)))
	_readable_at = _spoken_until


func teach(line: Dictionary, seconds: float = 3.4) -> void:
	if Options.subtitles:
		var both: PackedStringArray = _spoken_words(line)
		var lesson: Array = [both[0], both[1], maxf(seconds, _time_for(both))]
		# The same mistake twice in a row needs no second word.
		if lesson not in _lessons and (lesson != _taught or _clock >= _spoken_until):
			_lessons.append(lesson)


## So long a line needs to be read, seconds.
func reading_time(line: Dictionary) -> float:
	return _time_for(_spoken_words(line))


func _time_for(both: PackedStringArray) -> float:
	return reading_least + reading_per_letter * maxi(both[0].length(), both[1].length())


func _next_lesson() -> void:
	if _lessons.is_empty() or _clock < _readable_at and _clock < _spoken_until:
		return
	_taught = _lessons.pop_front()
	_write(_taught[0], _taught[1], _taught[2])
	_readable_at = _clock + _time_for(PackedStringArray([_taught[0], _taught[1]]))


func _spoken_words(line: Dictionary, words: String = "") -> PackedStringArray:
	return ["«%s»" % (words if words != "" else str(line.gsw)), "" if Words.is_swiss() else str(line.get("en", ""))]


func hints(pairs: Array, seconds: float = 6.0) -> void:
	_all_hints = pairs
	learned.watch(pairs)
	var new: Array = learned.filter(pairs)
	if new.is_empty():
		end_hints(0.0)
		return
	_hint_row.show_pairs(new)
	_hint_until = Time.get_ticks_msec() + int(seconds * 1000.0)


## They have been understood.
func end_hints(seconds: float = 0.8) -> void:
	_hint_until = mini(_hint_until, Time.get_ticks_msec() + int(seconds * 1000.0))


## Another place or a menu: nothing old stays on the screen.
func clear() -> void:
	_offered_at = -10
	_spoken_until = 0.0
	_lessons.clear()
	_taught = []
	_hint_until = 0
	_remind_until = 0
	reading.forget()
	_held.vanish()
	learned.watch([])
	for panel: Control in [_offer, _spoken, _hint, _reminder]:
		panel.modulate.a = 0.0
		panel.visible = false


## For a moment: where and when one is, and the side quest if there is one.
func remind() -> void:
	_where.text = Here.title()
	_where.visible = _where.text != ""
	_when.text = Here.moment()
	_what.text = Words.of(task, "text")
	_what.visible = _what.text != ""
	_remind_until = Time.get_ticks_msec() + int(remind_seconds * 1000.0)


## Then the upper edge belongs to the strap or the reminder.
func covers_top() -> bool:
	return _strap.is_shown() or _reminder.visible


func _unhandled_input(event: InputEvent) -> void:
	# On a bench the cross goes through the lights.
	if event.is_action_pressed(&"remind") and Pause.can_open() and Landscape.running() == null:
		remind()


func _write(words: String, meaning: String, seconds: float) -> void:
	_words.text = words
	_meaning.text = meaning
	_meaning.visible = meaning != ""
	_spoken_until = _clock + seconds


func _process(delta: float) -> void:
	var now: int = Time.get_ticks_msec()
	_clock += delta
	_next_lesson()
	_fade(_offer, Engine.get_process_frames() - _offered_at <= 2 and _is_looked_at(), delta)
	_fade(_spoken, _clock < _spoken_until, delta)
	if now < _hint_until and not _all_hints.is_empty() and learned.filter(_all_hints).is_empty():
		end_hints()
	_fade(_hint, now < _hint_until, delta)
	# At once: time nearly stands while one chooses, a fade would take for ever.
	_hint.visible = _hint.visible and not _strap.is_shown()
	_fade(_reminder, now < _remind_until, delta)
	var view: Vector2 = get_viewport().get_visible_rect().size
	_put(_hint, Vector2(view.x * 0.5, view.y - 58.0))
	# Between the two lies the line of the skills, see Ink.MEASURE.
	var foot: float = view.y - (Ink.MEASURE - 46.0 if _hint.visible else 24.0)
	if _held.visible:
		_put(_held, Vector2(view.x * 0.5, foot - _held.size.y * 0.5))
		# Whoever calls something out meanwhile is read above it.
		foot = _held.position.y + 40.0
	_put(_spoken, Vector2(view.x * 0.5, foot - _spoken.size.y * 0.5))
	_put(_reminder, Vector2(60.0 + _reminder.size.x * 0.5, 50.0 + _reminder.size.y * 0.5))
	if _offer.visible:
		_put(_offer, _offer_spot(view))


## Things that nobody looks at stay silent; what has no place is always meant.
func _is_looked_at() -> bool:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if _place == Vector3.INF or camera == null:
		return true
	if camera.is_position_behind(_place):
		return false
	var wide: float = get_viewport().get_visible_rect().size.x
	return absf(camera.unproject_position(_place).x / wide - 0.5) < looked_at


## Above the thing itself if it can be seen, else in the lower middle.
func _offer_spot(view: Vector2) -> Vector2:
	var usual := Vector2(view.x * 0.5, view.y * 0.72)
	var camera: Camera3D = get_viewport().get_camera_3d()
	if _place == Vector3.INF or camera == null:
		return usual
	var head: Vector3 = _place + Vector3.UP * offer_above
	if camera.is_position_behind(head):
		return usual
	var spot: Vector2 = camera.unproject_position(head)
	return spot.clamp(Vector2(edge * 1.4, edge), view - Vector2(edge * 1.4, edge * 1.9))


func _put(panel: Control, middle: Vector2) -> void:
	panel.size = Vector2.ZERO
	# Large letters and many buttons: rather smaller than over the edge.
	var fits: float = minf(1.0, (get_viewport().get_visible_rect().size.x - 40.0) / maxf(panel.size.x, 1.0))
	panel.scale = Vector2(fits, fits)
	panel.position = (middle - panel.size * fits * 0.5).round()


func _fade(panel: Control, wanted: bool, delta: float) -> void:
	panel.modulate.a = move_toward(panel.modulate.a, 1.0 if wanted else 0.0, delta / fade_seconds)
	panel.visible = panel.modulate.a > 0.0


func _panel() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override(&"panel", StyleBoxEmpty.new())
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.modulate.a = 0.0
	panel.visible = false
	return panel


func _fill(panel: PanelContainer, rows: Array, gap: int) -> void:
	add_child(panel)
	panel.add_child(Ink.shade(breath))
	var margin := MarginContainer.new()
	for side: StringName in [&"margin_left", &"margin_right"]:
		margin.add_theme_constant_override(side, 72)
	for side: StringName in [&"margin_top", &"margin_bottom"]:
		margin.add_theme_constant_override(side, 46)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(margin)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override(&"separation", gap)
	margin.add_child(column)
	for row: Control in rows:
		column.add_child(row)
