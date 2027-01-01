class_name Reading
extends Node
## Time to read: which button goes on, and texts that wait for it. Part of Prompt.
##
## The first press writes the whole line out, the second goes on. While words
## wait, their buttons belong to them and do nothing else: whoever wants
## `interact`, `use` or `jump` asks takes() first (Gear.listens(), Skill and
## Talking.has_button() already do).
##
## In a talk all of BUTTONS count, also for what somebody says to the player who
## stands there and listens. In all other cases only `interact` goes on: what one
## sees or notices must never swallow a blow or a jump, and whoever rides, flies or
## works needs their buttons.

## Further away than this from where something was said, one does other things, metres.
const ON_THE_SPOT: float = 1.5
## So many things that one notices stand below one another, the oldest goes.
const MOST_ROWS: int = 3

## So long somebody needs who reads slowly, seconds and more per letter.
const SHORTEST: float = 4.0
const PER_LETTER: float = 0.13

const BUTTONS: Array[StringName] = [&"interact", &"use", &"jump", &"ui_accept"]

static var _open: bool = false
static var _few: bool = false
static var _talk: Talking
## Until so far reading holds the time of day, seconds.
static var _reads_for: float = 0.0
## The press that closed the last words counts for nothing else, until it is let go.
static var _last: StringName = &""
static var _closed_at: int = -10
static var _listened_at: int = -10

## The first one is shown: words, meaning, said = somebody says it to the player.
var _waiting: Array[Dictionary] = []
var _opened_at := Vector3.INF
var _words: HeldWords


func _init(words: HeldWords) -> void:
	_words = words
	# Before the talk and before everybody who wants the same button.
	process_priority = -30


## Does this button belong to words now?
static func takes(button: StringName) -> bool:
	if _last == button and (Engine.get_physics_frames() - _closed_at <= 2 or Input.is_action_pressed(button)):
		return true
	return (_in_talk() or _open) and _counts(button)


## Has the player pressed to go on? Asked in every frame while words wait: after a
## pause the press that closed the menu is not meant.
static func pressed() -> bool:
	var now: int = Engine.get_process_frames()
	var listened: bool = now - _listened_at <= 1
	_listened_at = now
	if not listened:
		return false
	for button: StringName in BUTTONS:
		if _counts(button) and Input.is_action_just_pressed(button) and _is_meant(button):
			_last = button if button != &"ui_accept" else &"jump"
			_closed_at = Engine.get_physics_frames()
			return true
	return false


static func talk_begins(talk: Talking) -> void:
	_talk = talk


static func talk_ends() -> void:
	_talk = null


static func _in_talk() -> bool:
	return is_instance_valid(_talk) and _talk.who != null


## Whoever reads calmly loses nothing of the day or the night. A line that one
## saw and leaves standing holds the time no longer than it takes to read it.
static func holds_time() -> bool:
	return _in_talk() or _open and (not _few or _reads_for > 0.0)


static func _counts(button: StringName) -> bool:
	return button in BUTTONS and (_in_talk() or not _few or button == &"interact")


## A click over a free pointer is none.
static func _is_meant(button: StringName) -> bool:
	return button != &"use" or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or Device.kind == Device.Kind.PAD or DisplayServer.get_name() == "headless"


## Something to read, after everything that waits already. What one sees joins
## the lines that stand there: nothing new hides behind something old.
func add(words: String, meaning: String = "", said: bool = false) -> void:
	var last: Dictionary = _waiting.back() if not _waiting.is_empty() else {}
	if said or last.is_empty() or last.said:
		_waiting.append({words = words, meaning = meaning, said = said})
		return
	var rows: PackedStringArray = str(last.words).split("\n")
	rows.append_array(words.split("\n"))
	last.words = "\n".join(rows.slice(maxi(rows.size() - MOST_ROWS, 0)))
	if _open and _waiting.size() == 1:
		_words.hold(last.words, "", true, str(last.words).length() - words.length())
		_reads_for = maxf(_reads_for, 0.0) + _time_for(words)


func _time_for(words: String) -> float:
	return SHORTEST + PER_LETTER * words.length()


func is_empty() -> bool:
	return _waiting.is_empty()


func is_writing() -> bool:
	return _open and not _words.is_written()


func forget() -> void:
	_waiting.clear()
	if _open:
		_words.let_go()
	_open = false


func _process(delta: float) -> void:
	if _last != &"" and Engine.get_physics_frames() - _closed_at > 2 and not Input.is_action_pressed(_last):
		_last = &""
	# A talk first; the text comes back after it.
	if _in_talk():
		_open = false
		return
	if _waiting.is_empty():
		return
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if not _open:
		_open = true
		_opened_at = player.global_position if player != null else Vector3.INF
		_words.hold(_waiting[0].words, _waiting[0].meaning)
		_reads_for = _time_for(_waiting[0].words)
	_reads_for -= delta
	_few = not _waiting[0].said or player != null and _has_full_hands(player)
	if pressed():
		if not _words.is_written():
			_words.write_out()
			return
		_waiting.pop_front()
		_open = false
		if _waiting.is_empty():
			_words.let_go()


func _has_full_hands(player: Player) -> bool:
	return player.other_way != null or player.skill != null or player.moves.busy() or not player.is_on_floor() \
			or player.global_position.distance_to(_opened_at) > ON_THE_SPOT
