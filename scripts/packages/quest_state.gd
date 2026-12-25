class_name QuestState
extends RefCounted
## What one quest remembers: best times, facts and where one was in it. One file for each
## quest, so taking a package away never harms another. Written only in a real
## game, never by tests.

const FOLDER: String = "user://quest_state/"
## For tests of going on after a restart: a folder of their own, never the one of the player.
static var test_folder: String = ""

var _file: String
var _facts: Dictionary = {}


func _init(id: String) -> void:
	_file = (FOLDER if test_folder.is_empty() else test_folder) + id.replace("/", "__") + ".json"
	if _remembers() and FileAccess.file_exists(_file):
		var stored: Variant = JSON.parse_string(FileAccess.get_file_as_string(_file))
		if stored is Dictionary:
			_facts = stored


static func _remembers() -> bool:
	return Options.remembers or not test_folder.is_empty()


func number(key: String, otherwise: float) -> float:
	var value: Variant = _facts.get(key)
	return float(value) if value is float or value is int else otherwise


## Where one stopped: {steps, facts, lost, at, yaw, hour}; {} = at the beginning.
func progress() -> Dictionary:
	var value: Variant = _facts.get("progress")
	return value if value is Dictionary else {}


func forget_progress() -> void:
	if _facts.has("progress"):
		keep("progress", {})


func keep(key: String, value: Variant) -> void:
	_facts[key] = value
	if _remembers():
		DirAccess.make_dir_recursive_absolute(_file.get_base_dir())
		var file := FileAccess.open(_file, FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify(_facts))
