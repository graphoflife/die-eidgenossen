class_name Talking
extends Node
## Talking to people. Part of the player, so it works in every place: whoever is
## near and looked at can be spoken to with the button for using things. They turn
## to the player, say something that fits and wait with every line until a button is
## pressed (see Reading), say goodbye and return to what they did. Everything they say comes from
## data/talk/, see docs/TALK.md.

signal began(who: Talker)
signal said(line: Dictionary, who: Talker)
signal answered(sign: StringName, line: Dictionary, who: Talker)
signal ended(who: Talker)

@export var enabled: bool = true
## From so far away somebody can be spoken to, metres; from the saddle a bit further.
@export var reach: float = 2.7
@export var rider_reach: float = 3.8
## They must stand within this angle of where one looks, degrees.
@export var looked_at: float = 32.0
## Whoever goes further away than this has ended the talk.
@export var leaves: float = 4.6
## So many things are said before the goodbye.
@export var topics: int = 3
## So long after a goodbye the same person cannot be spoken to by mistake, seconds.
@export var rests: float = 0.5
@export_group("Running into people")
@export var bump_distance: float = 0.62
@export var bump_speed: float = 1.7
@export var bump_pause: float = 3.0
@export_group("Voice")
@export var voice_db: float = -5.0

static var _button_at: int = -10

## Pictures between two looks through the whole crowd, and how far such a look goes, metres.
const CROWD_EVERY: int = 12
const CROWD_REACH: float = 9.0

var who: Talker
var line: Dictionary = {}
var signs := HandSigns.new()

## What still belongs to the present line.
var _more: Array = []
var _count: int = 0
var _closing: bool = false
## They speak of their errand, see Talker.errand; and the answer they got.
var _on_errand: bool = false
var _errand_answer: int = -1
var _near: Array[Talker] = []
var _crowd_from := Vector3.INF
var _until_crowd: int = 0
var _answers: AnswerRow
var _rooted: bool = false
var _since_bump: float = 10.0
var _since_talk: float = 10.0
var _last_one: Talker
var _voice := AudioStreamPlayer3D.new()

## The picture of a talk: over the shoulder, the other one's face free. Degrees
## the view swings aside, metres behind and beside the player.
@export var view_turn: float = 20.0
@export var view_pitch: float = -0.035
@export var view_distance: float = 1.2
@export var view_aside: float = 0.5
## Degrees taken from the field of view.
@export var view_narrow: float = 15.0

var _camera: CameraHelp

@onready var _player: Player = get_parent()


## Somebody is looked at or spoken to, or something waits to be read: the button belongs to them, not to things.
static func has_button() -> bool:
	return Engine.get_process_frames() - _button_at <= 1 or Reading.takes(&"interact")


func _ready() -> void:
	# Before everything else that wants the same button.
	process_priority = -20
	Deeds.forget()
	signs.figure = _player.get_node(^"Body")
	add_child(signs)
	Sounds.make_buses()
	_voice.unit_size = 4.0
	_voice.max_distance = 30.0
	_voice.bus = Sounds.NEAR
	add_child(_voice)
	_camera = CameraHelp.new(_player)
	add_child(_camera)
	Deeds.events.happened.connect(_on_happened)
	# Nobody talks on while the other one is hit.
	_watch_player.call_deferred()


func _watch_player() -> void:
	_player.life.struck.connect(func(_hit: Hit) -> void: stop())


func _exit_tree() -> void:
	stop()


func _process(delta: float) -> void:
	Deeds.now += delta
	_since_bump += delta
	_since_talk += delta
	signs.towards = who.mouth() if who != null else Vector3.INF
	signs.turn_head(delta)
	_look_for_bumps()
	if who != null:
		_show_both()
		_go_on()
	elif not Reading.takes(&"interact") and _may_talk():
		var one: Talker = nearest()
		if one != null and not (one == _last_one and _since_talk < rests):
			_button_at = Engine.get_process_frames()
			Prompt.offer("Talk", &"interact", one.mouth() - Vector3.UP * 0.85)
			if Input.is_action_just_pressed(&"interact"):
				begin(one)


## Whoever rides, sits or carries has a view of their own.
func _show_both() -> void:
	if _player.other_way != null or _player.skill != null:
		_camera.let_go()
		return
	var to: Vector3 = who.figure.global_position - _player.global_position
	_camera.look(atan2(-to.x, -to.z) + deg_to_rad(view_turn), view_pitch, view_distance, view_aside, view_narrow)


# --- Who ----------------------------------------------------------------------

## Are hands and button free for a talk?
func _may_talk() -> bool:
	if not enabled or not _player.is_physics_processing() or _player.moves.busy() or Landscape.running() != null:
		return false
	if _player.other_way != null and not _player.other_way is Riding:
		return false
	for thing: Carried in _player.hands.things:
		if thing is Tray:
			return false
	return _player.skill == null or _player.skill is Resting or not _wants_button(_player.skill)


func _wants_button(skill: Skill) -> bool:
	return skill.hints().any(func(pair: Array) -> bool: return pair[0] is StringName and pair[0] == &"interact" or pair[0] is Array and (pair[0] as Array).has(&"interact"))


## Who is not far away. The whole crowd is only gone through now and then.
func _around() -> Array[Talker]:
	var here: Vector3 = _player.global_position
	_until_crowd -= 1
	if _until_crowd < 0 or here.distance_squared_to(_crowd_from) > 1.0:
		_until_crowd = CROWD_EVERY
		_crowd_from = here
		_near.clear()
		for one: Talker in get_tree().get_nodes_in_group(Talker.GROUP):
			if one.figure.global_position.distance_squared_to(here) < CROWD_REACH * CROWD_REACH:
				_near.append(one)
	_near = _near.filter(func(one: Variant) -> bool: return is_instance_valid(one) and one.is_inside_tree())
	return _near


## The one who is looked at, null = nobody.
func nearest() -> Talker:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return null
	var ahead := Vector2(-camera.global_basis.z.x, -camera.global_basis.z.z).normalized()
	var far: float = rider_reach if _player.other_way != null else reach
	var best: Talker = null
	var least: float = INF
	for one: Talker in _around():
		var to: Vector3 = one.figure.global_position - _player.global_position
		var away: float = Vector2(to.x, to.z).length()
		if away > far or absf(to.y) > 2.2 or not one.can_talk():
			continue
		var seen: Vector3 = one.figure.global_position - camera.global_position
		var aside: float = absf(ahead.angle_to(Vector2(seen.x, seen.z)))
		if aside > deg_to_rad(looked_at):
			continue
		var cost: float = away + aside * 3.0
		if cost < least:
			least = cost
			best = one
	return best


# --- The talk -------------------------------------------------------------------

func begin(one: Talker) -> void:
	stop()
	who = one
	Reading.talk_begins(self)
	_count = 0
	_more = []
	_closing = false
	_errand_answer = -1
	# Whoever was hit just now has other words first.
	_on_errand = not one.errand.is_empty() and TalkLines.grave_of(TalkMoment.of(_player, one)) == ""
	if _on_errand:
		_more = one.errand.duplicate()
	one.begin(_player)
	began.emit(one)
	_next()


## Ends at once; they go back to their own things.
func stop() -> void:
	if who == null:
		return
	var one: Talker = who
	who = null
	_last_one = one
	_since_talk = 0.0
	Reading.talk_ends()
	Prompt.let_go()
	_camera.let_go()
	_close_answers()
	_voice.stop()
	if is_instance_valid(one):
		one.end()
	ended.emit(one)


func _go_on() -> void:
	if not is_instance_valid(who) or not who.can_talk() or who.figure.global_position.distance_to(_player.global_position) > leaves or not _may_talk():
		stop()
		return
	_button_at = Engine.get_process_frames()
	who.voice = 1.0 if _voice.playing and not Prompt.is_written() else 0.0
	_voice.global_position = who.mouth()
	if _answers != null:
		return
	var goes_on: bool = Reading.pressed()
	if not Prompt.is_written():
		if goes_on:
			Prompt.write_out()
	elif line.has("answers"):
		_ask()
	elif goes_on:
		if _closing:
			_part()
		else:
			_next()


## Everything is said. An errand counts only when it was heard to the end.
func _part() -> void:
	var one: Talker = who
	var told: bool = _on_errand
	stop()
	if told:
		one.finish_errand(_errand_answer)


## The next thing they say: the rest of the present line, something new, or goodbye.
func _next() -> void:
	var moment: Dictionary = TalkMoment.of(_player, who)
	if not _more.is_empty():
		_say(_more.pop_front())
		_closing = _on_errand and _more.is_empty() and not line.has("answers")
		return
	var grave: bool = TalkLines.grave_of(moment) != ""
	if _count >= topics:
		_say(TalkLines.pick("bye", moment, who.said))
		_closing = true
		return
	var next: Dictionary = TalkLines.pick("say", moment, who.said)
	_more = (next.get("then", []) as Array).duplicate()
	_say(next)
	# Whoever is afraid or angry does not chat.
	_closing = grave and _more.is_empty()


func _say(what: Dictionary) -> void:
	if what.is_empty():
		push_warning("nobody wrote a line for this moment")
		stop()
		return
	line = what.duplicate()
	_count += 1
	if what.has("id"):
		TalkLines.remember(what, who.said)
	who.feel(StringName(what.get("feeling", "")))
	_speak(who)
	Prompt.hold(what, not line.has("answers"))
	said.emit(line, who)


## No words, only their own tone. A recording takes its place as soon as there is one.
func _speak(one: Talker) -> void:
	var spoken: Variant = line.get("audio")
	_voice.stream = load(str(spoken)) as AudioStream if spoken != null else Sounds.pick(&"speech_woman" if one.woman or one.age == &"child" else &"speech_man")
	_voice.pitch_scale = one.pitch if spoken == null else 1.0
	_voice.volume_db = voice_db
	_voice.global_position = one.mouth()
	_voice.play()


# --- Answers ----------------------------------------------------------------------

func _ask() -> void:
	var words: Array[String] = []
	for answer: Dictionary in line.answers:
		words.append(Words.of({text = answer.en, text_de = answer.de}, "text"))
	_answers = AnswerRow.new(words)
	_answers.chosen.connect(_on_chosen)
	add_child(_answers)
	if _player.skill == null and _player.other_way == null and not _player.rooted:
		_player.rooted = true
		_rooted = true


func _on_chosen(which: int) -> void:
	var answer: Dictionary = line.answers[which]
	var asked: Dictionary = line
	_close_answers()
	signs.play(StringName(answer.sign))
	answered.emit(StringName(answer.sign), asked, who)
	_errand_answer = which
	_say(answer.reply)
	_closing = _on_errand


func _close_answers() -> void:
	if _answers != null and is_instance_valid(_answers):
		_answers.queue_free()
	_answers = null
	if _rooted:
		_player.rooted = false
		_rooted = false


# --- What happens around -------------------------------------------------------------

## People have no bodies that stop one, but they mind.
func _look_for_bumps() -> void:
	var speed: float = Vector2(_player.velocity.x, _player.velocity.z).length()
	if speed < bump_speed or _since_bump < bump_pause or who != null or not _player.is_physics_processing():
		return
	for one: Talker in get_tree().get_nodes_in_group(Talker.GROUP):
		var to: Vector3 = one.figure.global_position - _player.global_position
		if absf(to.y) < 1.2 and Vector2(to.x, to.z).length() < bump_distance and one.can_talk():
			_since_bump = 0.0
			Deeds.bumped(one)
			call_out("ouch", one)
			return


## Somebody says a word without being spoken to.
func call_out(kind: String, one: Talker) -> void:
	var what: Dictionary = TalkLines.pick(kind, TalkMoment.of(_player, one), one.said)
	if what.is_empty() or who != null:
		return
	line = what
	TalkLines.remember(what, one.said)
	one.feel(StringName(what.get("feeling", "")), 1.0, 2.5)
	_speak(one)
	Prompt.say(what, 2.4)
	said.emit(what, one)


## After a death all who saw it are afraid, and the nearest one calls out.
func _on_happened(what: StringName, at: Vector3, seen: Array[Talker]) -> void:
	if not is_inside_tree():
		return
	stop()
	if what != &"death":
		return
	var nearest_one: Talker = null
	for one: Talker in seen:
		one.feel(&"afraid", 1.0, Deeds.SHOCK)
		if nearest_one == null or one.figure.global_position.distance_to(at) < nearest_one.figure.global_position.distance_to(at):
			nearest_one = one
	if nearest_one != null:
		call_out("cry", nearest_one)
