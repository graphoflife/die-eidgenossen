class_name LandNames
extends RefCounted
## What everything in the country is called: towns, mountains, passes, rivers from data/land/names.json
## (made by tools/cover/make_names.py, (c) swisstopo) and the lakes of StandingWater that stand in this year.
## The names are those of today. Any core may ask.

const FILE: String = "res://data/land/names.json"
## A name of rank 0 is read from so far away, metres; the last rank only from close by.
const REACH: Array[float] = [140000.0, 80000.0, 48000.0, 24000.0, 11000.0, 5000.0]
## With the button for the mountains each is read from so far away, metres.
const ALL_PEAKS: float = 40000.0
## The list of all mountains, beside those of the ranks.
const PEAKS: int = 6
## Hectares from which on a lake has rank 1, 2, 3, 4.
const LAKE_RANKS: Array[float] = [5000.0, 500.0, 80.0, 12.0]

enum Kind {TOWN, PEAK, PASS, RIVER, HOUSE, LAKE}
const KINDS: Dictionary[String, Kind] = {"t": Kind.TOWN, "p": Kind.PEAK, "s": Kind.PASS, "r": Kind.RIVER, "c": Kind.HOUSE}


class Name:
	var text: String
	var kind: Kind
	var rank: int
	var at: Vector2          ## metres east and north, LV03
	var height: float        ## metres above the sea
	var lake: Dictionary     ## of a lake: it may not stand yet


static var _all: Dictionary[Vector3i, Array] = {}   ## rank or PEAKS, cell -> names
static var _is_read: bool = false
static var _lock := Mutex.new()


## Reads them on another core, or they would be missed when the button is pressed.
static func warm_up() -> void:
	if not _is_read:
		Ahead.add(_read, true, "names of the land")


static func is_read() -> bool:
	return _is_read


## The lists to ask near() for, one after the other: there are many names. Empty until they have been read.
## peaks: every mountain within ALL_PEAKS, however small, and only them if `others` is false.
static func lists(peaks: bool, others: bool) -> Array[int]:
	var found: Array[int] = []
	if _is_read:
		if others:
			found.assign(range(REACH.size()))
		if peaks:
			found.append(PEAKS)
	return found


## The names of one list that can be read from here, reach times `share`. without_peaks: they come with their own list.
static func near(list: int, here: Vector2, share: float, without_peaks: bool) -> Array[Name]:
	var found: Array[Name] = []
	_add_near(found, list, here, (ALL_PEAKS if list == PEAKS else REACH[list]) * share, without_peaks and list != PEAKS)
	return found


static func _add_near(found: Array[Name], list: int, here: Vector2, far: float, without_peaks: bool) -> void:
	var cell: float = _cell(list)
	for row: int in range(floori((here.y - far) / cell), floori((here.y + far) / cell) + 1):
		for column: int in range(floori((here.x - far) / cell), floori((here.x + far) / cell) + 1):
			for one: Name in _all.get(Vector3i(list, column, row), []):
				if one.at.distance_squared_to(here) < far * far and not (without_peaks and one.kind == Kind.PEAK) and (one.lake.is_empty() or StandingWater.stands(one.lake)):
					found.append(one)


static func _cell(list: int) -> float:
	return (ALL_PEAKS if list == PEAKS else REACH[list]) / 4.0


static func _read() -> void:
	_lock.lock()
	if not _is_read:
		for line: Array in (load(FILE) as JSON).data:
			_add(line[0], KINDS[line[1]], line[2], Vector2(line[3], line[4]), line[5])
		for lake: Dictionary in StandingWater.lakes():
			if lake.has("name"):
				var rank: int = 1
				while rank <= LAKE_RANKS.size() and float(lake.ha) < LAKE_RANKS[rank - 1]:
					rank += 1
				_add(lake.name, Kind.LAKE, rank, Vector2(lake.middle[0], lake.middle[1]), lake.level, lake)
		_is_read = true
	_lock.unlock()


static func _add(text: String, kind: Kind, rank: int, at: Vector2, height: float, lake: Dictionary = {}) -> void:
	var one := Name.new()
	one.text = text
	one.kind = kind
	one.rank = rank
	one.at = at
	one.height = height
	one.lake = lake
	for list: int in ([rank, PEAKS] if kind == Kind.PEAK else [rank]):
		var cell := Vector3i(list, floori(at.x / _cell(list)), floori(at.y / _cell(list)))
		if not _all.has(cell):
			_all[cell] = []
		_all[cell].append(one)
