class_name QuestFile
extends RefCounted
## What a quest file may hold, and whether one is in order. All fields:
## docs/PACKAGE_GUIDE.md. A new kind of step is one script in steps/ and one line
## in kinds.

## Name in "do" and its script.
static var kinds: Dictionary[String, GDScript] = {
	"race": load("res://scripts/packages/steps/race_step.gd"),
	"talk": load("res://scripts/packages/steps/talk_step.gd"),
	"arrive": load("res://scripts/packages/steps/arrive_step.gd"),
	"look": load("res://scripts/packages/steps/look_step.gd"),
	"wait": load("res://scripts/packages/steps/wait_step.gd"),
	"pass": load("res://scripts/packages/steps/pass_step.gd"),
	"bar": load("res://scripts/packages/steps/bar_step.gd"),
}
## Name in "kind" of a thing and its script.
static var thing_kinds: Dictionary[String, GDScript] = {
	"tree": load("res://scripts/packages/things/tree_thing.gd"),
	"birds": load("res://scripts/packages/things/birds_thing.gd"),
	"cut_bridge": load("res://scripts/packages/things/cut_bridge_thing.gd"),
	"post": load("res://scripts/packages/things/post_thing.gd"),
	"planks": load("res://scripts/packages/things/planks_thing.gd"),
	"log": load("res://scripts/packages/things/log_thing.gd"),
	"kegs": load("res://scripts/packages/things/kegs_thing.gd"),
	"rack": load("res://scripts/packages/things/rack_thing.gd"),
	"box": load("res://scripts/packages/things/box_thing.gd"),
	"valley_rock": load("res://scripts/packages/things/valley_rock_thing.gd"),
	"knocking": load("res://scripts/packages/things/knocking_thing.gd"),
	"hand": load("res://scripts/packages/things/hand_thing.gd"),
	"cloths": load("res://scripts/packages/things/cloths_thing.gd"),
	"bowl": load("res://scripts/packages/things/bowl_thing.gd"),
	"bell": load("res://scripts/packages/things/bell_thing.gd"),
	"table": load("res://scripts/packages/things/table_thing.gd"),
}
## Places whose points have names keep them here; quests use the same names.
const NAMED_LAND: String = "res://data/%s/land.json"
const NAMED_TOWN: String = "res://data/%s/town_places.json"
## Instead of a step or an end: this thread is finished, the others go on.
const NOTHING: String = "nothing"
const SEASONS: Array[String] = ["spring", "summer", "autumn", "winter"]
const FIELDS: Array[String] = ["name", "name_de", "text", "text_de", "minutes", "begins", "points", "courses", "cast", "things", "quiet", "vehicles", "street", "no_later", "first", "steps", "ends"]
const END_FIELDS: Array[String] = ["text", "text_de", "again", "later"]
## Whoever of the cast dies makes a fact of their name and this.
const DEAD: String = "_dead"


static func check(quest: Dictionary, id: String, c: PackageCheck) -> void:
	var file: String = "quests/%s.json" % id
	c.only(quest, FIELDS)
	c.name_of(id, "the file")
	for field: String in ["name", "name_de", "text", "text_de"]:
		c.text(quest, field)
	c.number(quest, "minutes", 1, 600, false)
	if quest.has("quiet") and not quest.quiet is bool:
		c.say("\"quiet\" is true or false")
	if quest.has("vehicles") and not quest.vehicles is bool:
		c.say("\"vehicles\" is true or false")
	c.at("%s, points" % file)
	_find_points(quest, c)
	_check_begin(c.object(quest, "begins"), quest, file, c)
	for name: String in c.object(quest, "courses", false):
		c.at("%s, course \"%s\"" % [file, name])
		c.name_of(name, "the course")
		_check_course(c.object(quest.courses, name), c)
	for name: String in c.object(quest, "cast", false):
		c.at("%s, cast \"%s\"" % [file, name])
		c.name_of(name, "the person")
		QuestCast.check(c.object(quest.cast, name), quest, c)
	for name: String in c.object(quest, "things", false):
		c.at("%s, thing \"%s\"" % [file, name])
		c.name_of(name, "the thing")
		var thing: Dictionary = c.object(quest.things, name)
		if not thing.is_empty() and c.one_of(thing, "kind", thing_kinds.keys()):
			thing_kinds[thing.kind].call(&"check", thing, quest, c)
	c.at("%s, street" % file)
	for fact: String in c.object(quest, "street", false):
		if not facts(quest).has(fact):
			c.say("names the fact \"%s\", but nothing sets it" % fact)
		c.one_of(quest.street, fact, TownStates.PEOPLE)
	c.at("%s, no_later" % file)
	for fact: String in c.object(quest, "no_later", false):
		if not facts(quest).has(fact):
			c.say("names the fact \"%s\", but nothing sets it" % fact)
		c.number(quest.no_later, fact, 0.0, 24.0)
	c.at(file)
	var steps: Dictionary = c.object(quest, "steps")
	var ends: Dictionary = c.object(quest, "ends")
	var firsts: Array = [quest.get("first")] if not quest.get("first") is Array else c.list(quest, "first", 1, 30)
	for name: Variant in firsts:
		if not steps.has(str(name)):
			c.say("\"first\" is \"%s\", but there is no such step" % name)
	for name: String in steps:
		c.at("%s, step \"%s\"" % [file, name])
		c.name_of(name, "the step")
		if name == NOTHING:
			c.say("this name has a meaning of its own")
		if ends.has(name):
			c.say("there is a step and an end with this name")
		var step: Dictionary = c.object(steps, name)
		if not step.is_empty() and c.one_of(step, "do", kinds.keys()):
			_check_common(step, c)
			kinds[step.do].call(&"check", step, quest, c)
	for name: String in ends:
		c.at("%s, end \"%s\"" % [file, name])
		c.name_of(name, "the end")
		var end: Dictionary = c.object(ends, name)
		c.only(end, END_FIELDS)
		c.text(end, "text")
		c.text(end, "text_de")
		if end.has("later"):
			_check_later(c.object(end, "later"), quest, c)
		if end.has("again") and not end.again is bool:
			c.say("\"again\" is true or false: from the beginning, once more")
	c.at(file)
	if c.errors.is_empty():
		_check_ways(quest, c)


static func _check_later(later: Dictionary, quest: Dictionary, c: PackageCheck) -> void:
	c.only(later, ["hour", "at", "towards", "sets"] as Array[String])
	c.number(later, "hour", 0.0, 24.0)
	c.one_of(later, "at", names(quest, "points"))
	c.one_of(later, "towards", names(quest, "points"))
	check_sets(later, c)


static func _check_begin(begins: Dictionary, quest: Dictionary, file: String, c: PackageCheck) -> void:
	c.at("%s, begins" % file)
	c.only(begins, ["place", "year", "season", "hour", "weather", "at", "towards"] as Array[String])
	var places: Array = Journey.SCENES.keys()
	for region: Dictionary in Regions.all():
		places.append(region.id)
	if c.one_of(begins, "place", places) and c.number(begins, "year", -10000, 3000):
		var region: Dictionary = Regions.find(StringName(begins.place))
		if begins.year < int(region.get("from", -10000)) or begins.year > int(region.get("to", 10000)):
			c.say("the place \"%s\" is not there in the year %d" % [begins.place, int(begins.year)])
	for field: String in ["at", "towards"]:
		c.one_of(begins, field, names(quest, "points"), false)
	c.one_of(begins, "season", SEASONS)
	c.number(begins, "hour", 0.0, 24.0)
	c.one_of(begins, "weather", Weather.states.keys(), false)


## The names of all points, people ... of a quest; empty if it has none.
static func names(quest: Dictionary, field: String) -> Array:
	return (quest[field] as Dictionary).keys() if quest.get(field) is Dictionary else []


## All points as [x, z]: those with a name in the land, and the quest's own, which
## may be given from one of them: ["well", 3, -2] is 3 m east and 2 m north of it.
static func _find_points(quest: Dictionary, c: PackageCheck) -> void:
	var begins: Variant = quest.get("begins")
	var found: Dictionary = land_points(str(begins.get("place", ""))) if begins is Dictionary else {}
	var own: Dictionary = c.object(quest, "points", false)
	for name: String in own:
		c.name_of(name, "the point")
		var at: Variant = own[name]
		if at is Array and at.size() == 3 and at[0] is String:
			if not found.has(at[0]):
				c.say("the point \"%s\" is given from \"%s\", but there is no such point before it" % [name, at[0]])
			elif c.numbers(at.slice(1), 2, "the metres of the point \"%s\"" % name):
				found[name] = [float(found[at[0]][0]) + at[1], float(found[at[0]][1]) + at[2]]
		elif c.numbers(at, 2, "the point \"%s\"" % name):
			found[name] = at
	if not found.is_empty():
		quest.points = found


## Points of a place by name, and both ends of its lines: road_start, road_end.
static func land_points(place: String) -> Dictionary:
	if not place.is_valid_identifier() or not ResourceLoader.exists(NAMED_LAND % place):
		return {}
	var land: Dictionary = (load(NAMED_LAND % place) as JSON).data
	var found: Dictionary = (land.get("points", {}) as Dictionary).duplicate()
	for line: String in land.get("lines", {}):
		found[line + "_start"] = land.lines[line][0]
		found[line + "_end"] = land.lines[line][-1]
	# Houses: inn_door, and inn_out where its path ends.
	for house: Dictionary in TownPlaces.new(NAMED_TOWN % place).buildings:
		found[house.name + "_door"] = [house.door[0], house.door[2]]
		found[house.name + "_out"] = house.path[-1]
	return found


## Everything that some step or thing sets.
static func facts(quest: Dictionary) -> Array[String]:
	var found: Array[String] = []
	for field: String in ["steps", "things"]:
		for name: String in names(quest, field):
			for key: String in ["sets", "sets_down", "sets_laid", "sets_struck"]:
				if quest[field][name] is Dictionary and quest[field][name].get(key) is Array:
					for fact: Variant in quest[field][name][key]:
						found.append(str(fact))
	for name: String in names(quest, "cast"):
		found.append(name + DEAD)
	for name: String in names(quest, "ends"):
		var end: Variant = quest.ends[name]
		if end is Dictionary and end.get("later") is Dictionary and end.later.get("sets") is Array:
			found.append_array((end.later.sets as Array).map(func(fact: Variant) -> String: return str(fact)))
	return found


static func firsts_of(quest: Dictionary) -> Array[String]:
	var found: Array[String] = []
	found.assign(quest.first if quest.first is Array else [quest.first])
	return found


static func _check_common(step: Dictionary, c: PackageCheck) -> void:
	if step.has("text") or step.has("text_de"):
		c.text(step, "text")
		c.text(step, "text_de")
	if step.has("mark") and not step.mark is bool:
		c.say("\"mark\" is true or false")
	check_sets(step, c)


static func check_sets(what: Dictionary, c: PackageCheck, field: String = "sets") -> void:
	for fact: Variant in c.list(what, field, 1, 20) if what.has(field) else []:
		c.name_of(str(fact), "the fact")


static func _check_course(course: Dictionary, c: PackageCheck) -> void:
	c.only(course, ["line", "start", "finish", "gates", "gate_width"] as Array[String])
	var good: bool = true
	var length: float = 0.0
	var before := Vector2.INF
	for point: Variant in c.list(course, "line", 2, 400):
		if not c.numbers(point, 2, "each point of \"line\""):
			good = false
			break
		var here := Vector2(point[0], point[1])
		if before != Vector2.INF and here.distance_to(before) < 0.5:
			c.say("two points of \"line\" lie on each other at %s" % here)
			good = false
		length += here.distance_to(before) if before != Vector2.INF else 0.0
		before = here
	good = c.number(course, "start", 0.0, 100000.0) and good
	good = c.number(course, "finish", 0.0, 100000.0) and good
	c.number(course, "gate_width", 1.5, 40.0, false)
	if not good or length == 0.0:
		return
	if course.finish <= course.start + 10.0 or course.finish > length + 1.0:
		c.say("\"finish\" must lie at least 10 m behind \"start\" and on the line, which is %d m long" % int(length))
	var last: float = course.start
	for gate: Variant in c.list(course, "gates", 0, 200) if course.has("gates") else []:
		if not c.numbers(gate, 2, "each gate [metres along the line, metres aside]"):
			return
		if gate[0] <= last or gate[0] >= course.finish:
			c.say("the gate at %s m must lie behind the one before and in front of the finish" % gate[0])
		last = gate[0]


## Every step can be reached, and from every step some end.
static func _check_ways(quest: Dictionary, c: PackageCheck) -> void:
	var reached: Dictionary = {}
	var open: Array = firsts_of(quest).duplicate()
	for name: String in open:
		reached[name] = true
	while not open.is_empty():
		var name: String = open.pop_back()
		for to: String in ways(quest, name):
			if to != NOTHING and not reached.has(to):
				reached[to] = true
				open.append(to)
	for name: String in quest.steps.keys() + quest.ends.keys():
		if not reached.has(name):
			c.say("nothing ever leads to \"%s\"" % name)
	var leads: Dictionary = {}
	for name: String in quest.ends:
		leads[name] = true
	for round_trip: int in quest.steps.size():
		for name: String in quest.steps:
			if ways(quest, name).any(func(to: String) -> bool: return leads.has(to)):
				leads[name] = true
	# A side thread may end in nothing, but one of the first must reach an end.
	if not firsts_of(quest).any(func(name: String) -> bool: return leads.has(name)):
		c.say("no end can ever be reached from \"first\"")
	for name: String in quest.steps:
		if reached.has(name) and not leads.has(name) and not _can_stop(quest, name):
			c.say("from the step \"%s\" no end can ever be reached" % name)


static func _can_stop(quest: Dictionary, name: String) -> bool:
	var seen: Dictionary = {name: true}
	var open: Array = [name]
	while not open.is_empty():
		for to: String in ways(quest, open.pop_back()):
			if to == NOTHING:
				return true
			if not seen.has(to):
				seen[to] = true
				open.append(to)
	return false


## Where a step can lead; an end leads nowhere.
static func ways(quest: Dictionary, name: String) -> Array[String]:
	var found: Array[String] = []
	if quest.steps.has(name):
		found.assign(kinds[quest.steps[name].do].call(&"targets", quest.steps[name]))
	return found


## For the steps: this outcome is written down and leads somewhere that exists.
static func check_way(step: Dictionary, outcome: String, quest: Dictionary, c: PackageCheck) -> void:
	if c.text(step, outcome) and step[outcome] != NOTHING:
		var steps: Variant = quest.get("steps")
		var ends: Variant = quest.get("ends")
		if not (steps is Dictionary and steps.has(step[outcome]) or ends is Dictionary and ends.has(step[outcome])):
			c.say("\"%s\" leads to \"%s\", but there is no step and no end with this name" % [outcome, step[outcome]])


static func vector(pair: Array) -> Vector2:
	return Vector2(pair[0], pair[1])
