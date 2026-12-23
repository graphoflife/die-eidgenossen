class_name SmallLife
extends Node3D
## All animals of a place. Creates every kind, tells them once per frame what
## the world is like, and lets them live. Who they are: scripts/life/life_cast.gd.

## Share of the animals on each graphics level.
const SHARES: Dictionary = {&"low": 0.5, &"medium": 0.8, &"high": 1.0}

## Longer frames are lived in several steps, so nobody runs past a burrow or
## through a wall when the picture stutters. Seconds.
@export var longest_step: float = 0.05
@export var most_steps: int = 10
@export var mayflies: int = 70
@export var moths: int = 7

var kinds: Dictionary = {}
var sense := Surroundings.new()
var sounds := LifeSounds.new()

var _marks := WaterMarks.new()
var _tracks := HareTracks.new()
var _traces := AnimalTraces.new()
var _singers := TreeSingers.new()
var _flowers: FlowerSpots
var _perches: Perches
var _swarms: Array[InsectSwarm] = []


static func share() -> float:
	return SHARES.get(Quality.level, 1.0)


func _ready() -> void:
	add_child(_marks)
	_tracks.sense = sense
	add_child(_tracks)
	add_child(sounds)
	add_child(_singers)
	Season.changed.connect(_on_season_changed)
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
	_add_swarm({where = InsectSwarm.Where.WATER, count = mayflies})
	_traces.name = &"Traces"
	_traces.sense = sense
	add_child(_traces)
	_traces.prepare(get_node_or_null("../Forest"))
	_traces.places.eaves = _perches.eaves()
	# Dusk moths need warm light; the hamlet and the town have it.
	_add_swarm({where = InsectSwarm.Where.WINDOW, count = moths, insect_size = 0.013, color = Color(0.62, 0.52, 0.38), box = Vector3(0.6, 0.6, 0.6), from_hour = 18.9, until_hour = 4.5})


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
	LifeCast.forget()
	TreeWood.forget()


func _process(delta: float) -> void:
	if not sense.update(self, delta):
		return
	if sense.arrived:
		_swarms[1].windows = _find_windows(get_parent())
	_flowers.refresh(sense.eye)
	var steps: int = clampi(ceili(delta / longest_step), 1, most_steps)
	var arrived: bool = sense.arrived
	for i: int in steps:
		sense.arrived = arrived and i == 0
		for kind: LifeKind in kinds.values():
			kind.live(minf(delta / steps, longest_step))
	sense.arrived = arrived
	for swarm: InsectSwarm in _swarms:
		swarm.live(delta)
	_marks.live(delta)
	_tracks.live(delta)
	_traces.live(delta)
	_singers.live(delta)
	sounds.live(delta)


## Windows of the log houses that glow in the evening.
func _find_windows(from: Node) -> Array[Node]:
	var found: Array[Node] = []
	for child: Node in from.find_children("*", "Node3D", true, false):
		if child is WindowGlow and (child as WindowGlow).casts_light:
			found.append(child)
	return found
