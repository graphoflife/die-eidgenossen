class_name BarStep
extends QuestStep
## "bar": people of the cast step into the player's way, and do not like it. How they
## behave: FigureWill.stop(). Where they stand before and after is in the cast.
##   who      names of the cast and what each has in the hand: {"miller": "cudgel"}
##   at       the point they guard
##   near     so close to it the player is stopped, metres, 12 if left out
##   lines    what they say, one after the other while they stand there
##   last     what one of them says when it is over without blood; may be left out
##   until    a fact: from then on they no longer try
##   done     where it goes on after `until`
##   gone     where it goes on when all have given up, left or fallen
## Whoever goes far away meets them again on coming back.

const TOOLS: Array[String] = ["fist", "cudgel", "spear", "axe", "dagger", "halberd", "sword"]
## They begin when they have come so close, metres, or after so long, seconds.
const CLOSE: float = 10.5
const COMING: float = 24.0
## Higher or lower than this nobody can be stopped: on top of a heap, metres.
const LEVEL: float = 3.0
const BETWEEN_LINES: float = 1.6

var _finished: Array[String] = []
var _watched: Array[FigureWill] = []
var _coming: float = 0.0
var _said: int = 0
var _quiet: float = 1.2


static func targets(what: Dictionary) -> Array[String]:
	return [what.done, what.gone]


static func check(what: Dictionary, quest: Dictionary, c: PackageCheck) -> void:
	c.only(what, COMMON + (["who", "at", "near", "lines", "last", "until", "done", "gone"] as Array[String]))
	var who: Dictionary = c.object(what, "who")
	for id: String in who:
		if not QuestFile.names(quest, "cast").has(id):
			c.say("\"%s\" in \"who\" is not in the cast" % id)
		c.one_of(who, id, TOOLS)
	c.one_of(what, "at", QuestFile.names(quest, "points"))
	c.number(what, "near", 3.0, 40.0, false)
	c.one_of(what, "until", QuestFile.facts(quest))
	var ids: Dictionary = {}
	var lines: Array = c.list(what, "lines", 0, 20) if what.has("lines") else []
	for line: Variant in lines + ([what.last] if what.has("last") else []):
		if line is Dictionary:
			TalkFile.check_words(line, TalkFile.WORDS, ids, c)
			if not who.has(line.get("speaker", "")):
				c.say("the speaker of \"%s\" must be one of \"who\"" % line.get("id", "?"))
		else:
			c.say("each line must be an object { ... }")
	QuestFile.check_way(what, "done", quest, c)
	QuestFile.check_way(what, "gone", quest, c)


func _process(delta: float) -> void:
	if run.facts.has(step.until):
		_be_over(step.done)
		return
	var left: Array[String] = _left()
	if left.is_empty():
		if step.has("last") and _lives(step.last.speaker):
			_say(step.last)
		_be_over(step.gone)
		return
	var against: Array = left.filter(func(id: String) -> bool: return _will(id).is_against())
	if not against.is_empty():
		_talk(delta, against)
	if against.size() < left.size() and _is_near():
		_coming += delta
		if _coming > COMING or left.all(func(id: String) -> bool: return _body(id).distance_to(run.player.global_position) < CLOSE):
			_coming = 0.0
			_stop(left)


## Whoever can still stand in the way.
func _left() -> Array[String]:
	var found: Array[String] = []
	for id: String in step.who:
		if run.cast.has(id) and not _finished.has(id) and not run.cast[id].talker().is_dead():
			found.append(id)
	return found


func _will(id: String) -> FigureWill:
	return run.cast[id].talker().figure.wake()


func _body(id: String) -> Vector3:
	return run.cast[id].talker().figure.blow.held().origin


func _is_near() -> bool:
	var to: Vector3 = run.player.global_position - ground(step.at)
	return absf(to.y) < LEVEL and Vector2(to.x, to.z).length() < float(step.get("near", 12.0)) and not run.player.life.is_down()


func _stop(who: Array[String]) -> void:
	var able: Array = who.filter(func(id: String) -> bool: return not run.cast[id].talker().is_down())
	var together: Array[FigureWill] = []
	together.assign(able.map(_will))
	for id: String in able:
		var will: FigureWill = _will(id)
		will.weapon = StringName(step.who[id])
		if not _watched.has(will):
			_watched.append(will)
			will.gave_up.connect(_finished.append.bind(id))
			will.content.connect(_finished.append.bind(id))
		if not will.is_against():
			will.stop(run.player, together)


## One line after the other; the lines of the dead are left out.
func _talk(delta: float, against: Array) -> void:
	_quiet -= delta
	if _quiet > 0.0:
		return
	while _said < step.get("lines", []).size():
		var line: Dictionary = step.lines[_said]
		_said += 1
		if against.has(line.speaker):
			_quiet = _say(line) + BETWEEN_LINES
			return


## Returns how long it stands, seconds.
func _say(line: Dictionary) -> float:
	var seconds: float = clampf(1.4 + 0.055 * str(line.gsw).length(), 2.4, 6.0)
	var one: Talker = run.cast[line.speaker].talker()
	one.feel(StringName(line.get("feeling", "worried")), 0.8, seconds)
	Prompt.say(line, seconds)
	SkillSounds.play(self, &"speech_woman" if one.woman else &"speech_man", _body(line.speaker) + Vector3.UP * 1.6, -3.0, one.pitch)
	return seconds


func _lives(id: String) -> bool:
	return run.cast.has(id) and not run.cast[id].talker().is_down()


func _be_over(to: String) -> void:
	set_process(false)
	for id: String in _left():
		var will: FigureWill = _will(id)
		if will.is_against():
			will.go_home()
	over.emit(to)
