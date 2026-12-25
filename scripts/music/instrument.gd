class_name Instrument
extends RefCounted
## What an instrument can do, read from data/instruments.json. Every one has
## up to nine notes that suit each other, so nothing one plays is wrong.

const FILE: String = "res://data/instruments.json"
const SOUNDS: String = "res://assets/audio/music/%s_%d.wav"

static var _all: Dictionary = {}

var id: StringName
var title: String
var swiss: String
var from_year: int
## Blown: sounds as long as the key is held and there is breath. Else a pluck that rings.
var blown: bool
var names: Array
## True pitch of each note.
var hz: Array
var volume_db: float
## So much more in the player's own ears, to stand beside steps and blows.
var own_db: float
## Distance in metres at which others hear it as loud as recorded.
var reach: float
## How much of it comes back from a rock wall, against its own loudness.
var echo_db: float
## Soft playing is also darker: highest overtones when soft and when loud.
var soft_hz: float
var loud_hz: float
## One breath, or one pull of the bellows, lasts so long; 0 = no matter.
var breath_seconds: float
var fade_in: float
var fade_out: float
var vibrato_cents: float
## A second voice for the other hand, "" = none.
var companion: StringName
var streams: Array[AudioStream] = []


static func named(which: StringName) -> Instrument:
	if _all.is_empty():
		_all = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	var values: Dictionary = _all[which]
	var result := Instrument.new()
	result.id = which
	for key: String in ["title", "swiss", "from_year", "names", "hz", "volume_db", "own_db", "reach", "echo_db", "soft_hz", "loud_hz", "breath_seconds", "fade_in", "fade_out", "vibrato_cents"]:
		result.set(key, values[key])
	result.companion = values.get("companion", "")
	result.blown = values.way != "plucked"
	for i: int in result.hz.size():
		result.streams.append(load(SOUNDS % [which, i + 1]))
	return result


func count() -> int:
	return hz.size()


func may_exist(year: int) -> bool:
	return year >= from_year


## Highest overtone let through at this loudness, 0-1.
func brightness(loud: float) -> float:
	return soft_hz * pow(loud_hz / soft_hz, clampf(loud, 0.0, 1.0))
