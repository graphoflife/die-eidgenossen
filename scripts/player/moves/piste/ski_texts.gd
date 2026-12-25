class_name SkiTexts
extends RefCounted
## Words on boards and messages around skiing, from data/ski_texts.json.
## The game has no language switch yet; `language` is the place for it.

const FILE: String = "res://data/ski_texts.json"

static var language: String = "en"
static var _texts: Dictionary = {}


static func of(id: String) -> String:
	if _texts.is_empty():
		_texts = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return str((_texts.get(id, {}) as Dictionary).get(language, id))
