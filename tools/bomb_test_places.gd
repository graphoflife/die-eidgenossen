extends Node
## Open tools/bomb_test_places.tscn (town of the valley) or
## bomb_test_lucerne.tscn and press F6. Bombs among people and animals and in
## water: children stay unhurt, animals flee, and no picture waits long.

@export var place: StringName = &"valley"
## A spot among the houses; the people who are there anyway come on top.
@export var spot := Vector2(6.0, 6.0)
@export var bursts: int = 3
## Milliseconds the burst may cost more than a usual picture.
@export var most_ms: float = 30.0

const GUESTS: int = 6
## Insects have no ears here.
const DEAF: Array[StringName] = [&"Butterflies", &"Bees", &"Ladybirds", &"Grasshoppers", &"Dragonflies", &"Snails"]

var _failures: int = 0
var _player: Player
var _world: Node
var _errors := ErrorCount.new()


func _ready() -> void:
	OS.add_logger(_errors)
	Options.for_tools = true
	Device.kind = Device.Kind.PAD
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	get_tree().change_scene_to_file(Journey.scene_of(place))
	await get_tree().scene_changed
	_world = get_tree().current_scene
	_player = _world.get_node("Player")
	_player.put_at(TerrainShape.shared().on_ground(spot + Vector2(0, 12)), 0.0)
	await _wait(3.0)
	_errors.take()
	for i: int in bursts:
		await _among_people(i)
	await _animals()
	await _in_water()
	var errors: Array = _errors.take()
	_check("no errors", errors.is_empty(), "%s" % [errors.slice(0, 3)])
	print("bomb test %s: %d failure(s), %d s" % [place, _failures, Time.get_ticks_msec() / 1000])
	get_tree().quit(1 if _failures > 0 else 0)


func _among_people(turn: int) -> void:
	var middle: Vector3 = TerrainShape.shared().on_ground(spot + Vector2(3.0 * turn, 0))
	var guests: Array[Figure] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 5 + turn
	for i: int in GUESTS + 1:
		var one: Figure = Fighters.make(Fighters.Kind.ROBBER, rng)
		if i == GUESTS:
			one.look.childlike = 1.0
		var around: float = TAU * i / (GUESTS + 1)
		one.position = TerrainShape.shared().on_ground(Vector2(middle.x + cos(around) * 2.0, middle.z + sin(around) * 2.0))
		_world.add_child(one)
		guests.append(one)
	await _wait(0.8)
	var usual: Array[float] = []
	for i: int in 40:
		usual.append(await _picture())
	usual.sort()
	var near: int = _figures(middle).size()
	var start: int = Time.get_ticks_usec()
	Blast.at(_world, middle + Vector3.UP * 0.2, _player.get_node("Body"))
	var took: float = (Time.get_ticks_usec() - start) / 1000.0
	var after: Array[float] = []
	for i: int in 40:
		after.append(await _picture())
	var longest: float = after.max()
	print("     %d people near, burst %.1f ms, longest picture %.1f ms (number %d), usual %.1f, before the slowest was %.1f" % [near, took, longest, after.find(longest), usual[20], usual[39]])
	_check("a burst takes less than %d ms" % int(most_ms), took < most_ms, "%.1f ms" % took)
	var child: Figure = guests[GUESTS]
	_check("the child is unhurt", child.blow == null or child.blow.life == FigureBlow.LIFE and not child.blow.is_down(), "")
	var down: int = 0
	for one: Figure in guests.slice(0, GUESTS):
		down += int(one.blow != null and one.blow.is_down())
	_check("the others are thrown down", down >= GUESTS - 1, "%d of %d" % [down, GUESTS])
	for one: Figure in guests:
		one.queue_free()
	await _wait(0.3)


func _figures(middle: Vector3) -> Array:
	return get_tree().get_nodes_in_group(Hit.GROUP).filter(func(one: Node) -> bool: return one is Figure and (one as Figure).global_position.distance_to(middle) < 6.0)


## Whoever crept or sat calmly near the burst is more than two metres away soon after.
func _animals() -> void:
	var calm: Array[Animal] = []
	var middle := Vector3.INF
	for i: int in 40:
		for kind: LifeKind in get_tree().root.find_children("*", "LifeKind", true, false):
			if kind.name in DEAF:
				continue
			for one: Animal in kind.animals:
				if one.velocity.length() < 0.8 and one.at.distance_to(_player.global_position) < 90.0:
					middle = one.at
		if middle != Vector3.INF:
			break
		await _wait(0.5)
	_check("there are animals", middle != Vector3.INF, str(middle))
	if middle == Vector3.INF:
		return
	var kinds: Dictionary[Animal, StringName] = {}
	for kind: LifeKind in get_tree().root.find_children("*", "LifeKind", true, false):
		if kind.name in DEAF:
			continue
		for one: Animal in kind.animals:
			if one.velocity.length() < 0.8 and one.at.distance_to(middle) < 20.0:
				calm.append(one)
				kinds[one] = kind.name
	# Beside them, so that they flee and do not only fall.
	Blast.at(_world, TerrainShape.shared().on_ground(Vector2(middle.x + 7.0, middle.z)), _player.get_node("Body"))
	var before: Dictionary[Animal, Vector3] = {}
	for one: Animal in calm:
		before[one] = one.at
	var fled: Dictionary[Animal, bool] = {}
	for i: int in 150:
		await get_tree().process_frame
		for one: Animal in calm:
			if one.gone or one.at.distance_to(before[one]) > 2.0:
				fled[one] = true
	var stayed: Array = calm.filter(func(one: Animal) -> bool: return not fled.has(one)).map(func(one: Animal) -> StringName: return kinds[one])
	_check("animals flee", fled.size() > 0 and fled.size() * 2 >= calm.size(), "%d of %d, calm stay %s" % [fled.size(), calm.size(), stayed])


## A lit bomb goes out in deep water and nobody is hurt.
func _in_water() -> void:
	var shape: TerrainShape = TerrainShape.shared()
	var wet := Vector2.INF
	for ring: int in range(10, 400, 4):
		for i: int in 24:
			var at: Vector2 = spot + Vector2.from_angle(TAU * i / 24.0) * ring
			if wet == Vector2.INF and shape.water_level_at(at.x, at.y) > shape.height_at(at.x, at.y) + 0.8:
				wet = at
	_check("there is water", wet != Vector2.INF, str(wet))
	if wet == Vector2.INF:
		return
	for way: StringName in [Bomb.FUSE, Bomb.LANDS]:
		PlayWays.choose(Bomb.LEVEL, way)
		var bomb := Bomb.new()
		var burst: Array[bool] = [false]
		bomb.burst_open.connect(func() -> void: burst[0] = true)
		_world.add_child(bomb)
		bomb.global_position = Vector3(wet.x, shape.water_level_at(wet.x, wet.y) + 3.0, wet.y)
		bomb.light(Bomb.fuse_seconds)
		bomb.be_thrown(Vector3(0, 1, 0), _player.get_node("Body"))
		await _wait(Bomb.fuse_seconds + 1.0)
		_check("goes out in water, version %s" % way, not burst[0] and not is_instance_valid(bomb), "")
	PlayWays.choose(Bomb.LEVEL, Bomb.FUSE)


func _picture() -> float:
	var last: int = Time.get_ticks_usec()
	await get_tree().process_frame
	return (Time.get_ticks_usec() - last) / 1000.0


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
	await get_tree().process_frame


func _check(what: String, good: bool, more: String) -> void:
	print("%s %s  %s" % ["ok  " if good else "FAIL", what, more])
	_failures += 0 if good else 1
