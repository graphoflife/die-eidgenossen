class_name MusicTeacher
extends Node3D
## Somebody who plays and shows it: phrase by phrase the teacher plays, the
## player answers. A wrong note costs nothing. At the end both play the whole
## tune together, the teacher with a second voice that follows the player.

signal learned(tune: StringName)

enum State {REST, SPEAK, SHOW, LISTEN, TOGETHER}

@export var pause_before_showing: float = 0.7
## After so many wrong notes in a row, or so long without one, it is shown again.
@export var wrong_until_shown: int = 5
@export var patience: float = 7.0

## Tunes the player can already play.
static var known: Array[StringName] = []

var tune: Tune
var state: State = State.REST
var figure := Figure.new()
var voice: InstrumentVoice

var _hold: InstrumentHold
var _playing: Playing
var _phrase: int = 0
var _at: int = 0
var _time: float = 0.0
var _wrong: int = 0
var _then: State = State.SHOW


func _init(which: StringName, look: FigureLook) -> void:
	tune = Tune.named(which)
	figure.look = look
	figure.motion_seed = hash(which) % 1000


func _ready() -> void:
	add_child(figure)
	voice = InstrumentVoice.new(Instrument.named(tune.instrument))
	voice.position = Vector3(0, 1.5, -0.3)
	add_child(voice)
	_hold = InstrumentHold.make(tune.instrument)
	_hold.skill_figure = figure
	add_child(_hold)
	voice.began.connect(_hold.on_note)


## The player takes the instrument in hand and the lesson begins.
func teach(player: Player) -> void:
	_playing = Playing.new(tune.instrument)
	player.take_up(_playing)
	_playing.voice.began.connect(_on_note)
	_playing.voice.ended.connect(_on_note_end)
	_phrase = 0
	_say("teach_%s" % tune.id if tune.id not in known else "teach_again", State.SHOW)


## Goes on when the player has read it.
func _say(line: String, then: State) -> void:
	Prompt.reading.forget()
	Lines.tell(line)
	_then = then
	_go(State.SPEAK)


func _go(next: State) -> void:
	state = next
	_time = 0.0
	_at = 0
	_wrong = 0
	voice.quiet()
	if is_instance_valid(_playing):
		_playing.strip.phrase = [] if next == State.REST or next == State.SPEAK else tune.phrases[_phrase].notes
		_playing.strip.reached = 0
		_playing.strip.shown = -1


func _process(delta: float) -> void:
	_time += delta
	_hold.pose(delta, figure.motion, voice)
	if state == State.REST:
		return
	if not is_instance_valid(_playing) or _playing.is_queued_for_deletion():
		if state == State.SPEAK:
			Prompt.reading.forget()
		_go(State.REST)
		return
	match state:
		State.SPEAK:
			if Prompt.reading.is_empty():
				if _then == State.TOGETHER:
					_phrase = 0
				_go(_then)
		State.SHOW: _show()
		State.LISTEN:
			if _time > patience:
				_go(State.SHOW)


## Plays the phrase; the discs of the strip light up with it.
func _show() -> void:
	var phrase: Dictionary = tune.phrases[_phrase]
	var due: float = pause_before_showing
	for i: int in phrase.notes.size():
		if _at == i and _time >= due:
			voice.play(phrase.notes[i], 0.75)
			_playing.strip.shown = phrase.notes[i]
			_at = i + 1
		due += phrase.seconds[i]
		# A breath of space, so that equal notes stay apart.
		if _at == i + 1 and _time >= due - 0.07 and voice.note() >= 0 and (i + 1 == phrase.notes.size() or phrase.notes[i + 1] == phrase.notes[i]):
			voice.quiet()
	if _time > due + 0.2:
		_go(State.LISTEN)


func _on_note(note: int, loud: float) -> void:
	if state != State.LISTEN and state != State.TOGETHER:
		return
	_time = 0.0
	var phrase: Dictionary = tune.phrases[_phrase]
	if note != phrase.notes[_at]:
		_wrong += 1
		# Beginning anew is no mistake.
		if note == phrase.notes[0] and state == State.LISTEN:
			_at = 1
		elif _wrong >= wrong_until_shown and state == State.LISTEN:
			_go(State.SHOW)
			return
	else:
		_wrong = 0
		if state == State.TOGETHER:
			voice.play(phrase.second[_at], loud * 0.9)
		_at += 1
	_playing.strip.reached = _at
	if _at >= phrase.notes.size():
		_finish_phrase()


## Waits for the end of the last note.
func _finish_phrase() -> void:
	_at = 0
	_phrase += 1
	if _phrase < tune.phrases.size():
		if state == State.LISTEN:
			_go(State.SHOW)
		else:
			_playing.strip.phrase = tune.phrases[_phrase].notes
			_playing.strip.reached = 0
		return
	_phrase = 0
	if state == State.LISTEN:
		_say("teach_together", State.TOGETHER)
		return
	if tune.id not in known:
		known.append(tune.id)
	learned.emit(tune.id)
	# The last two notes sound out together.
	state = State.REST
	_playing.strip.phrase = []
	Lines.tell("teach_done")


func _on_note_end() -> void:
	if state != State.SHOW:
		voice.quiet()
