class_name StreamTowns
extends Node3D
## Towns around a flier who crosses the country. Each is built once on another
## core, nearest to where the flier will soon be first, and goes when it is far
## behind. Near by all its houses stand, from afar a few larger ones for them.

@export var reach: float = 45000.0
@export var keeps: float = 8000.0
## Between these the few houses take over, metres; only needed for the many of our time.
@export var few_from: float = 9000.0
@export var few_share: float = 0.14
@export var look_ahead: float = 20.0
@export var tasks_at_once: int = 2
@export var looks_per_second: float = 3.0

## No town reaches further from its middle, metres.
const WIDEST: float = 3500.0
const FAR_TOWNS: GDScript = preload("res://scripts/land/far_towns.gd")

## Its zero never changes: this whole node is moved instead.
var shape: StreamShape

var _all: Array[Dictionary] = Settlements.valid()
## The houses of today where they really stand; null in other years. Then towns by rule are only for abroad.
var real: HouseTiles
## Number in _all -> its node, null while it is being built.
var _towns: Dictionary[int, Node3D] = {}
## Number -> [task, node].
var _tasks: Dictionary[int, Array] = {}
var _wait: float = 0.0
var _filled: bool = false
var _left_out: float = 0.0


func _init(land: StreamShape) -> void:
	shape = land
	if RealHouses.stand():
		real = HouseTiles.new(land)
		real.led = true
		add_child(real)
		_all = _all.filter(func(town: Dictionary) -> bool: return not RealHouses.covers(Settlements.middle_of(town)))


func follow(at: Vector3, velocity: Vector3, delta: float) -> void:
	if real != null:
		real.follow(at, velocity, delta)
	_hang_up()
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 1.0 / looks_per_second
	var here: Vector2 = Vector2(at.x - position.x, at.z - position.z)
	var soon: Vector2 = here + Vector2(velocity.x, velocity.z) * look_ahead
	for i: int in _towns.keys():
		if not _tasks.has(i) and _middle(i).distance_to(here) > reach + keeps:
			_towns[i].queue_free()
			_towns.erase(i)
	_filled = false
	while _tasks.size() < tasks_at_once and Ahead.has_room(true):
		var best: int = -1
		var nearest: float = INF
		for i: int in _all.size():
			var away: float = _middle(i).distance_to(soon)
			if not _towns.has(i) and away < nearest and _middle(i).distance_to(here) < reach:
				nearest = away
				best = i
		if best < 0:
			_filled = true
			return
		_begin(best)


## No houses within so many metres of zero, to each side: a place stands there with real ones. 0 = everywhere.
func leave_out(half: float) -> void:
	_left_out = half
	if real != null:
		real.leave_out(half)
	for i: int in _towns:
		if _towns[i] != null:
			_cut(i)


func _cut(i: int) -> void:
	if (_middle(i) + Vector2(position.x, position.z)).length() > WIDEST + 4000.0:
		return
	for part: Node in _towns[i].find_children("*", "MultiMeshInstance3D", true, false):
		((part as MultiMeshInstance3D).multimesh.mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter(&"left_out", _left_out)


func is_complete() -> bool:
	return _tasks.is_empty() and (not _towns.is_empty() if real == null else real.is_filled())


func count() -> int:
	# All real houses together are one.
	var others: int = int(real != null and real.houses() > 0)
	return others + _towns.size()


## All houses that really stand there, for tests: a town without any is a mistake.
func houses() -> int:
	var sum: int = real.houses() if real != null else 0
	for i: int in _towns:
		if _towns[i] != null:
			for part: Node in _towns[i].find_children("*", "MultiMeshInstance3D", true, false):
				if not part is TownLights:
					sum += (part as MultiMeshInstance3D).multimesh.instance_count
	return sum


## Towns that are up but have not one house.
func empty_towns() -> Array[String]:
	var names: Array[String] = []
	for i: int in _towns:
		if _towns[i] != null and _towns[i].find_children("*", "MultiMeshInstance3D", true, false).is_empty():
			names.append(String(_all[i].name))
	return names


## Ground plans of the houses within so many metres of a point in the world, each one metre wide.
## ruled: only those made by rule, the real ones have solid walls of their own.
func houses_near(at: Vector2, far: float, ruled: bool = false) -> Array[Transform3D]:
	var found: Array[Transform3D] = []
	if real != null and not ruled:
		found = real.near(at, far)
	for i: int in _towns:
		if _towns[i] == null or _middle(i).distance_to(at - Vector2(position.x, position.z)) > WIDEST + far:
			continue
		for built: Node3D in _towns[i].get_children():
			found.append_array(houses_of(built, position, at, far))
	return found


## The same for one FarTowns that stands at `zero`.
static func houses_of(built: Node3D, zero: Vector3, at: Vector2, far: float) -> Array[Transform3D]:
	var found: Array[Transform3D] = []
	var lists: Dictionary = built.get(&"_places")
	for some: Array in lists.values() + [built.get(&"today")]:
		for house: Transform3D in some:
			if Vector2(house.origin.x + zero.x, house.origin.z + zero.z).distance_to(at) < far + (house.basis.x.length() + house.basis.z.length()) * 0.5:
				found.append(house.translated(zero))
	return found


## Metres from a point to the wall of such a house, below 0 inside.
static func from_wall(house: Transform3D, at: Vector2) -> float:
	var size := Vector2(house.basis.x.length(), house.basis.z.length())
	var here: Vector3 = house.affine_inverse() * Vector3(at.x, house.origin.y, at.y)
	return maxf((absf(here.x) - 0.56) * size.x, (absf(here.z) - 0.56) * size.y)


## No town within reach is missing any more.
func is_filled() -> bool:
	return is_complete() and _filled


## Not in _exit_tree(): these hang now here, now there, and each time the picture would wait for the towns in work.
func _notification(what: int) -> void:
	if what != NOTIFICATION_PREDELETE:
		return
	for i: int in _tasks:
		Ahead.wait_for(_tasks[i][0])
		(_tasks[i][1] as Node).free()
	_tasks.clear()


func is_idle() -> bool:
	return (real == null or real.is_idle()) and _tasks.values().all(func(one: Array) -> bool: return WorkerThreadPool.is_task_completed(one[0]))


func _middle(i: int) -> Vector2:
	return shape.from_swiss(Settlements.middle_of(_all[i]))


func _begin(i: int) -> void:
	var town := Node3D.new()
	_towns[i] = null
	_tasks[i] = [Ahead.add(_build.bind(town, i), false, "far town"), town]


## On another core.
func _build(town: Node3D, i: int) -> void:
	var many: bool = WorldTime.year >= FAR_TOWNS.TODAY_FROM and Settlements.houses_now(_all[i]) > 150
	for share: float in ([1.0, few_share] if many else [1.0]):
		var built: Node3D = FAR_TOWNS.new()
		built.set(&"only", [_all[i]] as Array[Dictionary])
		built.set(&"leaves_place_out", false)
		built.set(&"bends", false)
		built.set(&"larger", 1.1)
		built.set(&"sinks", true)
		built.set(&"share", share)
		built.set(&"shape", shape)
		town.add_child(built)
		Ahead.build(built)
		if many:
			for part: Node in built.get_children():
				var shown := part as GeometryInstance3D
				if share == 1.0:
					shown.visibility_range_end = few_from
				else:
					shown.visibility_range_begin = few_from


func _hang_up() -> void:
	for i: int in _tasks.keys():
		if WorkerThreadPool.is_task_completed(_tasks[i][0]):
			WorkerThreadPool.wait_for_task_completion(_tasks[i][0])
			var town: Node3D = _tasks[i][1]
			_tasks.erase(i)
			_towns[i] = town
			add_child(town)
			_cut(i)
			return  # one per frame
