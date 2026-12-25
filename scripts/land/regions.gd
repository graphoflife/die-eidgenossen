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
## Where no version is valid in the current year, the land is filled in by rules
## (OpenShape). Nobody has to model a place again for another year.

const FOLDER: String = "res://data/regions/"
const STATUS: Array[String] = ["filled in", "sketched", "built", "finished"]

static var _all: Array[Dictionary] = []
static var _lock := Mutex.new()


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


static func side_of(region: Dictionary) -> float:
	return region.get("size", TerrainShape.USUAL_SIZE)


## Empty if there is none with this id.
static func find(id: StringName) -> Dictionary:
	for region: Dictionary in all():
		if region.id == String(id):
			return region
	return {}


## The region of the current year whose square holds this point, at least so
## many metres inside; empty = open land.
static func at(point: Vector2, inside: float = 0.0, year: int = WorldTime.year) -> Dictionary:
	var best: Dictionary = {}
	var nearest: float = -inside
	for region: Dictionary in all():
		if not WorldTime.holds(region, year):
			continue
		var off: Vector2 = (point - (region.middle as Vector2)).abs()
		var out: float = maxf(off.x, off.y) - side_of(region) * 0.5
		if out <= nearest:
			nearest = out
			best = region
	return best
