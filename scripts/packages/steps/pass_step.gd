class_name PassStep
extends QuestStep
## "pass": time goes by while one may do what one likes.
##   seconds            so long it takes
##   hour               the day runs on to this hour meanwhile; if it is just past, nothing runs
##   words, words_de    what one notices at the end, may be left out
##   done               where it goes on

## Further back than this the hour is not "to come" but "just past", hours.
const JUST_PAST: float = 8.0

var _from: float
var _hours: float = 0.0
var _time: float = 0.0


static func targets(what: Dictionary) -> Array[String]:
	return [what.done]


static func check(what: Dictionary, quest: Dictionary, c: PackageCheck) -> void:
	c.only(what, COMMON + (["seconds", "hour", "words", "words_de", "done"] as Array[String]))
	c.number(what, "seconds", 0.5, 600.0)
	c.number(what, "hour", 0.0, 24.0, false)
	check_said(what, c)
	QuestFile.check_way(what, "done", quest, c)


func _ready() -> void:
	_from = DayClock.hours
	if step.has("hour"):
		_hours = fposmod(float(step.hour) - _from, 24.0)
		if _hours > 24.0 - JUST_PAST:
			_hours = 0.0
			_time = step.seconds


func _process(delta: float) -> void:
	_time += delta
	var share: float = clampf(_time / float(step.seconds), 0.0, 1.0)
	if _hours > 0.0:
		DayClock.set_hours(_from + _hours * smoothstep(0.0, 1.0, share))
	if share >= 1.0:
		set_process(false)
		say_words()
		over.emit(step.done)
