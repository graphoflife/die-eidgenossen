class_name Regions
extends RefCounted
## Everything that is modelled on the big map. One small file in data/regions/
## for each version of a place, so that a town can have many years:
##
##   id       unique name, also of the file
##   name     what people read
##   middle   Swiss coordinates (LV03): metres east, metres north
##   from, to first and last year of this version; leave out what is open
##   size     side of its square in metres, 1024 if left out, see TerrainShape.SIZE
##   status   0 filled in, 1 sketched, 2 built, 3 finished
##   shape    script of the land, a TrueShape
##   scene    the place itself
##   words    shown while one travels there
##   name_de, words_de   the same in German, see Words
##   notes    what is documented, what is guessed
##
## A place is always there, whatever the year: where no version is valid in the
## current one, the version nearest in time stands (the user, 26 December 2026).
## Only where nobody has modelled anything the land is filled in by rules (OpenShape).

const FOLDER: String = "res://data/regions/"
const STATUS: Array[String] = ["filled in", "sketched", "built", "finished"]

static var _all: Array[Dictionary] = []
static var _lock := Mutex.new()
## For every year that was asked for: the regions that stand in it.
static var _standing: Dictionary[int, Array] = {}


static func all() -> Array[Dictionary]:
	_lock.lock()
	if _all.is_empty():
		for file: String in ResourceLoader.list_directory(FOLDER):
			if file.ends_with(".json"):
				var region: Dictionary = (load(FOLDER + file) as JSON).data
				region.middle = Vector2(region.middle[0], region.middle[1])
				_all.append(region)
	_lock.unlock()
	return _all


## Those that exist in the current year.
static func valid() -> Array[Dictionary]:
	return all().filter(func(region: Dictionary) -> bool: return WorldTime.holds(region))


## Those that stand in the land in this year: the valid ones, and of every other place the version
## nearest in time. Versions of one place are those whose squares overlap.
static func standing(year: int = WorldTime.year) -> Array[Dictionary]:
	var every: Array[Dictionary] = all()
	_lock.lock()
	if not _standing.has(year):
		_standing[year] = every.filter(func(region: Dictionary) -> bool:
			var away: int = years_away(region, year)
			return away == 0 or not every.any(func(other: Dictionary) -> bool: return years_away(other, year) < away and _overlap(region, other)))
	var found: Array[Dictionary] = []
	found.assign(_standing[year])
	_lock.unlock()
	return found


## 0 = it is valid in this year.
static func years_away(region: Dictionary, year: int) -> int:
	return absi(year_in(region, year) - year)


## The year nearest to this one in which the region is valid.
static func year_in(region: Dictionary, year: int = WorldTime.year) -> int:
	return clampi(year, int(region.get("from", year)), int(region.get("to", year)))


static func _overlap(one: Dictionary, other: Dictionary) -> bool:
	var off: Vector2 = ((one.middle as Vector2) - (other.middle as Vector2)).abs()
	return maxf(off.x, off.y) < (side_of(one) + side_of(other)) * 0.5


static func side_of(region: Dictionary) -> float:
	return region.get("size", TerrainShape.USUAL_SIZE)


## Empty if there is none with this id.
static func find(id: StringName) -> Dictionary:
	for region: Dictionary in all():
		if region.id == String(id):
			return region
	return {}


## The region standing in this year whose square holds this point, at least so
## many metres inside; empty = open land.
static func at(point: Vector2, inside: float = 0.0, year: int = WorldTime.year) -> Dictionary:
	var best: Dictionary = {}
	var nearest: float = -inside
	for region: Dictionary in standing(year):
		var off: Vector2 = (point - (region.middle as Vector2)).abs()
		var out: float = maxf(off.x, off.y) - side_of(region) * 0.5
		if out <= nearest:
			nearest = out
			best = region
	return best
