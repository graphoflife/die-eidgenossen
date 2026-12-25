class_name Packages
extends RefCounted
## Games and quests made by anybody: one folder each, see docs/PACKAGE_GUIDE.md.
## Everything in them is read here as plain text and checked before use. Nothing
## from a package is ever loaded as a Godot scene, resource or script, because
## those could bring code of their own along. packages/.gdignore keeps the editor
## away from them, too.
##
## What does not pass the checks does not run; the list of missions then shows
## in plain words what is wrong.

## Where packages may lie: in the project, beside the finished program, with the player's own files.
const HOME: String = "res://packages/"
const OWN: String = "user://packages/"
## The version of the format this game reads, see "format" in package.json.
const FORMAT: int = 1
const SCENE: String = "res://scenes/quest.tscn"
const PACKAGE_FIELDS: Array[String] = ["format", "id", "name", "name_de", "author", "licence", "version", "history"]
const HISTORY: Array[String] = ["true to history", "free"]

static var _all: Array[Dictionary] = []
static var _done: bool = false


## Every package: {id, folder, about = package.json, quests = [...], talk = [...], errors = [...]}.
static func all() -> Array[Dictionary]:
	if not _done:
		_done = true
		var seen: Dictionary = {}
		for folder: String in [HOME, OS.get_executable_path().get_base_dir().path_join("packages/"), OWN]:
			for id: String in DirAccess.get_directories_at(folder) if DirAccess.dir_exists_absolute(folder) else PackedStringArray():
				if seen.has(id):
					continue
				seen[id] = true
				_all.append(read(folder.path_join(id), id))
	return _all


## Reads one package and says what is wrong with it.
static func read(folder: String, id: String) -> Dictionary:
	var check := PackageCheck.new(id)
	var about: Dictionary = check.file(folder.path_join("package.json"), "package.json")
	var found: Dictionary = {id = id, folder = folder, about = about, quests = [] as Array[Dictionary], talk = [] as Array[Dictionary], errors = check.errors}
	if not about.is_empty():
		_check_about(about, id, check)
	if not check.errors.is_empty():
		return found
	for name: String in _files(folder.path_join("talk")):
		var own := PackageCheck.new(id)
		var data: Dictionary = own.file(folder.path_join("talk").path_join(name), "talk/" + name)
		if not data.is_empty():
			TalkFile.check(data, "talk/" + name, own)
		found.talk.append({id = "talk/" + name, data = data, errors = own.errors})
	for name: String in _files(folder.path_join("quests")):
		var own := PackageCheck.new(id)
		var quest: Dictionary = own.file(folder.path_join("quests").path_join(name), "quests/" + name)
		if not quest.is_empty():
			QuestFile.check(quest, name.get_basename(), own)
		found.quests.append({id = name.get_basename(), data = quest, errors = own.errors})
	return found


static func _files(folder: String) -> Array[String]:
	var found: Array[String] = []
	if DirAccess.dir_exists_absolute(folder):
		found.assign(Array(DirAccess.get_files_at(folder)).filter(func(name: String) -> bool: return name.ends_with(".json")))
	return found


## Files of lines that are in order, for TalkLines: [{package, when, lines}].
static func talk() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for package: Dictionary in all():
		for file: Dictionary in package.talk:
			if file.errors.is_empty():
				found.append({package = package.id, when = file.data.when, lines = file.data.lines})
	return found


static func _check_about(about: Dictionary, id: String, check: PackageCheck) -> void:
	check.only(about, PACKAGE_FIELDS + (["needs", "text", "text_de"] as Array[String]))
	check.name_of(id, "the folder")
	check.number(about, "format", 1, 1000)
	if int(check.as_number(about.get("format"), 0.0)) > FORMAT:
		check.say("was made for a newer game (format %d, this game reads %d)" % [int(about.format), FORMAT])
	if check.text(about, "id") and about.id != id:
		check.say("\"id\" is \"%s\", but the folder is called \"%s\"; both must be the same" % [about.id, id])
	for field: String in ["name", "name_de", "author", "licence", "version"]:
		check.text(about, field)
	check.one_of(about, "history", HISTORY)


## For the list of missions, in the shape of Cards.
static func cards() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for package: Dictionary in all():
		if not package.errors.is_empty():
			found.append(_broken(package.id, package.id, package.errors))
		for file: Dictionary in package.talk:
			if not file.errors.is_empty():
				found.append(_broken("%s/%s" % [package.id, file.id], "%s/%s" % [package.id, file.id], file.errors))
		for quest: Dictionary in package.quests:
			var id: String = "%s/%s" % [package.id, quest.id]
			if quest.errors.is_empty():
				found.append(_card(id, quest.data, package))
			else:
				found.append(_broken(id, id, quest.errors))
	return found


static func _card(id: String, quest: Dictionary, package: Dictionary) -> Dictionary:
	var begins: Dictionary = quest.begins
	var card: Dictionary = {id = id, name = quest.name, name_de = quest.name_de, text = quest.text, text_de = quest.text_de,
		region = begins.place, year = int(begins.year), season = begins.season, hour = float(begins.hour), weather = begins.get("weather", "clear"),
		scene = SCENE, minutes = int(quest.get("minutes", 5)), status = 1, quest = quest, package = package.id}
	var region: Dictionary = Regions.find(StringName(begins.place))
	if not region.is_empty():
		card.middle = region.middle
	return card


## In the list one can read what is wrong, but not begin.
static func _broken(id: String, name: String, errors: PackedStringArray) -> Dictionary:
	for error: String in errors:
		push_warning(error)
	var text: String = "\n".join(errors.slice(0, 4))
	return {id = id, name = name, name_de = name, text = text, text_de = text, year = WorldTime.STORY_YEAR, season = "summer", hour = 10.0, scene = "", status = 0}
