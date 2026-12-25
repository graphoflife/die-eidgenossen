class_name AnimalTable
extends RefCounted
## Reads data/animals.json: which animal lives at which height, in which
## season, at which hour and in which year. Every kind gets its line from here.

const FILE: String = "res://data/animals.json"

static var _lines: Dictionary = {}
## Parts of a place may be built on several cores at once.
static var _lock := Mutex.new()


static func lines() -> Dictionary:
	_lock.lock()
	if _lines.is_empty():
		_lines = (JSON.parse_string(FileAccess.get_file_as_string(FILE)) as Dictionary).kinds
	var found: Dictionary = _lines
	_lock.unlock()
	return found


static func has(id: StringName) -> bool:
	return lines().has(String(id))


static func line(id: StringName) -> Dictionary:
	return lines()[String(id)]


## Did it live in Switzerland in that year?
static func lives_in(id: StringName, when: int) -> bool:
	var entry: Dictionary = line(id)
	return when >= int(entry.get("from_year", -10000)) and when <= int(entry.get("until_year", 10000))


## Lowest and highest place in metres above the sea; season 0 = spring to 3 = winter.
static func metres(id: StringName, season: int) -> Vector2:
	var pairs: Array = line(id).metres
	var pair: Array = pairs[season % pairs.size()]
	return Vector2(pair[0], pair[1])


## Is there any height between these two where it lives in some season?
static func fits_between(id: StringName, low: float, high: float) -> bool:
	for season: int in 4:
		var range_now: Vector2 = metres(id, season)
		if range_now.x <= high and range_now.y >= low:
			return true
	return false


## Hands the line on to a kind.
static func fill(kind: LifeKind, id: StringName) -> void:
	var entry: Dictionary = line(id)
	var numbers: Array = entry.numbers
	kind.seasons = Vector4(numbers[0], numbers[1], numbers[2], numbers[3])
	kind.from_hour = entry.hours[0]
	kind.until_hour = entry.hours[1]
	kind.groups_wanted = int(entry.groups[0])
	kind.group_min = int(entry.groups[1])
	kind.group_max = int(entry.groups[2])
	kind.home_heights.clear()
	for season: int in 4:
		kind.home_heights.append(metres(id, season))
