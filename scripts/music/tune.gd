class_name Tune
extends RefCounted
## A melody in short phrases, from data/tunes.json. Notes count from 0 like in
## Instrument; each has a length in seconds and a note of the second voice.

const FILE: String = "res://data/tunes.json"

static var _all: Dictionary = {}

var id: StringName
var title: String
var instrument: StringName
## Each: notes, seconds, second (all of the same size).
var phrases: Array[Dictionary] = []


static func ids() -> Array:
	_read()
	return _all.keys()


static func named(which: StringName) -> Tune:
	_read()
	var values: Dictionary = _all[which]
	var tune := Tune.new()
	tune.id = which
	tune.title = values.title
	tune.instrument = values.instrument
	var beat: float = values.beat_seconds
	for phrase: Dictionary in values.phrases:
		tune.phrases.append({
			notes = phrase.notes.map(func(n: float) -> int: return int(n) - 1),
			seconds = phrase.beats.map(func(b: float) -> float: return b * beat),
			second = phrase.second.map(func(n: float) -> int: return int(n) - 1)})
	return tune


static func _read() -> void:
	if _all.is_empty():
		_all = JSON.parse_string(FileAccess.get_file_as_string(FILE))
