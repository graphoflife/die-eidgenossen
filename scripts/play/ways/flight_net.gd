class_name FlightNet
extends RefCounted
## The net of the way-finding game: passes, the largest towns, mountains and mouths of rivers, and the valleys and
## views between them. data/land/flight_net.json, made by tools/cover/make_flight_net.py out of data of (c) swisstopo.

const FILE: String = "res://data/land/flight_net.json"

enum Kind {TOWN, PASS, PEAK, MOUTH}
const KINDS: Dictionary[String, Kind] = {"town": Kind.TOWN, "pass": Kind.PASS, "peak": Kind.PEAK, "mouth": Kind.MOUTH}


class Knot:
	var name: String        ## of a mouth both rivers, with | between them
	var kind: Kind
	var at: Vector2         ## metres east and north, LV03
	var height: float
	var ways: Array[Way] = []

	func neighbours() -> int:
		var found: Dictionary[int, bool] = {}
		for way: Way in ways:
			found[way.upper] = true
			found[way.lower] = true
		return found.size() - 1


class Way:
	var upper: int
	var lower: int
	var km: float
	## What it follows, from above downwards: [name, "r" river or "l" lake]. Empty = through a valley without a name, or a view.
	var along: Array = []
	var points: PackedVector2Array
	var is_view: bool = false      ## straight, not through a valley

	func other(than: int) -> int:
		return lower if than == upper else upper


## Instead of a knot: a way that begins somewhere in the air.
const OPEN_SKY: int = -1

static var knots: Array[Knot] = []
static var ways: Array[Way] = []


## The names of the knots, for PlaceNames, and where they stand.
static var names: Array[LandNames.Name] = []
static var spots: Dictionary[Vector2, bool] = {}
static var is_knot: Dictionary[LandNames.Name, bool] = {}


static func _name(knot: Knot) -> void:
	var one := LandNames.Name.new()
	one.text = knot.name.replace("|", " / ")
	one.kind = {Kind.TOWN: LandNames.Kind.TOWN, Kind.PASS: LandNames.Kind.PASS, Kind.PEAK: LandNames.Kind.PEAK, Kind.MOUTH: LandNames.Kind.RIVER}[knot.kind]
	one.rank = 2
	one.at = knot.at
	one.height = knot.height
	names.append(one)
	is_knot[one] = true
	spots[knot.at] = true


static func read() -> void:
	if not knots.is_empty():
		return
	var data: Dictionary = (load(FILE) as JSON).data
	for line: Array in data.knots:
		var knot := Knot.new()
		knot.name = line[0]
		knot.kind = KINDS[line[1]]
		knot.at = Vector2(line[2], line[3])
		knot.height = line[4]
		knots.append(knot)
		_name(knot)
	for line: Array in data.ways:
		var way := Way.new()
		way.upper = int(line[0])
		way.lower = int(line[1])
		way.km = line[2]
		way.along = line[3]
		for point: Array in line[4]:
			way.points.append(Vector2(point[0], point[1]))
		way.is_view = way.along.is_empty() and way.points.size() == 2
		knots[way.upper].ways.append(way)
		knots[way.lower].ways.append(way)
		ways.append(way)


## Straight to a knot, from wherever somebody is.
static func way_from(at: Vector2, to: int) -> Way:
	var way := Way.new()
	way.upper = OPEN_SKY
	way.lower = to
	way.km = at.distance_to(knots[to].at) / 1000.0
	way.points = [at, knots[to].at]
	way.is_view = true
	return way


# --- In words ------------------------------------------------------------------------

const TO: Dictionary[Kind, String] = {Kind.TOWN: "ways.to_town", Kind.PASS: "ways.to_pass", Kind.PEAK: "ways.to_peak", Kind.MOUTH: "ways.to_mouth"}
const COMPASS: Array[String] = ["ways.north", "ways.north_east", "ways.east", "ways.south_east", "ways.south", "ways.south_west", "ways.west", "ways.north_west"]


static func say(key: String) -> String:
	return TranslationServer.translate(key)


## "the Furkapass", "Andermatt", "where Kander and Simme meet"
static func name_of(knot: int) -> String:
	var one: Knot = knots[knot]
	if one.kind == Kind.MOUTH:
		return say(TO[one.kind]) % Array(one.name.split("|"))
	# The word for a pass stands before it already.
	return say(TO[one.kind]) % one.name.trim_suffix(" Passhöhe")


## Only the name, to stand alone.
static func title_of(knot: int) -> String:
	return knots[knot].name.replace("|", " / ")


static func compass(from: Vector2, to: Vector2) -> String:
	return say(COMPASS[posmod(roundi((to - from).angle_to(Vector2(0, 1)) / TAU * 8.0), 8)])


## The direction somebody gets who is to go this way from here.
static func words(way: Way, from: int) -> String:
	var goal: int = way.other(from)
	if way.along.is_empty():
		return say("ways.view" if way.is_view else "ways.valley") % [compass(way.points[0] if from == OPEN_SKY else knots[from].at, knots[goal].at), name_of(goal)]
	var parts: Array = way.along.duplicate()
	if from == way.lower:
		parts.reverse()
	var told: Array[String] = []
	for part: Array in parts:
		told.append(say("ways.lake" if part[1] == "l" else "ways.down" if from == way.upper else "ways.up") % part[0])
	return say("ways.follow") % [say("ways.then").join(told), name_of(goal)]
