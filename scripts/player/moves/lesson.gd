class_name Lesson
extends Node
## A teacher's short words while somebody tries a new way to move. The lines
## come from data/move_lines.json, in order; each waits until the learner has
## done what `until` names, or until `seconds` have passed.

const FILE: String = "res://data/move_lines.json"
const PAUSE: float = 1.1

static var _known: Dictionary = {}

var _lines: Array[Dictionary] = []
var _now: int = -1
var _left: float = 0.4
var _shown: float = 0.0


## All lines of a topic in their order, for the help.
static func of(topic: String) -> Array:
	return (JSON.parse_string(FileAccess.get_file_as_string(FILE)) as Array).filter(func(line: Dictionary) -> bool: return str(line.id).begins_with(topic + "_lesson_"))


## topic: beginning of the ids. Nobody hears the same lesson twice in a run,
## except what they have not managed yet.
static func start(way: OtherWay, topic: String) -> void:
	var lesson := Lesson.new()
	var all: Array = []
	for line: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(FILE)):
		if str(line.id).begins_with(topic + "_lesson_") and not _known.has(line.id):
			lesson._lines.append(line)
		if str(line.id).begins_with(topic + "_lesson_") and line.get("keys"):
			all.append_array(line.keys)
	# The pause menu shows them all.
	way.set_meta(&"hints", all)
	way.add_child(lesson)
	way.did.connect(lesson._on_did)


## One of the remarks "topic_what_1", "topic_what_2" ...
static func remark(group: String, seconds: float = 3.0) -> void:
	var choice: Array[Dictionary] = []
	for line: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(FILE)):
		if str(line.id).rsplit("_", true, 1)[0] == group:
			choice.append(line)
	if not choice.is_empty():
		_show(choice.pick_random(), seconds)


## The actions stand in `keys` of the line: [[["move_left", "move_right"], "reins"], ...].
static func _show(line: Dictionary, seconds: float, teaches: bool = false) -> void:
	if teaches:
		Prompt.teach(line, seconds)
	else:
		Prompt.say(line, seconds)
	if line.get("keys"):
		Prompt.hints(line.keys, seconds)


func _process(delta: float) -> void:
	_left -= delta
	_shown += delta
	if _left > 0.0:
		return
	_now += 1
	if _now >= _lines.size():
		queue_free()
		return
	var line: Dictionary = _lines[_now]
	_left = maxf(float(line.get("seconds", 8.0)), Prompt.reading_time(line))
	_shown = 0.0
	_show(line, _left, true)


func _on_did(what: StringName) -> void:
	if _now < 0 or _now >= _lines.size() or str(_lines[_now].get("until", "")) != String(what):
		return
	_known[_lines[_now].id] = true
	# Whoever is quick still has time to read.
	_left = minf(_left, maxf(PAUSE, Prompt.reading_time(_lines[_now]) - _shown))
