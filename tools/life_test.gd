extends Node
## Open tools/life_test.tscn and press F6. Checks that animals live where they
## belong, take fright, never appear or vanish in plain sight, never pass
## through ground or walls, and hide from storms. Also works with --headless.
## life_test_seasons checks who lives here in which season and hour; both can
## run at the same time.

## Which part to run.
@export_enum("places", "seasons") var part: String = "places"
## Where. life_test_pass and life_test_lucerne do the other places.
@export var places: Array[StringName] = [&"entlebuch_1478"]

const TIME_SCALE: float = 5.0
## On a busy computer time runs slower instead, so that no frame is longer
## than this and every path is checked in short pieces. Seconds.
const LONGEST_FRAME: float = 0.1
## Kinds that must be near these spots on a fine morning.
const HOMES: Dictionary = {
	&"entlebuch_1478": [
		[Vector2(-296, 100), 10.0, [&"butterflies", &"bees", &"kites"]],
		[Vector2(-203, 60), 9.0, [&"sparrows", &"hens", &"cat", &"blackbird"]],
		[Vector2(-312, 88), 9.0, [&"minnows", &"swallows", &"wagtail", &"dipper", &"trout"]],
		[Vector2(190, 160), 7.5, [&"hare"]],
	],
	&"entlebuch_pass_1478": [
		[Vector2(330, 84), 10.0, [&"marmots", &"choughs", &"choughs_in_the_air"]],
	],
	&"lucerne_1478": [
		[Vector2(-101, 7), 11.0, [&"sparrows", &"pigeons", &"cat"]],
		[Vector2(66, 72), 9.0, [&"ducks", &"coots", &"swallows"]],
		[Vector2(450, 200), 9.0, [&"frogs", &"family"]],
		[Vector2(450, 200), 12.0, [&"heron"]],
	],
}
## Place, season, hour, spot, who must come, who must not be there at all.
const YEAR: Array = [
	[&"entlebuch_1478", &"spring", 10.0, Vector2(-203, 60), [&"cows", &"goats", &"dog", &"sparrows"], [&"grasshoppers", &"starlings", &"jays", &"ravens", &"fox"]],
	[&"entlebuch_1478", &"summer", 12.0, Vector2(-312, 88), [&"dragonflies", &"swallows", &"butterflies"], [&"starlings", &"ravens", &"fox"]],
	[&"entlebuch_1478", &"summer", 13.0, Vector2(-203, 60), [&"grasshoppers", &"cows", &"butterflies"], [&"starlings", &"bats", &"hedgehog"]],
	[&"entlebuch_1478", &"summer", 21.0, Vector2(-203, 60), [&"bats", &"hedgehog"], [&"butterflies", &"cows", &"lizards", &"hens"]],
	[&"entlebuch_1478", &"autumn", 11.0, Vector2(190, 160), [&"squirrels", &"jays"], [&"swallows", &"stork", &"fox"]],
	[&"entlebuch_1478", &"winter", 11.0, Vector2(-203, 60), [&"robin", &"tits", &"ravens", &"sparrows"], [&"butterflies", &"bees", &"dragonflies", &"grasshoppers", &"ladybirds", &"frogs", &"lizards", &"swallows", &"stork", &"snails", &"cows"]],
	[&"entlebuch_1478", &"winter", 17.0, Vector2(-120, 60), [&"fox"], [&"bats", &"hedgehog", &"frogs"]],
	[&"entlebuch_pass_1478", &"winter", 10.0, Vector2(330, 84), [&"choughs"], [&"marmots"]],
	[&"lucerne_1478", &"summer", 10.0, Vector2(66, 72), [&"geese", &"ducks", &"swallows"], [&"starlings", &"ravens"]],
	[&"lucerne_1478", &"autumn", 16.5, Vector2(-500, 300), [&"starlings", &"starlings_in_the_air"], [&"swallows", &"mud_swallows", &"stork", &"family", &"bats"]],
	[&"lucerne_1478", &"winter", 11.0, Vector2(-101, 7), [&"pigeons", &"sparrows"], [&"swallows", &"butterflies", &"lizards"]],
]
## Nobody is faster than this, metres per second.
const FASTEST: float = 19.0
## Two of a kind may brush past each other, but not stay inside each other, seconds.
const MOST_CROWDED: float = 3.0
const FLYING: Array[StringName] = [&"kites", &"swallows", &"butterflies", &"choughs", &"choughs_in_the_air", &"crows", &"sparrows"]

var _main: Node
var _player: CharacterBody3D
var _rig: Node3D
var _life: SmallLife
var _failures: int = 0
var _known: Dictionary = {}
var _watching: bool = false
var _popped: Dictionary = {}
var _through: Dictionary = {}
var _inside: Dictionary = {}
var _crowded: Dictionary[Animal, float] = {}
var _under: Dictionary = {}
var _jumped: Dictionary = {}
## Length of the last frames, newest last: an animal may use the time of several at once.
var _frames: Array[float] = []


func _ready() -> void:
	Season.use(&"spring")
	Weather.auto_change = false
	DayClock.running = false
	Engine.time_scale = TIME_SCALE
	Engine.max_physics_steps_per_frame = 40
	if part == "seasons":
		await _test_year()
	for place: StringName in places if part == "places" else []:
		await _open(place)
		await _test_homes(place)
		await _test_quiet_watching(place)
		match place:
			&"entlebuch_1478":
				await _test_flock()
				await _test_snails()
			&"entlebuch_pass_1478":
				await _test_marmots()
			&"lucerne_1478":
				await _test_frog()
		await _test_traces(place)
		await _test_storm()
		await _close()
	print("life test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


## Between two frames, not in the middle of one: that crashed the engine once.
func _close() -> void:
	_watching = false
	_main.queue_free()
	for i: int in 3:
		await get_tree().process_frame


func _open(place: StringName) -> void:
	_known.clear()
	_main = (load(Journey.scene_of(place)) as PackedScene).instantiate()
	add_child(_main)
	_player = _main.get_node("Player")
	_rig = _player.get_node("CameraRig")
	# A broken script must never look like a passed test.
	var life: Node = _main.get_node("World/SmallLife")
	if life.get(&"kinds") == null or (life.get(&"kinds") as Dictionary).is_empty():
		print("FAIL  the animals of %s do not load" % place)
		print("life test: 1 failure(s)")
		get_tree().quit(1)
		await get_tree().create_timer(60.0).timeout
	_life = life
	Weather.jump_to(&"clear")


func _test_homes(place: StringName) -> void:
	for home: Array in HOMES[place]:
		DayClock.set_hours(home[1])
		await _place(home[0])
		var missing: Array[StringName] = []
		var counts := PackedStringArray()
		for i: int in 24:
			missing.clear()
			for id: StringName in home[2]:
				if _number(id) == 0:
					missing.append(id)
			if missing.is_empty():
				break
			await _wait(1.0)
		for id: StringName in home[2]:
			counts.append("%s %d" % [id, _number(id)])
		_check("%s %s has its animals" % [place, home[0]], missing.is_empty(), ", ".join(counts))


## Everybody has a season and an hour.
func _test_year() -> void:
	var open: StringName = &""
	for entry: Array in YEAR:
		if entry[0] != open:
			if _main != null:
				await _close()
			open = entry[0]
			await _open(open)
		Season.use(entry[1])
		DayClock.set_hours(entry[2])
		Weather.jump_to(&"clear")
		await _place(entry[3])
		var missing: Array[StringName] = []
		var strangers: Dictionary = {}
		for i: int in 40:
			missing.assign(entry[4].filter(func(id: StringName) -> bool: return _number(id) == 0))
			for id: StringName in entry[5]:
				if _life.kinds.has(id) and not _kind(id).animals.is_empty():
					strangers[id] = _kind(id).animals.size()
			if missing.is_empty() and i >= 3:
				break
			if i % 6 == 5:
				_rig.set("yaw", wrapf(_rig.get("yaw") + PI * 0.5, -PI, PI))
			await _wait(1.0)
		var there := PackedStringArray()
		for id: StringName in _life.kinds:
			if not _kind(id).animals.is_empty():
				there.append("%s %d" % [id, _kind(id).animals.size()])
		_check("%s, %s, %.1f h: the right animals" % [entry[0], entry[1], entry[2]], missing.is_empty() and strangers.is_empty(),
				"missing %s, wrong %s; there: %s" % [missing, strangers, ", ".join(there)])
	await _close()


## Cattle, goats and dogs stand on the slope with all four feet, whichever way they look.
func _test_upright() -> void:
	var most: float = 0.0
	var count: int = 0
	for id: StringName in _life.kinds:
		if not _kind(id) is Herd:
			continue
		for animal: Animal in _kind(id).animals:
			var ground: Vector3 = _life.sense.shape.normal_at(animal.at.x, animal.at.z)
			most = maxf(most, rad_to_deg(Basis.from_euler(Vector3(animal.pitch, animal.yaw, animal.roll)).y.angle_to(ground)))
			count += 1
	_check("animals stand upright on their slope", most < 12.0, "%d of the farm, at most %.1f degrees off" % [count, most])


## Stands and turns for a while; nothing may appear, sink or cross a wall.
func _test_quiet_watching(place: StringName) -> void:
	for home: Array in HOMES[place]:
		DayClock.set_hours(home[1])
		await _place(home[0])
		for i: int in 4:
			# Nobody turns that fast; what is there after the turn is known.
			_watching = false
			_rig.set("yaw", TAU * i / 4.0)
			await _wait(0.5)
			# After an arrival the kinds take their places one after the other.
			while not _life.has_come():
				await get_tree().process_frame
			_remember()
			_watching = true
			await _wait(3.5)
		_watching = false
	_check("nothing appears in plain sight", _popped.is_empty(), str(_popped))
	_check("nothing is under the ground", _under.is_empty(), str(_under))
	_test_upright()
	_check("nothing passes through walls", _through.is_empty(), str(_through))
	_check("nobody stands inside another", _inside.is_empty(), str(_inside))
	_check("nothing jumps from one spot to another", _jumped.is_empty(), str(_jumped))
	_jumped.clear()
	_popped.clear()
	_under.clear()
	_through.clear()
	_inside.clear()
	_crowded.clear()


func _remember() -> void:
	for id: StringName in _life.kinds:
		for animal: Animal in _kind(id).animals:
			_known[animal] = animal.at


func _process(delta: float) -> void:
	var real: float = maxf(delta / Engine.time_scale, 0.001)
	Engine.time_scale = clampf(minf(LONGEST_FRAME / real, Engine.time_scale * 1.1), 1.0, TIME_SCALE)
	_frames.append(delta)
	if _frames.size() > LifeKind.FAR_FRAMES + 1:
		_frames.pop_front()
	if not _watching:
		return
	var time: float = _frames.reduce(func(sum: float, part_of_it: float) -> float: return sum + part_of_it, 0.0)
	var sense: Surroundings = _life.sense
	for id: StringName in _life.kinds:
		for animal: Animal in _kind(id).animals:
			var before: Variant = _known.get(animal)
			if before == null and not sense.arrived and animal.shown > 0.2 and not sense.hidden(animal.at, 0.3) and animal.at.distance_to(sense.eye) < _kind(id).unseen_from:
				_popped[id] = animal.at.distance_to(sense.eye)
			# High up only the invisible border of the land could be in the way.
			var low: bool = animal.at.y < sense.shape.compute_height(animal.at.x, animal.at.z) + 25.0
			if before != null and low and animal.at.distance_to(before) > 0.02 and not id in [&"minnows", &"trout", &"frogs"]:
				# Other animals are no walls: whether two overlap is checked by itself.
				if not sense.is_open(before + Vector3.UP * 0.2, animal.at + Vector3.UP * 0.2) and not _is_animal_between(before + Vector3.UP * 0.2, animal.at + Vector3.UP * 0.2) and not _is_own_trunk(id, animal, before + Vector3.UP * 0.2, animal.at + Vector3.UP * 0.2):
					_through[id] = _what_is_between(before + Vector3.UP * 0.2, animal.at + Vector3.UP * 0.2, animal, delta)
			if before != null and animal.at.distance_to(before) > FASTEST * time + 0.05:
				_jumped[id] = "%.2f m in %.2f s, state %d" % [animal.at.distance_to(before), time, animal.state]
			if animal.shown > 0.5 and animal.at.y < sense.shape.height_at(animal.at.x, animal.at.z) - 0.06:
				_under[id] = animal.at
			_known[animal] = animal.at
		_measure_crowding(id, delta)


## For how long do two of a kind stand inside each other?
func _measure_crowding(id: StringName, delta: float) -> void:
	var kind: LifeKind = _kind(id)
	if not (kind is GroundBirds or kind is Herd):
		return
	for i: int in kind.animals.size():
		var animal: Animal = kind.animals[i]
		var crowded: bool = false
		for k: int in i:
			crowded = crowded or kind.animals[k].at.distance_to(animal.at) < kind.length_of(animal) * 0.35
		_crowded[animal] = _crowded.get(animal, 0.0) + delta if crowded else 0.0
		if _crowded[animal] > MOST_CROWDED:
			_inside[id] = "%.2f m long, state %d" % [kind.length_of(animal), animal.state]


## Names the obstacle, so that a failure can be understood.
func _is_animal_between(from: Vector3, to: Vector3) -> bool:
	var hit: Dictionary = _player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to))
	return not hit.is_empty() and hit.collider is AnimatableBody3D and hit.collider.get_parent() is LifeKind


## Every trunk has the same invisible post, but bark of its own thickness: whoever
## climbs on the bark is now inside the post, now outside. Other trunks count.
func _is_own_trunk(id: StringName, animal: Animal, from: Vector3, to: Vector3) -> bool:
	if not _kind(id) is TrunkClimbers:
		return false
	var hit: Dictionary = _life.sense.hit(from, to)
	return not hit.is_empty() and hit.collider == null and Vector2(hit.position.x - animal.home.x, hit.position.z - animal.home.z).length() < TreeKinds.TRUNK_RADIUS + 0.05


func _what_is_between(from: Vector3, to: Vector3, animal: Animal, delta: float) -> String:
	var hit: Dictionary = _player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to))
	var what: String = str(_main.get_path_to(hit.collider)) if hit else "nothing"
	return "%s at %s, state %d, step %.2f m in %.2f s" % [what, animal.at, animal.state, from.distance_to(to), delta]


func _test_flock() -> void:
	DayClock.set_hours(10.0)
	await _place(Vector2(-203, 60))
	await _wait(2.0)
	var bird: Animal = await _wait_for(&"sparrows", GroundBirds.LOOK)
	if bird == null:
		_check("a flock takes flight", false, "no bird on the ground")
		return
	var flock: LifeGroup = bird.group
	var many: int = flock.members.size()
	await _go_to(bird.at + Vector3(1.0, 0.2, 0.0))
	var highest: float = 0.0
	var flew: int = 0
	for i: int in 30:
		await _wait(0.1)
		highest = maxf(highest, bird.at.y - _life.sense.shape.height_at(bird.at.x, bird.at.z))
		flew = maxi(flew, flock.members.filter(func(a: Animal) -> bool: return a.state == GroundBirds.FLY).size())
	_check("a flock takes flight", flew >= mini(many, 3) and highest > 0.8, "%d of %d flew, %.1f m high" % [flew, many, highest])


## What animals leave behind lies on the ground, off the lanes, and in its season.
func _test_traces(place: StringName) -> void:
	var traces: AnimalTraces = _life.get_node("Traces")
	var before: StringName = Season.current
	var wrong: Dictionary = {}
	var many: Dictionary = {}
	var slowest: int = 0
	for id: StringName in [&"spring", &"autumn", &"winter"]:
		Season.use(id)
		var all: Dictionary = {}
		for x: int in range(-15, 15, 2):
			for z: int in range(-15, 15, 2):
				var start: int = Time.get_ticks_usec()
				traces.places.fill(Vector2i(x, z), all)
				slowest = maxi(slowest, Time.get_ticks_usec() - start)
		for kind: StringName in all:
			many[kind] = many.get(kind, 0) + (all[kind] as Array).size()
			for trace: Array in all[kind]:
				var at: Vector3 = (trace[0] as Transform3D).origin
				if kind in [&"webs", &"stick_nest", &"swallow_nest", &"woodpecker_hole"]:
					continue
				if absf(at.y - _life.sense.shape.height_at(at.x, at.z)) > 0.02:
					wrong[kind] = "in the air at %s" % at
				elif _life.sense.shape.is_wet(at.x, at.z):
					wrong[kind] = "in the water at %s" % at
				elif kind in [&"molehill", &"ant_hill", &"fox_den", &"badger_den", &"marmot_den", &"antler"] and _life.sense.shape.trodden_distance(at.x, at.z) < 1.0:
					wrong[kind] = "on a lane at %s" % at
		if id != &"spring" and all.has(&"antler") or id != &"autumn" and all.has(&"webs") or id == &"winter" and all.has(&"cow_pat"):
			wrong[id] = "out of season"
	Season.use(before)
	_check("traces lie where they belong", wrong.is_empty() and many.get(&"marmot_den" if place == &"entlebuch_pass_1478" else &"molehill", 0) > 20, "%s; slowest cell %.1f ms; %s" % [place, slowest / 1000.0, wrong if not wrong.is_empty() else many])


func _test_frog() -> void:
	DayClock.set_hours(9.0)
	await _place(Vector2(450, 200))
	var frog: Animal = await _wait_for(&"frogs", Frogs.SIT)
	if frog == null:
		_check("a frog jumps into the water", false, "no frog")
		return
	await _go_to(frog.at + (frog.at - frog.goal).normalized() * 1.4 + Vector3.UP * 0.3)
	await _wait(1.6)
	_check("a frog jumps into the water", frog.state != Frogs.SIT and _life.sense.shape.water_depth_at(frog.at.x, frog.at.z) > 0.03,
			"%.2f m deep" % _life.sense.shape.water_depth_at(frog.at.x, frog.at.z))


func _test_marmots() -> void:
	DayClock.set_hours(10.0)
	await _place(Vector2(330, 84))
	var marmot: Animal = await _wait_for(&"marmots", ShyBeasts.FEED)
	if marmot == null:
		_check("marmots run into their burrow", false, "no marmot; %.0f around, traveller at %s, %.1f m above the ground" % [_kind(&"marmots").animals.size(), _player.global_position, _player.global_position.y - TerrainShape.shared().height_at(_player.global_position.x, _player.global_position.z)])
		return
	var colony: LifeGroup = marmot.group
	var many: int = colony.members.size()
	# Facing them, or the game lets them go as something left behind.
	var there: Vector3 = marmot.home - _player.global_position
	_rig.set("yaw", atan2(-there.x, -there.z))
	await _go_to(marmot.home + Vector3(6.0, 0.5, 0.0))
	await _wait(6.0)
	var hidden: int = colony.members.filter(func(a: Animal) -> bool: return a.state == ShyBeasts.HIDE and a.shown < 0.1).size()
	_check("marmots run into their burrow", many > 0 and hidden == many, "%d of %d" % [hidden, many])


func _test_snails() -> void:
	# Below 2.5 degrees they stay in, and a spring morning with rain is colder up here.
	DayClock.set_hours(15.0)
	Weather.jump_to(&"rain")
	await _place(Vector2(-203, 60))
	for i: int in 30:
		await _wait(1.0)
		if not _kind(&"snails").animals.is_empty():
			break
	_check("snails come out in the rain", not _kind(&"snails").animals.is_empty(), "%d" % _kind(&"snails").animals.size())
	Weather.jump_to(&"clear")
	await _wait(1.0)


## The weather turns while one stands there.
func _test_storm() -> void:
	DayClock.set_hours(11.0)
	await _place(HOMES[TerrainShape.place][0][0])
	await _wait(3.0)
	var before: int = _count(FLYING)
	Weather.jump_to(&"thunderstorm")
	var seconds: int = 0
	while seconds < 45 and _count(FLYING) > 0:
		await _wait(1.0)
		seconds += 1
	var late: Array = FLYING.filter(func(id: StringName) -> bool: return _count([id] as Array[StringName]) > 0)
	_check("a storm empties the sky", before > 5 and late.is_empty(), "%d > %d animals in %d s %s" % [before, _count(FLYING), seconds, late])


func _count(ids: Array[StringName]) -> int:
	var sum: int = 0
	for id: StringName in ids:
		if _life.kinds.has(id):
			sum += _kind(id).animals.size()
	return sum


## How many are there now; none if this place does not know them at all.
func _number(id: StringName) -> int:
	return _kind(id).animals.size() if _life.kinds.has(id) else 0


func _kind(id: StringName) -> LifeKind:
	return _life.kinds[id]


func _wait_for(id: StringName, state: int) -> Animal:
	for i: int in 120:
		for animal: Animal in _kind(id).animals:
			if animal.state == state and not animal.leaving:
				return animal
		# Looks around, as a player would.
		if i % 8 == 7:
			_rig.set("yaw", wrapf(_rig.get("yaw") + PI * 0.5, -PI, PI))
		await _wait(0.5)
	return null


func _place(at: Vector2) -> void:
	_player.velocity = Vector3.ZERO
	_player.global_position = Vector3(at.x, TerrainShape.shared().height_at(at.x, at.y) + 0.1, at.y)
	_rig.call("snap")
	await _wait(1.0)


## In strides short enough that the animals do not take it for a new arrival.
func _go_to(at: Vector3) -> void:
	# On the ground there; inside a slope the traveller would fall through.
	at.y = TerrainShape.shared().height_at(at.x, at.z) + 0.2
	_player.velocity = Vector3.ZERO
	while _player.global_position.distance_to(at) > 0.5:
		_player.global_position = _player.global_position.move_toward(at, 20.0)
		_player.velocity = Vector3.ZERO
		_rig.call("snap")
		await get_tree().process_frame
		await get_tree().process_frame


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _check(what: String, passed: bool, detail: String) -> void:
	if not passed:
		_failures += 1
	print("%s  %s (%s)" % ["ok  " if passed else "FAIL", what, detail])
