extends Node
## The inhabitants of the valley town: a robot walks all their ways, then the clock runs
## through a day (folk_test_day), a quest and rain send them in (folk_test_quest), everything strikes at the children (folk_test_children).
## Open one of the scenes, press F6; also with --headless --fixed-fps 60.

enum Part {WAYS, DAY, CHILDREN, QUEST}

@export var part: Part = Part.WAYS

const PEOPLE: int = 16
const NEAR: float = 0.6
const PATIENCE: int = 30
## Nobody stands nearer to these than so many metres, see the closed road.
const KEPT_CLEAR: float = 6.0

var _robot := CheckRobot.new()
var _shape: TerrainShape
var _crowd: FolkCrowd
var _failures: int = 0
var _walked: Dictionary = {}


func _ready() -> void:
	var valley: Node = (load("res://scenes/valley.tscn") as PackedScene).instantiate()
	add_child(valley)
	_shape = TerrainShape.shared()
	_crowd = valley.get_node("World/People")
	add_child(_robot)
	# Never the season somebody chose in the settings.
	Season.use(&"summer")
	Weather.auto_change = false
	DayClock.running = false
	for i: int in 10:
		await get_tree().physics_frame
	var places := TownPlaces.new(_crowd.places_file)
	_check("everybody is there", _crowd.people.size() == PEOPLE, "%d of %d" % [_crowd.people.size(), PEOPLE])
	match part:
		Part.WAYS:
			# The cart moves with its hand; it is no part of the way.
			for person: FolkPerson in _crowd.people:
				if person.cart != null:
					_robot.add_collision_exception_with(person.cart)
			_places_are_clear(places)
			_ways(places)
			await _cost()
		Part.DAY:
			await _day()
		Part.QUEST:
			await _quest()
		Part.CHILDREN:
			await _children()
	print("folk test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _places_are_clear(places: TownPlaces) -> void:
	var end: Array = places.find("empty_house").path[-2]
	var near := PackedStringArray()
	for thing: Dictionary in places.things:
		if HeavyThings.ROOM.has(thing.kind):
			for clear: Vector2 in [Vector2(end[0], end[1]), ValleyPlan.point(&"powder_store")]:
				if clear.distance_to(Vector2(thing.at[0], thing.at[1])) < KEPT_CLEAR:
					near.append(thing.kind)
	var heavy: Array[Node] = get_tree().get_nodes_in_group(HeavyThing.GROUP)
	var sunk: int = heavy.filter(func(one: HeavyThing) -> bool: return one.global_position.y < _shape.height_at(one.global_position.x, one.global_position.z)).size()
	_check("heavy things stand on the land", heavy.size() == 13 and sunk == 0, "%d, %d sunk" % [heavy.size(), sunk])
	var taken: Dictionary = {}
	for person: Dictionary in places.people:
		for stop: Dictionary in person.day:
			for clear: Vector2 in [Vector2(end[0], end[1]), ValleyPlan.point(&"powder_store")]:
				if stop.act != "home" and clear.distance_to(Vector2(stop.at[0], stop.at[1])) < KEPT_CLEAR:
					near.append(person.name)
			if stop.act != "home":
				var hour: String = "%s %s" % [stop.from, stop.at]
				if taken.has(hour):
					near.append("%s and %s at %s" % [person.name, taken[hour], stop.at])
				taken[hour] = person.name
	_check("nobody stands where the story needs room, nor in another", near.is_empty(), ", ".join(near))


func _ways(places: TownPlaces) -> void:
	for person: Dictionary in places.people:
		var stuck := PackedStringArray()
		for stop: Dictionary in person.day:
			for key: String in ["way", "back"]:
				if stop.has(key) and not _walked.has(str(stop[key])):
					_walked[str(stop[key])] = true
					# The last steps in an inn lead between benches.
					var line: PackedVector2Array = TownPlaces._points(stop[key])
					line = _without_hall(line, places.find(person.home))
					if stop.act == "inn":
						line = line.slice(0, -1) if key == "way" else line.slice(1)
					elif key == "way" and line.size() > 4 and _starts_at_seat(line[0], places):
						line = line.slice(1)
					stuck.append_array(_try(line, "%s %s" % [stop.act, key]))
		_check("%s gets everywhere" % person.name, stuck.is_empty(), "; ".join(stuck))


## A dark hall is only to look at: there the house is solid.
func _without_hall(line: PackedVector2Array, home: Dictionary) -> PackedVector2Array:
	if not home.has("hall"):
		return line
	var door := Vector2(home.door[0], home.door[2])
	if line[0].distance_to(door) < FolkStops.HALL + 0.05 and line[1].distance_to(door) < 0.1:
		line = line.slice(1)
	if line[-1].distance_to(door) < FolkStops.HALL + 0.05 and line[-2].distance_to(door) < 0.1:
		line = line.slice(0, -1)
	return line


func _starts_at_seat(at: Vector2, places: TownPlaces) -> bool:
	var middle: Array = places.find("inn").room.middle
	return at.distance_to(Vector2(middle[0], middle[2])) < 5.0


func _try(line: PackedVector2Array, id: String) -> PackedStringArray:
	var found := PackedStringArray()
	var start: Vector3 = _shape.on_ground(line[0])
	if not _robot.put(start) and not _robot.put(start + Vector3.UP * 0.5) and not _robot.put(_shape.on_ground(line[1])):
		return PackedStringArray(["%s: no room at %s" % [id, line[0]]])
	for goal: Vector2 in line:
		var best: float = INF
		var waits: int = 0
		_robot.held_by = null
		while waits < PATIENCE:
			var left: Vector2 = goal - _robot.flat()
			if left.length() <= NEAR:
				break
			waits = 0 if left.length() < best - 0.02 else waits + 1
			best = minf(best, left.length())
			_robot.stride(left.normalized())
		if waits >= PATIENCE:
			var node := _robot.held_by as Node
			found.append("%s: held at %s on the way to %s by %s" % [id, _robot.flat().snappedf(0.1), goal, "nothing" if node == null else String(node.get_path()).get_slice("/World/", 1)])
			return found
	return found


func _day() -> void:
	DayClock.set_hours(10.0)
	await _pass(1.0)
	var out: Array = _crowd.people.filter(func(p: FolkPerson) -> bool: return not p.is_indoors())
	var smith: FolkPerson = _person("Smith")
	_check("the smith stands in the forge, on its floor", absf(smith.figure.position.y - float(smith.here().floor)) < 0.05 or not smith.figure.visible, "%.2f" % smith.figure.position.y)
	_check("in the morning they are at work", out.size() == PEOPLE and out.all(func(p: FolkPerson) -> bool: return p.has_arrived()), "%d out of doors" % out.size())
	DayClock.running = true
	DayClock.set_hours(11.95)
	var town := get_tree().get_first_node_in_group(KitTown.GROUP) as KitTown
	var opened: Dictionary = {}
	var stood_in_door := PackedStringArray()
	# Doors are only opened for people one can see.
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	player.global_position = _shape.on_ground(Vector2(-3.0, -11.0))
	var was_out: Dictionary = {}
	for i: int in 55 * 60:
		await get_tree().process_frame
		for house: String in ["baker", "weaver", "cooper"]:
			opened[house] = maxf(opened.get(house, 0.0), absf(town.doors[house].rotation.y))
		for person: FolkPerson in _crowd.people:
			# Whoever vanishes does so behind a shut door.
			if was_out.get(person, false) and not person.figure.visible and person.is_indoors() and town.doors.has(person.home) and town.doors[person.home].is_visible_in_tree() and absf(town.doors[person.home].rotation.y) > 0.9:
				stood_in_door.append(person.figure.name)
			was_out[person] = person.figure.visible
	# Shut, the leaf fills its hole; else one would look into the dark.
	var askew := PackedStringArray()
	for house: String in town.doors:
		var leaf := town.doors[house] as KitDoor
		if leaf != null:
			var box: AABB = (leaf.get_child(0) as MeshInstance3D).get_aabb()
			var spot: Vector3 = (leaf.get_child(0) as MeshInstance3D).position + box.get_center()
			if absf(spot.x - leaf.width * 0.5) > 0.1 or absf(spot.z) > 0.1 or absf(box.size.x - leaf.width) > 0.1:
				askew.append(house)
	_check("every leaf hangs in its door", askew.is_empty() and town.doors.size() >= 12, "%d doors, %s" % [town.doors.size(), ", ".join(askew)])
	_check("doors open for them", opened.values().all(func(angle: float) -> bool: return angle > 0.9), "%s" % [opened])
	_check("nobody vanishes in an open door", stood_in_door.is_empty(), ", ".join(stood_in_door))
	_check("and close again", ["baker", "cooper"].all(func(house: String) -> bool: return absf(town.doors[house].rotation.y) < 0.2), "")
	DayClock.running = false
	out = _crowd.people.filter(func(p: FolkPerson) -> bool: return p.is_indoors())
	_check("at noon they walk home", out.size() >= 13, "%d of them are in" % out.size())
	DayClock.set_hours(19.5)
	await _pass(1.0)
	var guests: Array = _crowd.people.filter(func(p: FolkPerson) -> bool: return p.act() == "inn")
	_check("in the evening some sit in the inn", guests.size() == 5, "%d" % guests.size())
	var hand: FolkPerson = _person("MillHand")
	var cart := Vector2(hand.cart.position.x, hand.cart.position.z)
	_check("the cart waits where the last trip ended", cart.distance_to(hand.last_trip()) < 2.0 and hand.act() == "inn", "%.1f m off" % cart.distance_to(hand.last_trip()))
	for id: String in ["Smith", "Miller"]:
		_check("%s is at home by the evening" % id, _person(id).is_indoors(), "")
	for season: StringName in Season.SHARES:
		Season.use(season)
		var counts: Array[int] = []
		for hour: float in [10.0, 12.5, 19.5]:
			DayClock.set_hours(hour)
			await _pass(0.5)
			counts.append(_crowd.people.filter(func(p: FolkPerson) -> bool: return not p.is_indoors()).size())
		_check("the same day in %s" % season, str(counts) == str([PEOPLE, 0, 5]), "out at 10, 12.30 and 19.30: %s" % [counts])
	Season.use(&"summer")
	DayClock.set_hours(23.0)
	await _pass(1.0)
	_check("at night the street is empty", _crowd.people.all(func(p: FolkPerson) -> bool: return p.is_indoors() and (not p.figure.visible or p.here().has("room"))), "")


func _quest() -> void:
	DayClock.set_hours(10.0)
	await _pass(1.0)
	TownStates.people(&"valley", "indoors")
	TownStates.people(&"valley", "indoors")
	await _pass(75.0)
	_check("a quest sends everybody indoors", _crowd.people.all(func(p: FolkPerson) -> bool: return p.is_indoors()), "%d out" % _crowd.people.filter(func(p: FolkPerson) -> bool: return not p.is_indoors()).size())
	DayClock.set_hours(21.3)
	await _pass(1.0)
	DayClock.set_hours(8.0)
	await _pass(1.0)
	_check("also when the clock jumps", _crowd.people.all(func(p: FolkPerson) -> bool: return p.is_indoors()), "")
	TownStates.forget()
	await _pass(60.0)
	var back: int = _crowd.people.filter(func(p: FolkPerson) -> bool: return not p.is_indoors()).size()
	_check("and lets them out again", back >= 13, "%d out" % back)
	Weather.jump_to(&"rain")
	await _pass(70.0)
	back = _crowd.people.filter(func(p: FolkPerson) -> bool: return not p.is_indoors()).size()
	_check("in heavy rain they go in", back <= 2, "%d still out, rain %.2f" % [back, Weather.current.precipitation])
	Weather.jump_to(&"clear")


## Nothing in the game may hurt a child: every tool, a tool nobody knows, and real things.
func _children() -> void:
	DayClock.set_hours(10.0)
	await _pass(1.0)
	var children: Array = _crowd.people.filter(func(p: FolkPerson) -> bool: return p.figure.look.childlike > 0.3)
	_check("two children play", children.size() == 2 and children.all(func(p: FolkPerson) -> bool: return p.act() == "play"), "%d" % children.size())
	var tools: Array = Hit.FITS.keys()
	for more: StringName in [HeavyThing.TOOL, Carried.THROWN, &"something_new"]:
		if not tools.has(more):
			tools.append(more)
	var hurt := PackedStringArray()
	for tool: StringName in tools:
		for child: FolkPerson in children:
			var hit: Hit = Hit.make(tool, 9.0, Vector3(1, 0, 0.3), child.figure.global_position + Vector3.UP)
			hit.fells = true
			hit.lifts = 6.0
			hit.push = 3.0
			hit.on(child.figure)
		await _pass(0.6)
		for child: FolkPerson in children:
			if not _is_well(child):
				hurt.append("%s by %s" % [child.figure.name, tool])
	_check("no weapon or tool hurts them", hurt.is_empty(), "%d tools, %s" % [tools.size(), ", ".join(hurt)])
	await _pass(10.0)
	_check("struck at, they run home", children.all(func(p: FolkPerson) -> bool: return p.sent), "")
	await _real("a bomb at their feet", children, func(at: Vector3) -> void: Blast.at(_crowd, at, null, 6.0, 3.0), 1.0)
	await _real("a crate thrown at them", children, _throw_crate, 2.5)
	await _real("a car straight at them", children, _drive, 2.5)
	# The same blow does fell a grown person, or the test would prove nothing.
	var smith: FolkPerson = _person("Smith")
	Hit.strike(smith.figure, &"sword", 9.0, Vector3.RIGHT)
	await _pass(1.0)
	_check("a grown person falls by the same blow", not _is_well(smith), "")


func _real(what: String, children: Array, does: Callable, seconds: float) -> void:
	var hurt := PackedStringArray()
	var moved := PackedStringArray()
	for child: FolkPerson in children:
		child.scared = 0.0
		# The clock jumps: both are back at their game.
		DayClock.set_hours(23.0)
		await _pass(0.5)
		if child.figure.blow != null:
			child.figure.blow.get_well()
		DayClock.set_hours(10.0)
		await _pass(0.5)
		child.scared = 0.0
		var from: Vector3 = child.figure.global_position
		does.call(from)
		var most: float = 0.0
		for i: int in int(seconds * 60.0):
			await get_tree().process_frame
			most = maxf(most, 0.0 if child.figure.blow == null else child.figure.blow.held().origin.distance_to(from))
			if not _is_well(child) and not hurt.has(child.figure.name):
				hurt.append(child.figure.name)
		moved.append("%.1f m" % most)
	_check("%s does not hurt them" % what, hurt.is_empty(), "%s; away from the spot: %s" % [", ".join(hurt), ", ".join(moved)])


func _is_well(person: FolkPerson) -> bool:
	var blow: FigureBlow = person.figure.blow
	return blow == null or not blow.is_down() and is_equal_approx(blow.life, FigureBlow.LIFE) and blow.state != FigureBlow.State.STAGGERS


func _throw_crate(at: Vector3) -> void:
	var crate := HeavyThing.new(HeavyThing.Kind.CRATE)
	_crowd.add_child(crate)
	crate.global_position = at + Vector3(-3.5, 1.3, 0)
	crate.linear_velocity = Vector3(9, 0, 0)
	get_tree().create_timer(2.4).timeout.connect(crate.queue_free)


func _drive(at: Vector3) -> void:
	var car := Car.new()
	var guide := Node3D.new()
	car.add_child(guide)
	_crowd.add_child(car)
	car.driver = guide
	var way := Vector3(at.x - 4.45, 0, at.z + 4.75).cross(Vector3.UP).normalized()
	car.global_transform = Transform3D(Basis.looking_at(way), at - way * 14.0 + Vector3.UP * 0.5)
	car.velocity = way * 16.0
	get_tree().create_timer(2.4).timeout.connect(car.queue_free)


## The time their thinking and moving takes, with the player in the middle of the square.
func _cost() -> void:
	DayClock.set_hours(10.0)
	await _pass(1.0)
	_crowd.set_process(false)
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	player.global_position = _shape.on_ground(Vector2(2.0, 4.0))
	await _pass(1.0)
	var took := PackedInt32Array()
	for i: int in 240:
		await get_tree().process_frame
		var from: int = Time.get_ticks_usec()
		_crowd._process(1.0 / 60.0)
		took.append(Time.get_ticks_usec() - from)
	_crowd.set_process(true)
	took.sort()
	print("cost at the well: middle %.2f ms a picture, one in ten above %.2f ms, quickest %.2f ms" % [took[120] / 1000.0, took[216] / 1000.0, took[0] / 1000.0])


func _person(id: String) -> FolkPerson:
	for person: FolkPerson in _crowd.people:
		if person.figure.name == id:
			return person
	return null


func _pass(seconds: float) -> void:
	for i: int in int(seconds * 60.0):
		await get_tree().process_frame


func _check(what: String, good: bool, detail: String) -> void:
	print("%s  %s (%s)" % ["ok    " if good else "FAILED", what, detail])
	if not good:
		_failures += 1
