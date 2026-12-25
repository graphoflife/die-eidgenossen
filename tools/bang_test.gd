extends Node
## Open tools/bang_test.tscn (Entlebuch), bang_test_lucerne (with _2 and _3) or bang_test_pass and
## press F6. A bang beside every kind of animal with ears that lives there: it
## has to run, fly, dive or hide, and not towards the bang.

@export var place: StringName = &"entlebuch_1478"
## Where the viewer goes to look for them, x and z.
@export var spots: Array[Vector2] = [Vector2(-203, 60), Vector2(-312, 88), Vector2(190, 160)]
## A place with many kinds is tested in several runs side by side: this one takes every
## so many-th kind. Together they look at all.
@export var part: int = 0
@export var parts: int = 1

## No ears, or always high in the air.
const DEAF: Array[StringName] = [&"butterflies", &"bees", &"ladybirds", &"grasshoppers", &"dragonflies", &"snails", &"kites", &"buzzard", &"kestrel", &"eagle", &"bearded_vulture",
		&"choughs_in_the_air", &"starlings_in_the_air", &"swallows", &"mud_swallows", &"bats"]
const TRIES: int = 3
## Of these at least are looked at, as far as the test can bring them; one alone says little.
const LEAST: int = 3
const SECONDS: float = 3.5
## Metres that count as gone; small ones hide close by.
const FAR: float = 1.6
const NEAR_BY: Dictionary[StringName, float] = {&"lizards": 0.1, &"frogs": 0.25, &"squirrels": 0.3, &"minnows": 0.3, &"trout": 0.4, &"owl": 0.5, &"hedgehog": 0.3}
## Ducklings swim slowly behind their mother: no distance in a fixed time counts for them.
## The mother has to get so much further from the bang, and each duckling to be right
## behind the one before it; seconds of the game and metres.
const FAMILY_SECONDS: float = 12.0
const FURTHER: float = 2.0
const BEHIND: float = 1.0

var _failures: int = 0
var _player: Player
var _life: SmallLife
var _heard: Dictionary[StringName, int] = {}
var _all: Dictionary[StringName, int] = {}
var _nearer: Dictionary[StringName, int] = {}


func _ready() -> void:
	Options.for_tools = true
	Weather.auto_change = false
	DayClock.running = false
	DayClock.set_hours(10.0)
	Season.use(&"spring")
	var main: Node = (load(Journey.scene_of(place)) as PackedScene).instantiate()
	add_child(main)
	_player = main.get_node("Player")
	_life = main.get_node("World/SmallLife")
	Weather.jump_to(&"clear")
	# Whatever the hour and the season: all are out today.
	for id: StringName in _life.kinds:
		var kind: LifeKind = _life.kinds[id]
		kind.from_hour = 0.0
		kind.until_hour = 24.0
		kind.least_warmth = -50.0
		kind.seasons = Vector4.ONE * maxf(maxf(kind.seasons.x, kind.seasons.y), maxf(kind.seasons.z, kind.seasons.w))
	var ids: Array = range(_life.kinds.size()).filter(func(i: int) -> bool: return i % parts == part).map(func(i: int) -> StringName: return _life.kinds.keys()[i])
	for spot: Vector2 in spots:
		_player.put_at(TerrainShape.shared().on_ground(spot), 0.0)
		_life.sense.arrive_again()
		await _wait(3.0)
		for round_: int in 2:
			for id: StringName in ids:
				if id not in DEAF and _all.get(id, 0) < TRIES:
					await _bang(id)
	# Those who did not come by themselves, or too few, are set down on open ground.
	for id: StringName in ids:
		var kind: LifeKind = _life.kinds[id]
		if id in DEAF or _all.get(id, 0) >= LEAST or not (kind is Herd or kind is ShyBeasts or kind is GroundBirds):
			continue
		var shape: TerrainShape = TerrainShape.shared()
		kind.set(&"habitat", func(x: float, z: float, _y: float) -> bool: return not shape.is_wet(x, z, 1.0) and shape.building_distance(x, z) > 2.0)
		for round_: int in 3:
			if _all.get(id, 0) >= LEAST:
				break
			for i: int in 200:
				var at: Vector3 = _life.sense.around(_player.global_position, 12.0, 45.0)
				if (kind.get(&"habitat") as Callable).call(at.x, at.z, at.y) and _life.sense.is_outside(at) and shape.normal_at(at.x, at.z).y > 0.85:
					kind.call(&"_begin_group", at, true)
					break
			await _wait(0.3)
			await _bang(id)
	var missing: Array[StringName] = []
	for id: StringName in ids:
		if id in DEAF:
			continue
		if not _all.has(id):
			missing.append(id)
			continue
		_check("%s hear it" % id, _heard[id] * 4 >= _all[id] * 3, "%d of %d" % [_heard[id], _all[id]])
		_check("%s do not run towards it" % id, _nearer[id] * 3 <= _all[id], "%d of %d" % [_nearer[id], _all[id]])
	print("     not met here: %s" % [missing])
	print("bang test %s, part %d of %d: %d failure(s)" % [place, part + 1, parts, _failures])
	get_tree().quit(1 if _failures > 0 else 0)


func _bang(id: StringName) -> void:
	if id == &"family":
		await _bang_family()
		return
	var kind: LifeKind = _life.kinds[id]
	var calm: Array[Animal] = kind.animals.filter(func(one: Animal) -> bool:
		return one.path == null and one.velocity.length() < 1.5 and one.going < 1.5 and not one.leaving and not one.gone and one.shown > 0.5 and not (kind is ShyBeasts and one.state == ShyBeasts.HIDE) and one.at.distance_to(_player.global_position) < 60.0)
	if calm.is_empty():
		return
	var first: Animal = calm[0]
	calm = calm.filter(func(one: Animal) -> bool: return one.at.distance_to(first.at) < 12.0)
	var out: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * 7.0
	var at: Vector3 = first.at + out
	var before: Array[Vector3] = []
	for one: Animal in calm:
		before.append(one.at)
	Surroundings.make_bang(at, 70.0)
	var most := PackedFloat32Array()
	most.resize(calm.size())
	var last: Array[Vector3] = before.duplicate()
	var seconds: float = 0.0
	while seconds < SECONDS:
		await get_tree().process_frame
		seconds += get_process_delta_time()
		for i: int in calm.size():
			if not calm[i].gone and kind.animals.has(calm[i]):
				most[i] = maxf(most[i], calm[i].at.distance_to(before[i]))
				last[i] = calm[i].at
			else:
				most[i] = 100.0
	var closer: int = 0
	var heard: int = 0
	for i: int in calm.size():
		# In its hole is safe, however near that was.
		var is_in: bool = kind is ShyBeasts and (kind as ShyBeasts).burrow and calm[i].state == ShyBeasts.HIDE
		var goes: bool = is_in or most[i] > float(NEAR_BY.get(id, FAR))
		heard += int(goes)
		closer += int(goes and most[i] < 100.0 and last[i].distance_to(at) < minf(before[i].distance_to(at) - 1.0, 5.0))
	_heard[id] = _heard.get(id, 0) + heard
	_all[id] = _all.get(id, 0) + calm.size()
	_nearer[id] = _nearer.get(id, 0) + closer
	if heard < calm.size():
		print("     %s: %d of %d, states %s" % [id, heard, calm.size(), calm.map(func(one: Animal) -> int: return one.state)])
	# Only one at a time: until the next one all are calm again.
	await _wait(0.4)


## One mother with her ducklings: away from the bang together, waited for in game time.
func _bang_family() -> void:
	var kind: LifeKind = _life.kinds[&"family"]
	var near: Array[Animal] = kind.animals.filter(func(one: Animal) -> bool:
		return one.group.members.size() > 1 and one.group.members[0] == one and one.path == null and not one.leaving and not one.gone and one.shown > 0.5 and one.at.distance_to(_player.global_position) < 60.0)
	if near.is_empty():
		return
	var all: Array[Animal] = []
	all.assign(near[0].group.members)
	var at: Vector3 = near[0].at + Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * 7.0
	var before: Array = all.map(func(one: Animal) -> float: return one.at.distance_to(at))
	Surroundings.make_bang(at, 70.0)
	var seconds: float = 0.0
	var away: int = 0
	while seconds < FAMILY_SECONDS and away < all.size():
		await get_tree().process_frame
		seconds += get_process_delta_time()
		away = 0
		if all[0].at.distance_to(at) > before[0] + FURTHER:
			away = 1
			while away < all.size() and all[away].at.distance_to(all[away - 1].at) < BEHIND:
				away += 1
	_heard[&"family"] = _heard.get(&"family", 0) + away
	_all[&"family"] = _all.get(&"family", 0) + all.size()
	_nearer[&"family"] = _nearer.get(&"family", 0) + range(all.size()).filter(func(i: int) -> bool: return not all[i].gone and all[i].at.distance_to(at) < before[i] - 0.5).size()
	print("     family: %d of %d away together after %.1f s" % [away, all.size(), seconds])
	await _wait(0.4)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
	await get_tree().process_frame


func _check(what: String, good: bool, more: String) -> void:
	print("%s %s  %s" % ["ok  " if good else "FAIL", what, more])
	_failures += 0 if good else 1
