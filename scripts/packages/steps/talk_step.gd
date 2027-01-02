class_name TalkStep
extends QuestStep
## "talk": somebody of the cast has something to say when they are spoken to.
##   to       who, from the cast
##   lines    what they say, one at each press; the last may have up to three
##            `answers`, each a sign with a `reply` and `goes`, where it leads
##   done     where it goes on, if there are no answers
##   unless   a fact or a list: once one is known they no longer speak of it
##   dead     where it goes on when they are dead: the player can hit everybody
## Whoever walks away in the middle hears it from the beginning later.

var _talker: Talker
var _asked: bool = false


static func targets(what: Dictionary) -> Array[String]:
	var found: Array[String] = [what.dead]
	for answer: Dictionary in what.lines.back().get("answers", []):
		found.append(answer.goes)
	if what.has("done"):
		found.append(what.done)
	return found


static func check(what: Dictionary, quest: Dictionary, c: PackageCheck) -> void:
	c.only(what, COMMON + (["to", "lines", "done", "dead", "unless"] as Array[String]))
	c.one_of(what, "to", QuestFile.names(quest, "cast"))
	QuestFile.check_way(what, "dead", quest, c)
	check_unless(what, quest, c)
	var ids: Dictionary = {}
	var lines: Array = c.list(what, "lines", 1, 12)
	var asks: bool = false
	for i: int in lines.size():
		if not lines[i] is Dictionary:
			c.say("each line must be an object { ... }")
			continue
		var line: Dictionary = lines[i]
		TalkFile.check_words(line, TalkFile.WORDS + (["answers"] as Array[String]), ids, c)
		if not line.has("answers"):
			continue
		asks = true
		if i < lines.size() - 1:
			c.say("only the last line may have answers")
		for answer: Variant in c.list(line, "answers", 1, 3):
			if TalkFile.check_answer(answer, ["goes"] as Array[String], ids, c):
				QuestFile.check_way(answer, "goes", quest, c)
	if asks == what.has("done"):
		c.say("needs either \"done\" or answers that say where they go, not both")
	elif not asks:
		QuestFile.check_way(what, "done", quest, c)


func _ready() -> void:
	if run.cast.has(step.to):
		_talker = run.cast[step.to].talker()
		show_mark(func() -> Vector3: return _talker.mouth() + Vector3.UP * 0.5)


func _process(_delta: float) -> void:
	if _talker == null or _talker.is_dead():
		set_process(false)
		run.lose(step.to)
		in_vain = true
		over.emit(step.dead)
	elif is_off():
		set_process(false)
		_let_go()
	elif not _asked and _talker.errand.is_empty():
		# Another thread may want something from the same person: one after the other.
		_asked = true
		_talker.errand.assign(step.lines)
		_talker.errand_done.connect(_on_told)


## answer: which one was given, -1 = there was none to give.
func _on_told(answer: int) -> void:
	set_process(false)
	over.emit(step.done if answer < 0 else step.lines.back().answers[answer].goes)


func _exit_tree() -> void:
	_let_go()


func _let_go() -> void:
	if _asked and is_instance_valid(_talker):
		_talker.errand.clear()
		_talker.errand_done.disconnect(_on_told)
	_asked = false
