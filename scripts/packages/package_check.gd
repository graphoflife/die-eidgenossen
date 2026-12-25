class_name PackageCheck
extends RefCounted
## Looks through the files of a package and writes down in plain words what is
## wrong, for people and for the AI that made it. Whoever reads a field asks here
## first, so a wrong file can never stop the game.

const LARGEST_FILE: int = 2_000_000
const LONGEST_TEXT: int = 600
const MOST_ERRORS: int = 30

var errors := PackedStringArray()

var _package: String
var _where: String = ""


func _init(package: String) -> void:
	_package = package


## In front of the next errors: "quests/race.json, step \"ride\"".
func at(where: String) -> void:
	_where = where


func say(what: String) -> void:
	if errors.size() < MOST_ERRORS:
		errors.append("%s: %s%s" % [_package, _where + ": " if _where != "" else "", what])


## A JSON file as a dictionary, {} if that is not possible.
func file(path: String, called: String) -> Dictionary:
	at(called)
	if not FileAccess.file_exists(path):
		say("is missing")
		return {}
	var open := FileAccess.open(path, FileAccess.READ)
	if open == null:
		say("cannot be opened")
		return {}
	if open.get_length() > LARGEST_FILE:
		say("is too large (%d bytes, %d allowed)" % [open.get_length(), LARGEST_FILE])
		return {}
	var json := JSON.new()
	if json.parse(open.get_as_text()) != OK:
		say("is not valid JSON, line %d: %s" % [json.get_error_line() + 1, json.get_error_message()])
		return {}
	if not json.data is Dictionary or (json.data as Dictionary).is_empty():
		say("must be an object with fields: { ... }")
		return {}
	return json.data


## A misspelt field is said, not passed over in silence.
func only(what: Dictionary, fields: Array[String]) -> void:
	for key: String in what:
		if not fields.has(key):
			say("does not know the field \"%s\". Known: %s" % [key, ", ".join(fields)])


func text(what: Dictionary, field: String) -> bool:
	var value: Variant = what.get(field)
	if not value is String or (value as String).strip_edges() == "":
		say("needs a text in \"%s\"" % field)
		return false
	if (value as String).length() > LONGEST_TEXT:
		say("the text in \"%s\" is too long (%d letters, %d allowed)" % [field, (value as String).length(), LONGEST_TEXT])
		return false
	return true


func number(what: Dictionary, field: String, least: float, most: float, needed: bool = true) -> bool:
	if not what.has(field) and not needed:
		return true
	var value: float = as_number(what.get(field), NAN)
	if is_nan(value) or value < least or value > most:
		say("needs a number from %s to %s in \"%s\"" % [least, most, field])
		return false
	return true


func as_number(value: Variant, otherwise: float) -> float:
	return float(value) if (value is float or value is int) and is_finite(float(value)) else otherwise


func one_of(what: Dictionary, field: String, allowed: Array, needed: bool = true) -> bool:
	if not what.has(field) and not needed:
		return true
	if not allowed.any(func(one: Variant) -> bool: return str(one) == str(what.get(field, ""))):
		say("\"%s\" is \"%s\", but must be one of: %s" % [field, what.get(field, "missing"), ", ".join(allowed.map(func(one: Variant) -> String: return str(one)))])
		return false
	return true


func object(what: Dictionary, field: String, needed: bool = true) -> Dictionary:
	var value: Variant = what.get(field)
	if value is Dictionary and (not needed or not (value as Dictionary).is_empty()):
		return value
	if needed or value != null:
		say("needs an object { ... } in \"%s\"" % field)
	return {}


func list(what: Dictionary, field: String, least: int, most: int) -> Array:
	var value: Variant = what.get(field)
	if value is Array and (value as Array).size() >= least and (value as Array).size() <= most:
		return value
	say("needs a list with %d to %d entries in \"%s\"" % [least, most, field])
	return []


## Only numbers, so many of them, none outside the limit.
func numbers(value: Variant, count: int, called: String, limit: float = 10000.0) -> bool:
	var good: bool = value is Array and (value as Array).size() == count
	if good:
		for one: Variant in value:
			good = good and absf(as_number(one, INF)) <= limit
	if not good:
		say("%s must be %d numbers, none above %d" % [called, count, int(limit)])
	return good


## Names inside packages: small letters, digits and _.
func name_of(id: String, called: String) -> void:
	if RegEx.create_from_string("^[a-z][a-z0-9_]{0,47}$").search(id) == null:
		say("the name of %s, \"%s\", may only have small letters, digits and _, and begins with a letter" % [called, id])
