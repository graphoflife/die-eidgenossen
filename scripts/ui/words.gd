class_name Words
extends RefCounted
## Every written word of the game that nobody speaks. The player chooses between
## English and "Schwiizerdütsch": then people speak only dialect and everything
## written is German. Spoken lines live in the dialogue files, not here, see
## Prompt.say(). Two ways lead here, both without any code of one's own:
##
## 1. data/words/*.json, one file per area: {"id", "de", "en", "reviewed"}.
##    A Label or Prompt is given the id - or the English text itself, letter by
##    letter as in "en". Godot swaps it, also while it stands on the screen.
##    Parts are put in afterwards: tr("Walk to %s, %d km") % [name, km].
## 2. Regions and cards keep their words in their own file: "name", "text" or
##    "words" in English and beside each "name_de", ...: Words.of(card, "name").
##
## What has no German yet stays English; tools/ui_test.tscn lists it.

const FOLDER: String = "res://data/words/"
const LANGUAGES: Array[StringName] = [&"en", &"de"]
const NAMES: Array[String] = ["English", "Schwiizerdütsch"]
const FIELDS: Array[String] = ["name", "text", "words", "under"]

## Everything in the files.
static var entries: Array[Dictionary] = []


## Reads all files. Called once, by Options.
static func begin() -> void:
	if not entries.is_empty():
		return
	var made: Dictionary[StringName, Translation] = {}
	for language: StringName in LANGUAGES:
		made[language] = Translation.new()
		made[language].locale = language
	for file: String in ResourceLoader.list_directory(FOLDER):
		if file.ends_with(".json"):
			for entry: Dictionary in (load(FOLDER + file) as JSON).data:
				entries.append(entry)
				var german: String = entry.de if str(entry.get("de", "")) != "" else entry.en
				made[&"en"].add_message(entry.id, entry.en)
				made[&"de"].add_message(entry.id, german)
				made[&"de"].add_message(entry.en, german)
	for language: StringName in LANGUAGES:
		TranslationServer.add_translation(made[language])


static func use(language: StringName) -> void:
	TranslationServer.set_locale(language if language in LANGUAGES else LANGUAGES[0])


## People speak without an English line below, and what is written is German.
static func is_swiss() -> bool:
	return TranslationServer.get_locale() == "de"


## A word of a region or card.
static func of(what: Dictionary, field: String) -> String:
	var german: String = what.get(field + "_de", "")
	return german if is_swiss() and german != "" else str(what.get(field, ""))
