class_name SmallLife
extends Node3D
## All animals of a place. Creates every kind, tells them once per frame what
## the world is like, and lets them live. Who they are: scripts/life/life_cast.gd.

## Share of the animals on each graphics level.
const SHARES: Dictionary = {&"low": 0.5, &"medium": 0.8, &"high": 1.0, &"very_high": 1.0}

## Longer frames are lived in several steps, so nobody runs past a burrow or
## through a wall when the picture stutters. Seconds.
@export var longest_step: float = 0.05
## In a frame longer than this many steps the animals simply do less: living
## through all of it would make the next frame long as well.
@export var most_steps: int = 3
## Time per picture in which animals take their places where one arrives, milliseconds.
@export var arrive_ms: float = 2.0
## All animals together should not take longer in one picture, milliseconds: else fewer kinds have their turn.
@export var most_ms: float = 4.0
@export var mayflies: int = 70
@export var moths: int = 7

const PASSING_TURNS: int = 4

var kinds: Dictionary = {}
var sense := Surroundings.new()
var sounds := LifeSounds.new()

## Those that have not taken their places yet.
var _to_come: Array[LifeKind] = []
## The windows for the moths are looked for last, in a picture of their own.
var _seeks_windows: bool = false
var _marks := WaterMarks.new()
var _tracks := HareTracks.new()
var _traces := AnimalTraces.new()
var _singers := TreeSingers.new()
var _flowers: FlowerSpots
var _perches: Perches
var _swarms: Array[InsectSwarm] = []
var _turn: int = 0
var _turns: int = 1
var _took_ms: float = 0.0
## Where the next picture goes on when this one had no time for all kinds.
var _first: int = 0


static func share() -> float:
	return SHARES.get(Quality.level, 1.0)


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	add_child(_marks)
	_tracks.sense = sense
	add_child(_tracks)
	add_child(sounds)
	add_child(_singers)
	Ahead.listen(Season.changed, _on_season_changed)
	_singers.sense = sense
	_singers.sounds = sounds
	_flowers = FlowerSpots.new(get_node_or_null("../Flowers"))
	_perches = Perches.new(get_parent())
	kinds = LifeCast.make(sense.shape, _perches, _flowers)
	for id: StringName in kinds:
		var kind: LifeKind = kinds[id]
		kind.name = String(id).to_pascal_case()
		kind.sense = sense
		kind.sounds = sounds
		kind.marks = _marks
		add_child(kind)
		kind.prepare()
	Sounds.prepare(_voices())
	_add_swarm({where = InsectSwarm.Where.WATER, count = mayflies})
	_traces.name = &"Traces"
	_traces.sense = sense
	add_child(_traces)
	_traces.prepare()
	_traces.places.eaves = _perches.eaves()
	# Dusk moths need warm light; the hamlet and the town have it.
	_add_swarm({where = InsectSwarm.Where.WINDOW, count = moths, insect_size = 0.013, color = Color(0.62, 0.52, 0.38), box = Vector3(0.6, 0.6, 0.6), from_hour = 18.9, until_hour = 4.5})


## Everything that may be heard in this place.
func _voices() -> Array[StringName]:
	var ids: Array[StringName] = [&"life_plop", &"life_frog", &"life_gull", &"life_raven"]
	for kind: LifeKind in kinds.values():
		var voice: Variant = kind.get(&"voice")
		if voice != null and voice != &"":
			ids.append("life_" + voice)
	for singer: Dictionary in TreeSingers.SINGERS:
		ids.append("life_" + singer.id)
	for wings: StringName in [&"small", &"pigeon", &"big", &"water", &"small_flock", &"pigeon_flock"] as Array[StringName]:
		ids.append(LifeSounds.wings_of(wings))
	return ids


func _add_swarm(values: Dictionary) -> void:
	var swarm := InsectSwarm.new()
	for key: StringName in values:
		swarm.set(key, values[key])
	swarm.sense = sense
	add_child(swarm)
	_swarms.append(swarm)


func _on_season_changed(_id: StringName) -> void:
	sense.arrive_again()


func _exit_tree() -> void:
	if Ahead.next_stands:
		return
	LifeCast.forget()
	Sounds.forget_prepared()
	TreeWood.forget()


func _process(delta: float) -> void:
	if not sense.update(self, delta):
		return
	_flowers.refresh(sense.eye)
	# Whoever rushes past does not see them all: each kind has its turn every few pictures. The same where the
	# computer is busy: catching up in a long picture made the next one longer still.
	var began: int = Time.get_ticks_usec()
	_turns = clampi(_turns * 2 if _took_ms > most_ms else _turns - 1, PASSING_TURNS if Passing.is_on(get_tree()) else 1, PASSING_TURNS)
	var turns: int = _turns
	_turn += 1
	var steps: int = clampi(ceili(delta / longest_step), 1, most_steps) if turns == 1 else 1
	var arrived: bool = sense.arrived
	if arrived:
		_to_come.assign(kinds.values())
		for kind: LifeKind in _to_come:
			kind.comes_anew()
	sense.arrived = false
	var all: Array = kinds.values()
	var until: int = began + int(most_ms * 1500.0)
	for i: int in steps:
		for k: int in all.size():
			var number: int = (_first + k) % all.size()
			if (number + _turn + 1) % turns == 0 and not all[number] in _to_come:
				(all[number] as LifeKind).live(minf(delta / steps * turns, longest_step))
			if Time.get_ticks_usec() > until:
				_first = (number + 1) % all.size()
				break
		if Time.get_ticks_usec() > until:
			break
	_come_in(minf(delta, longest_step))
	sense.arrived = arrived
	for swarm: InsectSwarm in _swarms:
		swarm.live(delta)
	_marks.live(delta)
	_tracks.live(delta)
	_traces.live(delta)
	_singers.live(delta)
	sounds.live(delta)
	_took_ms = (Time.get_ticks_usec() - began) / 1000.0


## Everybody has taken their place since one arrived.
func has_come() -> bool:
	return _to_come.is_empty() and not sense.arrived


## Kind after kind takes its places, a few in each picture: all at once would stop it.
func _come_in(delta: float) -> void:
	if _to_come.is_empty():
		if _seeks_windows:
			_seeks_windows = false
			_swarms[1].windows = _find_windows(get_parent())
		return
	_seeks_windows = true
	sense.arrived = true
	var end: int = Time.get_ticks_usec() + int(arrive_ms * 1000.0)
	while not _to_come.is_empty() and Time.get_ticks_usec() < end:
		_to_come[0].take_places(end)
		_to_come[0].live(delta)
		if _to_come[0].still_to_come > 0:
			return
		_to_come.pop_front()


## Windows of the log houses that glow in the evening.
func _find_windows(from: Node) -> Array[Node]:
	var found: Array[Node] = []
	for window: Node in get_tree().get_nodes_in_group(WindowGlow.GROUP):
		if from.is_ancestor_of(window):
			found.append(window)
	return found
