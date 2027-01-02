class_name QuestRun
extends Node3D
## Plays a quest from a package. Several of its steps can wait side by side, so
## the player may do things in any order; an end stops them all. Added to the
## place by Journey.play(), as the scene of its card. It knows no quest and no
## place; what the steps can do stands in steps/.
##
## Facts are what the player has found out. Steps set them, other steps wait for
## them, and lines of the same package can ask for them, see docs/TALK.md.
## After every step the game remembers where one is.

signal step_began(id: String)
signal ended(id: String)
## The player has found out something new, or done it.
signal learned(fact: String)

## After this hour the time no longer goes on by itself for so many hours.
const HELD_FOR: float = 4.0

## After an end so long until its last words, seconds.
@export var end_pause: float = 4.2

var quest: Dictionary
var state: QuestState
var player: Player
## Its people by name; who died in an earlier visit is not there.
var cast: Dictionary[String, QuietPerson] = {}
var facts: Array[String] = []
## The steps that wait now, by name.
var steps: Dictionary[String, QuestStep] = {}
## The end that was reached, "" = still under way.
var end: String = ""

var _lost: Array[String] = []
## The last words of an end with a last picture have been said.
var _is_told: bool = false
var _things := Node3D.new()


func _ready() -> void:
	quest = Journey.card.quest
	state = QuestState.new(Journey.card.id)
	player = get_tree().get_first_node_in_group(&"player")
	add_child(_things)
	OwnCar.of(player).allowed = quest.get("vehicles", true)
	var before: Dictionary = state.progress()
	if _fits(before):
		_go_on(before)
	else:
		_begin()


func _exit_tree() -> void:
	TownStates.forget()
	Prompt.task = {}
	TalkMoment.known = []


func is_at(id: String) -> bool:
	return steps.has(id) or end == id


# --- Beginning and going on -----------------------------------------------------------

func _begin() -> void:
	if end != "":
		DayClock.set_hours(quest.begins.hour)
		Prompt.reading.forget()
	end = ""
	_is_told = false
	TownStates.forget()
	facts = []
	_lost = []
	_make_known()
	var begins: Dictionary = quest.begins
	if begins.has("at"):
		var at: Vector2 = QuestFile.vector(quest.points[begins.at])
		var to: Vector2 = QuestFile.vector(quest.points[begins.towards]) - at if begins.has("towards") else Vector2.DOWN
		player.put_at(TerrainShape.shared().on_ground(at, 0.05), atan2(-to.x, -to.y))
	_put_things()
	_call_cast()
	for id: String in QuestFile.firsts_of(quest):
		_wait_for(id)


## A newer version of the package may no longer have these steps.
func _fits(before: Dictionary) -> bool:
	return before.get("steps") is Array and not (before.steps as Array).is_empty() and before.get("facts") is Array and before.get("lost") is Array \
			and before.get("at") is Array and (before.at as Array).size() == 3 \
			and (before.steps as Array).all(func(id: Variant) -> bool: return (quest.steps as Dictionary).has(id))


func _go_on(before: Dictionary) -> void:
	facts.assign(before.facts)
	_lost.assign(before.lost)
	_make_known()
	_put_things()
	DayClock.set_hours(float(before.get("hour", quest.begins.hour)))
	player.put_at(Vector3(before.at[0], before.at[1] + 0.05, before.at[2]), float(before.get("yaw", 0.0)))
	_call_cast()
	for id: String in before.steps:
		_wait_for(id)


## All things as the known facts say, anew after every beginning.
func _put_things() -> void:
	remove_child(_things)
	_things.queue_free()
	_things = Node3D.new()
	add_child(_things)
	for id: String in quest.get("things", {}):
		var thing: QuestThing = QuestFile.thing_kinds[quest.things[id].kind].new()
		thing.thing = quest.things[id]
		thing.run = self
		_things.add_child(thing)


## Everybody alive stands where they belong.
func _call_cast() -> void:
	for id: String in quest.get("cast", {}):
		if cast.has(id):
			cast[id].queue_free()
			cast.erase(id)
		if not _lost.has(id) and QuestCast.is_there(quest.cast[id], facts):
			cast[id] = QuestCast.make(quest.cast[id], QuestCast.place_of(quest.cast[id], facts), quest.points)
			add_child(cast[id])


## A new fact brings somebody, or sends them somewhere else.
func _send_cast(fresh: Array) -> void:
	for id: String in quest.get("cast", {}):
		var person: Dictionary = quest.cast[id]
		if _lost.has(id):
			continue
		var where: Dictionary = QuestCast.place_of(person, facts)
		var comes: bool = not cast.has(id) and fresh.has(person.get("on", ""))
		if comes:
			cast[id] = QuestCast.make(person, where, quest.points)
			add_child(cast[id])
		if cast.has(id) and (comes and where.has("from") or where != person and fresh.has(where.on)):
			QuestCast.send(cast[id], where, quest.points, player.global_position)


## The dead are gone for good, and that is a fact too: "miller_dead".
func _count_the_dead() -> void:
	for id: String in cast.keys():
		if cast[id].talker().is_dead():
			lose(id)
		elif _lost.has(id):
			# Far away nobody lies on the ground any more, see FigureBlow.
			cast[id].queue_free()
			cast.erase(id)


## Somebody of the cast is dead, also after the next start.
func lose(id: String) -> void:
	if not _lost.has(id):
		_lost.append(id)
		learn([id + QuestFile.DEAD])


# --- Steps ------------------------------------------------------------------------------

func _wait_for(id: String) -> void:
	if id == QuestFile.NOTHING or steps.has(id) or end != "":
		return
	if quest.ends.has(id):
		_finish(id)
		return
	var step: QuestStep = QuestFile.kinds[quest.steps[id].do].new()
	step.step = quest.steps[id]
	step.run = self
	# Later in the same frame: a step may be over while something still counts on it.
	step.over.connect(func(to: String) -> void: _on_over.call_deferred(id, to), CONNECT_ONE_SHOT)
	steps[id] = step
	add_child(step)
	var about: Dictionary = step.step if step.step.has("text") else quest
	if about != quest or Prompt.task.is_empty() and not quest.get("quiet", false):
		Prompt.task = {text = about.text, text_de = about.text_de}
	step_began.emit(id)


func _on_over(id: String, to: String) -> void:
	if not steps.has(id):
		return
	var old: QuestStep = steps[id]
	steps.erase(id)
	if not old.in_vain:
		learn(old.step.get("sets", []))
	# The old one tidies up before the new one begins.
	remove_child(old)
	old.queue_free()
	_wait_for(to)
	if end == "":
		_remember()


## A thing calls this when the player has done something to it.
func learn(more: Array) -> void:
	var fresh: Array = more.filter(func(fact: String) -> bool: return not facts.has(fact))
	facts.append_array(fresh)
	_make_known()
	_send_cast(fresh)
	for fact: String in fresh:
		learned.emit(fact)
	if not fresh.is_empty() and end == "" and not steps.is_empty():
		_remember()


## "street": whether the inhabitants may be out of doors; the last fact that is known counts.
func _call_people() -> void:
	var now: String = TownStates.PEOPLE[0]
	for fact: String in quest.get("street", {}):
		if facts.has(fact):
			now = quest.street[fact]
	if quest.has("street"):
		TownStates.people(StringName(quest.begins.place), now)


func _make_known() -> void:
	_call_people()
	var package: String = (Journey.card.id as String).get_slice("/", 0)
	TalkMoment.known.assign(facts.map(func(fact: String) -> String: return package + "/" + fact))


func _remember() -> void:
	var at: Vector3 = player.global_position
	var yaw: float = (player.get_node(^"CameraRig") as Node3D).get(&"yaw")
	state.keep("progress", {steps = steps.keys(), facts = facts, lost = _lost, at = [at.x, at.y, at.z], yaw = yaw, hour = DayClock.hours})


# --- Words and ends -----------------------------------------------------------------------

func words(what: Dictionary, field: String) -> String:
	return str(what[field + "_de"]) if Words.is_swiss() else str(what[field])


func tell(text: String) -> void:
	Prompt.read(text)


## The last picture: it gets dark, and some hours later one stands somewhere else.
func _show_later(later: Dictionary) -> void:
	var dark := DarkMoment.new()
	add_child(dark)
	await dark.close()
	learn(later.get("sets", []))
	DayClock.set_hours(later.hour)
	var at: Vector2 = QuestFile.vector(quest.points[later.at])
	var to: Vector2 = QuestFile.vector(quest.points[later.towards]) - at
	player.put_at(TerrainShape.shared().on_ground(at, 0.05), atan2(-to.x, -to.y))
	await dark.open()


func _finish(id: String) -> void:
	end = id
	state.forget_progress()
	for old: QuestStep in steps.values():
		remove_child(old)
		old.queue_free()
	steps.clear()
	ended.emit(id)
	await get_tree().create_timer(end_pause).timeout
	if end == id and quest.ends[id].has("later"):
		await _show_later(quest.ends[id].later)
	if end == id:
		tell(words(quest.ends[id], "text"))
		_is_told = true


## "no_later": a night that is needed does not end while somebody takes their time.
func _hold_time() -> void:
	for fact: String in quest.get("no_later", {}):
		var past: float = fposmod(DayClock.hours - float(quest.no_later[fact]), 24.0)
		if facts.has(fact) and past > 0.0 and past < HELD_FOR:
			DayClock.set_hours(quest.no_later[fact])


## After an end one may begin again, but not before its last picture; Esc leads back to the title.
func _process(_delta: float) -> void:
	_count_the_dead()
	if end == "":
		_hold_time()
	elif quest.ends[end].has("later") and not _is_told:
		return
	if end == "" or not quest.ends[end].get("again", false) or get_tree().paused or Talking.has_button():
		return
	Prompt.offer("Once more", &"interact")
	if Input.is_action_just_pressed(&"interact"):
		_begin()
