class_name TalkLines
extends RefCounted
## All lines people say when they are spoken to, from data/talk/ and packages, and the choice
## of one that fits. The closer a line fits, the more likely it is; what somebody
## in the place has said lately waits, and nobody says the same thing twice as
## long as there is anything else.
##
## A file is {"when": {...}, "lines": [...]}: its conditions hold for all its lines.
## "last": true = only where nothing else fits at all. Fields and conditions: docs/TALK.md.

const FOLDER: String = "res://data/talk/"
const NOT_LINES: Array[String] = ["spots.json"]
## What outweighs everything else, the worst first. Such people say one thing and go.
const GRAVE: Array[String] = ["death_now", "death_later", "hit"]
## Points for a condition that fits.
const POINTS: Dictionary = {place = 2.0, spot = 5.0, trade = 4.0, age = 3.0, weather = 3.0, season = 1.5, hour = 2.0, woman = 1.0, year = 0.0, deed = 30.0, fact = 9.0, not_fact = 0.0}
## So many lines are kept in mind as "said lately".
const REMEMBERS: int = 45

static var _all: Array[Dictionary] = []
static var _lately: Array[String] = []


static func all() -> Array[Dictionary]:
	if _all.is_empty():
		for file: String in ResourceLoader.list_directory(FOLDER):
			if not file.ends_with(".json") or NOT_LINES.has(file):
				continue
			var data: Dictionary = (load(FOLDER + file) as JSON).data
			_add(data, "")
		for file: Dictionary in Packages.talk():
			_add(file, str(file.package) + "/")
	return _all


## The name of a package stands in front of its ids, so two never collide.
static func _add(data: Dictionary, prefix: String) -> void:
	for line: Dictionary in data.lines:
		var whole: Dictionary = line.duplicate(true)
		whole.id = prefix + str(line.id)
		for part: Dictionary in whole.get("then", []) + (whole.get("answers", []) as Array).map(func(answer: Dictionary) -> Dictionary: return answer.reply):
			part.id = prefix + str(part.id)
			if prefix != "":
				part.erase("audio")
		# Never load a file that a package names.
		if prefix != "":
			whole.erase("audio")
		whole.when = (data.when as Dictionary).merged(line.get("when", {}), true)
		for key: String in ["fact", "not_fact"]:
			if whole.when.has(key):
				whole.when[key] = _asks(whole.when[key]).map(func(fact: Variant) -> String: return prefix + str(fact))
		whole.last = data.get("last", false)
		_all.append(whole)


## kind: "say", "bye", "ouch" or "cry". {} when nothing fits.
static func pick(kind: String, moment: Dictionary, said: Array[String]) -> Dictionary:
	var grave: String = grave_of(moment)
	var fitting: Array[Dictionary] = []
	for line: Dictionary in all():
		if line.get("kind", "say") == kind and fits(line, moment, grave):
			fitting.append(line)
	var better: Array[Dictionary] = fitting.filter(func(line: Dictionary) -> bool: return not line.last)
	if not better.is_empty():
		fitting = better
	if fitting.is_empty():
		return {}
	# First what is new to everybody, then what this one has not said, then anything but the last.
	for old: Array[String] in [_joined(said, _lately), said, _last(said)]:
		var new: Array[Dictionary] = fitting.filter(func(line: Dictionary) -> bool: return not old.has(line.id))
		if not new.is_empty():
			return _any(new)
	return _any(fitting)


static func remember(line: Dictionary, said: Array[String]) -> void:
	said.append(line.id)
	_lately.erase(line.id)
	_lately.append(line.id)
	if _lately.size() > REMEMBERS:
		_lately.pop_front()


static func grave_of(moment: Dictionary) -> String:
	for what: String in GRAVE:
		if (moment.deed as Array).has(what):
			return what
	return ""


static func fits(line: Dictionary, moment: Dictionary, grave: String = "") -> bool:
	var when: Dictionary = line.when
	if grave != "" and not _asks(when.get("deed", [])).has(grave):
		return false
	if line.has("answers") and not moment.free:
		return false
	for key: String in when:
		match key:
			"year":
				if moment.year < when.year[0] or moment.year > when.year[1]:
					return false
			"hour":
				var from: float = when.hour[0]
				var to: float = when.hour[1]
				var in_it: bool = moment.hour >= from and moment.hour < to if from < to else moment.hour >= from or moment.hour < to
				if not in_it:
					return false
			"not_fact":
				if _asks(when.not_fact).any(func(one: Variant) -> bool: return (moment.get("fact", []) as Array).has(one)):
					return false
			"woman":
				if moment.woman != when.woman:
					return false
			_:
				var here: Array = _asks(moment.get(key, []))
				if not _asks(when[key]).any(func(one: Variant) -> bool: return here.has(one)):
					return false
	return true


static func _any(from: Array[Dictionary]) -> Dictionary:
	var weights: Array[float] = []
	var sum: float = 0.0
	for line: Dictionary in from:
		var points: float = 1.0
		for key: String in line.when:
			# To have been spoken to before is nothing remarkable.
			points += 6.0 if key == "deed" and _asks(line.when.deed) == ["again"] else float(POINTS.get(key, 0.0))
		weights.append(points * points)
		sum += weights[-1]
	var left: float = randf() * sum
	for i: int in from.size():
		left -= weights[i]
		if left <= 0.0:
			return from[i]
	return from[-1]


static func _asks(what: Variant) -> Array:
	return what if what is Array else [what]


static func _joined(a: Array[String], b: Array[String]) -> Array[String]:
	var both: Array[String] = a.duplicate()
	both.append_array(b)
	return both


static func _last(said: Array[String]) -> Array[String]:
	return said.slice(-1)
