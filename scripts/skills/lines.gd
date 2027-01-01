class_name Lines
extends RefCounted
## Short remarks of the teachers, from the files in FILES. Swiss German is
## shown first; all lines are drafts until the user has reviewed them.

const FILES: Array[String] = ["res://data/skill_lines.json", "res://data/rest_lines.json",
		"res://data/fight_lines.json", "res://data/hunt_lines.json", "res://data/music_lines.json", "res://data/craft_lines.json", "res://data/hands_lines.json", "res://data/vehicle_lines.json"]

static var _lines: Dictionary = {}


## One line of a group ("fish_lost_1", "fish_lost_2" ... belong to "fish_lost").
static func say(group: String, seconds: float = 3.4, drunk: float = 0.0) -> void:
	_read()
	var choice: Array = _lines.get(group, [])
	if choice.is_empty():
		push_warning("no line for " + group)
		return
	_show(choice[randi() % choice.size()], seconds, drunk)


## A line of the group that is not in `said` yet, and writes it down there.
## Returns its id, "" when everything has been said.
static func say_new(group: String, said: Array[String], seconds: float = 3.4) -> String:
	_read()
	for line: Dictionary in _lines.get(group, []):
		if not said.has(str(line.id)):
			said.append(str(line.id))
			_show(line, seconds, 0.0)
			return line.id
	return ""


## One line of a group, said to the player: it waits until a button is pressed.
static func tell(group: String) -> void:
	_read()
	var choice: Array = _lines.get(group, [])
	if not choice.is_empty():
		Prompt.read_line(choice.pick_random())


## All lines of a group in their order; each waits for a button.
static func tell_all(group: String) -> void:
	_read()
	for line: Dictionary in _lines.get(group, []):
		Prompt.read_line(line)


## One certain line of a teacher.
static func say_id(id: String, seconds: float = 3.4) -> void:
	_read()
	for group: String in _lines:
		for line: Dictionary in _lines[group]:
			if line.id == id:
				Prompt.teach(line, seconds)


## A line of a teacher while the hands are busy, see Prompt.teach().
static func teach(group: String, seconds: float = 3.4) -> void:
	_read()
	Prompt.teach((_lines[group] as Array).pick_random(), seconds)


## All lines of a group in the order of the file.
static func of(group: String) -> Array:
	_read()
	return _lines.get(group, [])


## The ids of a group in the order of the file.
static func ids(group: String) -> Array[String]:
	_read()
	var found: Array[String] = []
	for line: Dictionary in _lines.get(group, []):
		found.append(str(line.id))
	return found


static func _read() -> void:
	if _lines.is_empty():
		for file: String in FILES:
			for line: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(file)):
				var key: String = str(line.id).rsplit("_", true, 1)[0]
				if not _lines.has(key):
					_lines[key] = []
				(_lines[key] as Array).append(line)


static func _show(line: Dictionary, seconds: float, drunk: float) -> void:
	Prompt.say(line, seconds, Influence.slur(line.gsw, drunk))
