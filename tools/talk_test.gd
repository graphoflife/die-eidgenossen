extends Node
## Open tools/talk_test.tscn (Entlebuch), _lucerne, _1950, _valley, _places or _places_2 and press F6; also works with --headless --fixed-fps 60.
## Goes to everybody in `places`, speaks to them with the button, and checks that
## they turn, look, answer, go on, say goodbye and return to what they did.
## Also checks the files: every line complete, every deed answered everywhere.

## Place, year, season, hour.
const VISITS: Array = [
	[&"entlebuch_1478", 1478, &"spring", 10.0], [&"lucerne_1478", 1478, &"spring", 11.0], [&"entlebuch_pass_1478", 1478, &"summer", 10.0],
	[&"goldau_1478", 1478, &"spring", 10.0], [&"goldau_1807", 1807, &"summer", 11.0], [&"ranft_1478", 1478, &"spring", 10.0],
	[&"ruetli_1291", 1291, &"summer", 19.5], [&"lucerne_1950", 1950, &"summer", 14.0],
	[&"valley", 1478, &"summer", 10.0]]
const FEELINGS: Array[String] = ["calm", "listening", "glad", "laughing", "angry", "sad", "surprised", "afraid", "worried", "doubtful", "pain", "tired"]
const DEEDS: Array[String] = ["hit", "saw_hit", "bumped", "halberd", "weapon", "rides", "wet", "frozen", "again", "death_now", "death_later"]
const LONGEST: int = 125

## In a crowd above this size only every third talk is heard to the end; everybody must still answer.
const CROWD: int = 26
## Only these, by number in VISITS; empty = all.
@export var only: Array[int] = []

var _main: Node
var _player: Player
var _talking: Talking
var _failures: int = 0
var _heard: Array[Dictionary] = []
var _heard_from: Array[Talker] = []


func _ready() -> void:
	Weather.auto_change = false
	DayClock.running = false
	_test_files()
	for i: int in VISITS.size():
		if only.is_empty() or only.has(i):
			await _visit(VISITS[i])
	print("talk test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _check(what: String, good: bool, detail: String = "") -> void:
	print("%s  %s  %s" % ["ok  " if good else "FAIL", what, detail])
	_failures += 0 if good else 1


func _frames(count: int) -> void:
	for i: int in count:
		await get_tree().process_frame


# --- Files --------------------------------------------------------------------

func _test_files() -> void:
	var ids: Dictionary = {}
	var bad := PackedStringArray()
	var sentences: int = 0
	for line: Dictionary in TalkLines.all():
		var parts: Array[Dictionary] = [line]
		parts.assign(parts + (line.get("then", []) as Array))
		for answer: Dictionary in line.get("answers", []):
			parts.append(answer.reply)
			if not HandSigns.SECONDS.has(StringName(answer.sign)) or answer.de == "" or answer.en == "":
				bad.append("%s: answer %s" % [line.id, answer.sign])
		if (line.get("answers", []) as Array).size() > 3:
			bad.append("%s: more than three answers" % line.id)
		for part: Dictionary in parts:
			sentences += 1
			for field: String in ["id", "speaker", "gsw", "de", "en"]:
				if str(part.get(field, "")) == "":
					bad.append("%s has no %s" % [part.get("id", "?"), field])
			if not part.has("reviewed") or not FEELINGS.has(part.get("feeling", "")):
				bad.append("%s: feeling or reviewed" % part.id)
			if ids.has(part.id):
				bad.append("twice: %s" % part.id)
			if str(part.gsw + part.de).contains("ß") or str(part.gsw).length() > LONGEST:
				bad.append("ß or too long: %s" % part.id)
			ids[part.id] = true
	_check("all lines are complete", bad.is_empty(), "%d lines, %d sentences. %s" % [TalkLines.all().size(), sentences, ", ".join(bad)])


# --- People ---------------------------------------------------------------------

func _visit(visit: Array) -> void:
	WorldTime.use(visit[1])
	Season.use(visit[2])
	_main = (load(Journey.scene_of(visit[0])) as PackedScene).instantiate()
	add_child(_main)
	_player = _main.get_node("Player")
	_talking = _player.get_node("Talking")
	_talking.said.connect(func(line: Dictionary, who: Talker) -> void:
		_heard.append(line)
		_heard_from.append(who))
	DayClock.set_hours(visit[3])
	Weather.jump_to(&"clear")
	await _frames(30)
	var people: Array = get_tree().get_nodes_in_group(Talker.GROUP)
	var silent := PackedStringArray()
	var turned_away := PackedStringArray()
	var repeated := PackedStringArray()
	var stuck := PackedStringArray()
	var different: Dictionary = {}
	var number: int = 0
	for one: Talker in people:
		number += 1
		var name_of: String = "%s %s" % [one.trade, one.age]
		if not await _speak_to(one):
			silent.append(name_of + str(one.figure.global_position.snappedf(1.0)))
			continue
		var facing: float = _off(one)
		if facing > 1.25:
			turned_away.append("%s %.1f" % [name_of, facing])
		if people.size() > CROWD and number % 3 != 0:
			_talking.stop()
			continue
		var ids: Array[String] = []
		for i: int in 14:
			if _talking.who == null:
				break
			await _next_word()
		for line: Dictionary in _heard:
			if ids.has(line.id):
				repeated.append(line.id)
			ids.append(line.id)
			different[line.id] = true
		if _talking.who != null or one.is_busy():
			stuck.append(name_of)
			_talking.stop()
	_check("%s: everybody answers" % visit[0], silent.is_empty() and not people.is_empty(), "%d people, silent: %s" % [people.size(), ", ".join(silent)])
	_check("%s: they look at the player" % visit[0], turned_away.is_empty(), ", ".join(turned_away))
	_check("%s: nobody repeats a line in one talk" % visit[0], repeated.is_empty(), "%d different ones heard. %s" % [different.size(), ", ".join(repeated)])
	_check("%s: a press to go on draws no weapon and is no jump" % visit[0], not _player.gear.drawn and _player.velocity.y < 1.0, "")
	_check("%s: every talk comes to an end" % visit[0], stuck.is_empty(), ", ".join(stuck))
	if not people.is_empty():
		await _test_waiting(people)
		_test_deeds(visit[0], people)
		await _test_return(people)
		await _test_death(people)
	_measure(people)
	_main.queue_free()
	await _frames(4)


## Goes to them, looks at them, presses the button.
func _speak_to(one: Talker) -> bool:
	_heard.clear()
	_heard_from.clear()
	for attempt: int in 3:
		var at: Vector3 = _place_of(one)
		var from := Vector3(sin(attempt * 2.1), 0, cos(attempt * 2.1)) * 1.7
		_player.velocity = Vector3.ZERO
		_player.global_position = at + from + Vector3.UP * 0.05
		_player.get_node("CameraRig").set("yaw", atan2(from.x, from.z))
		_player.get_node("CameraRig").call("snap")
		await _frames(5)
		# The crowd is dense: ask for this one if somebody else stands in front.
		if _talking.nearest() != one:
			if not one.can_talk():
				await _frames(20)
				continue
			_talking.begin(one)
		else:
			await _press(&"interact")
		if not _heard.is_empty() and _heard_from[0] == one:
			await _frames(28)
			return true
		_talking.stop()
	return false


## Who was never drawn yet has no place of their own.
func _place_of(one: Talker) -> Vector3:
	var folk: Node = one.figure.get_parent()
	if "_walkers" in folk:
		for walker: Variant in folk.get("_walkers"):
			if walker.talker == one:
				return folk.call("_floor", walker.place)
	return one.figure.global_position


func _press(action: StringName) -> void:
	Input.action_press(action)
	await _frames(2)
	Input.action_release(action)
	await _frames(1)


## Nothing goes by itself: the same line stands there after a long time.
func _test_waiting(people: Array) -> void:
	for one: Talker in people:
		if not one.can_talk() or not await _speak_to(one):
			continue
		var line: String = str(_talking.line.id)
		await _frames(1800)
		_check("a line waits for the player", _talking.who == one and str(_talking.line.id) == line and Prompt.is_written(), line)
		await _test_no_blow(one)
		_talking.stop()
		return


## With the sword in the hand the button that strikes only goes on, also at the last line.
func _test_no_blow(one: Talker) -> void:
	_talking.stop()
	_player.gear.choose(&"sword")
	_player.gear.draw()
	await _frames(40)
	var wielding := _player.skill as Wielding
	_talking.begin(one)
	await _frames(5)
	var struck: bool = false
	var presses: int = 0
	while _talking.who != null and presses < 30:
		presses += 1
		await _press(&"use")
		for i: int in 12:
			await _frames(1)
			struck = struck or wielding == null or wielding.play.striking()
	_check("going on with the sword drawn is no blow", wielding != null and not struck and _talking.who == null, "%d presses" % presses)
	await _press(&"use")
	await _frames(4)
	_check("after the talk it strikes again", wielding != null and wielding.play.striking(), "")
	await _frames(60)
	_player.put_away()
	await _frames(20)


func _next_word() -> void:
	# The first press writes the line out, the next one goes on.
	if not Prompt.is_written():
		await _press([&"interact", &"use", &"jump"].pick_random())
	await _frames(2)
	if _talking.who == null:
		return
	if _talking._answers != null:
		await _frames(26)
		await _press([&"move_back", &"move_forward"].pick_random())
	await _press(&"interact")


## Between where head and body point and where the player stands, radians.
## Who sits keeps the body where it is and turns the head as far as it goes.
func _off(one: Talker) -> float:
	var body: float = angle_difference(one.figure.global_rotation.y, one.turn_to_partner(one.figure.global_position)) if one.is_busy() else 0.0
	if one.figure.get_parent() is QuietPerson:
		body = 0.0 if absf(body) > 2.6 else clampf(body, -1.2, 1.2)
		return absf(one.figure.motion.look_at.x - body) if body != 0.0 else 0.0
	return absf(angle_difference(one.figure.motion.look_at.x, body))


## For whatever the player has done there is a word, whoever is asked.
func _test_deeds(place: StringName, people: Array) -> void:
	var missing: Dictionary = {}
	for one: Talker in people:
		var moment: Dictionary = TalkMoment.of(_player, one)
		for deed: String in DEEDS:
			moment.deed = [deed] as Array[String]
			var none: Array[String] = []
			var found: Dictionary = TalkLines.pick("say", moment, none)
			if found.is_empty() or (TalkLines.GRAVE.has(deed) and not str(found.when.get("deed", "")).contains(deed)):
				missing[deed] = true
			if TalkLines.pick("bye", {place = moment.place, year = moment.year, hour = moment.hour, season = moment.season, weather = [], spot = [], trade = moment.trade, age = moment.age, woman = moment.woman, deed = [], free = true}, none).is_empty():
				missing["bye"] = true
	_check("%s: a word for every deed" % place, missing.is_empty(), ", ".join(PackedStringArray(missing.keys())))


## Walkers walk on afterwards.
func _test_return(people: Array) -> void:
	var folk: Node = (people[0] as Talker).figure.get_parent()
	if not "_walkers" in folk:
		return
	var moved: int = 0
	var walkers: Array = folk.get("_walkers").filter(func(w: Variant) -> bool: return w.group == Vector2.INF)
	var before: Array = walkers.map(func(w: Variant) -> Vector2: return w.place)
	_player.global_position += Vector3(0, 40, 0)
	_player.set_physics_process(false)
	await _frames(900)
	for i: int in walkers.size():
		moved += int(walkers[i].place.distance_to(before[i]) > 1.0)
	_check("they walk on afterwards", moved > walkers.size() * 0.7, "%d of %d" % [moved, walkers.size()])
	_player.set_physics_process(true)


## Real blows: one word after the first, fear in all who saw the last.
func _test_death(people: Array) -> void:
	var victim: Talker = null
	var witness: Talker = null
	for one: Talker in people:
		if one.age == &"child":
			continue
		for other: Talker in people:
			if other != one and _place_of(one).distance_to(_place_of(other)) < 12.0:
				victim = one
				witness = other
	if victim == null:
		print("--    nobody stands near anybody here: no test of a death")
		return
	await _speak_to(victim)
	_talking.stop()
	_heard.clear()
	Hit.strike(victim.figure, &"sword", 0.5, Vector3.FORWARD, Vector3.INF, _player)
	await _frames(60)
	_talking.begin(victim)
	_check("whoever was hit says so", not _heard.is_empty() and _heard[0].when.get("deed", "") == "hit", str(_heard[0].id) if not _heard.is_empty() else "nothing")
	_talking.stop()
	_heard.clear()
	for i: int in 12:
		Hit.strike(victim.figure, &"sword", 2.0, Vector3.FORWARD, Vector3.INF, _player)
		await _frames(3)
	_check("the dead do not talk", victim.is_down() and not victim.can_talk())
	var cried: bool = not _heard.is_empty() and _heard[0].get("kind") == "cry"
	_check("whoever saw a death calls for help", cried and witness.lived.has(&"death"), "%d saw it" % people.filter(func(one: Talker) -> bool: return one.lived.has(&"death")).size())
	_heard.clear()
	_talking.begin(witness)
	var now: String = str(_heard[0].id) if not _heard.is_empty() else ""
	_talking.stop()
	Deeds.now += Deeds.SHOCK + 5.0
	_heard.clear()
	_talking.begin(witness)
	var later: String = str(_heard[0].id) if not _heard.is_empty() else ""
	_talking.stop()
	_check("they are afraid, and later cold", now.begins_with("death_now") and later.begins_with("death_later"), now + ", " + later)


func _measure(people: Array) -> void:
	var began: int = Time.get_ticks_usec()
	for i: int in 200:
		_talking.nearest()
	var each: float = (Time.get_ticks_usec() - began) / 200.0
	began = Time.get_ticks_usec()
	for i: int in 50:
		TalkLines.pick("say", TalkMoment.of(_player, people[0]), [] as Array[String])
	print("cost  looking for somebody %.0f us a frame, choosing a line %.0f us" % [each, (Time.get_ticks_usec() - began) / 50.0])
