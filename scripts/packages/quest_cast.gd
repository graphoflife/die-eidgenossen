class_name QuestCast
extends RefCounted
## The people of a quest: they stand at their points and can be spoken to. Clothes
## and faces come from the same kinds as the people of the town; the same `seed`
## always gives the same person. Facts bring them, and send them to other points.

## Somebody walks where one could see it; from further away they are simply there, metres.
const SEEN: float = 70.0
## Whoever is sent hurries, times the usual pace.
const HURRY: float = 1.5


static func kinds() -> Array:
	return TownPeople.Kind.keys().map(func(kind: String) -> String: return kind.to_lower())


static func check(person: Dictionary, quest: Dictionary, c: PackageCheck) -> void:
	c.only(person, ["kind", "at", "towards", "seed", "ruddy", "lantern", "on", "from", "moves"] as Array[String])
	c.one_of(person, "kind", kinds())
	c.number(person, "seed", 0, 1000000, false)
	c.number(person, "ruddy", 0.0, 2.0, false)
	if person.has("lantern") and not person.lantern is bool:
		c.say("\"lantern\" is true or false")
	_check_place(person, quest, c)
	if person.has("on"):
		c.one_of(person, "on", QuestFile.facts(quest))
	for move: Variant in c.list(person, "moves", 1, 10) if person.has("moves") else []:
		if not move is Dictionary:
			c.say("each of \"moves\" is an object { ... }")
			continue
		c.only(move, ["on", "at", "towards", "from"] as Array[String])
		c.one_of(move, "on", QuestFile.facts(quest))
		_check_place(move, quest, c)


static func _check_place(what: Dictionary, quest: Dictionary, c: PackageCheck) -> void:
	c.one_of(what, "at", QuestFile.names(quest, "points"))
	c.one_of(what, "towards", QuestFile.names(quest, "points"))
	c.one_of(what, "from", QuestFile.names(quest, "points"), false)


static func is_there(person: Dictionary, facts: Array[String]) -> bool:
	return not person.has("on") or facts.has(person.on)


## Where somebody belongs now: the last of their moves whose fact is known, or their first place.
static func place_of(person: Dictionary, facts: Array[String]) -> Dictionary:
	var found: Dictionary = person
	for move: Dictionary in person.get("moves", []):
		if facts.has(move.on):
			found = move
	return found


static func make(person: Dictionary, where: Dictionary, points: Dictionary) -> QuietPerson:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(person.get("seed", 1))
	var one := QuietPerson.new()
	one.look = TownPeople.dress(TownPeople.Kind[(person.kind as String).to_upper()], rng)
	one.look.ruddy = person.get("ruddy", one.look.ruddy)
	one.look.carries = FigureLook.Carries.NOTHING
	one.trade = StringName(person.kind)
	one.pose = QuietPerson.Pose.FOLDED_HANDS
	one.bowed = 4.0
	# A quest does not wait until somebody has slept.
	one.from_hour = -1.0
	one.until_hour = 25.0
	one.transform = _stand(where, "at", points)
	if person.get("lantern", false):
		one.add_child(HungLantern.new())
	return one


static func _stand(where: Dictionary, field: String, points: Dictionary) -> Transform3D:
	var at: Vector2 = QuestFile.vector(points[where[field]])
	var to: Vector2 = QuestFile.vector(points[where.towards]) - at
	return Transform3D(Basis(Vector3.UP, atan2(-to.x, -to.y)), TerrainShape.shared().on_ground(at))


## To a new place, on foot where the player could see it. `from` is for those who are further
## away than that: whoever is nearer already goes on from where they are.
static func send(one: QuietPerson, where: Dictionary, points: Dictionary, seen_from: Vector3) -> void:
	var to: Transform3D = _stand(where, "at", points)
	if where.has("from"):
		var from: Transform3D = _stand(where, "from", points)
		var blow: FigureBlow = one.talker().figure.blow if one.is_inside_tree() else null
		var now: Vector3 = blow.held().origin if blow != null else Vector3.INF
		if now.distance_to(to.origin) > from.origin.distance_to(to.origin):
			if blow != null:
				blow.get_well()
			one.transform = from
	if seen_from.distance_to(to.origin) < SEEN:
		var figure: Figure = one.talker().figure
		figure.wake()
		figure.blow.walks_after(HURRY)
	one.transform = to
