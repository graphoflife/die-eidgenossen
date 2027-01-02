class_name HouseTiles
extends Node3D
## The buildings of today around whoever walks or flies, each where it stands (RealHouses). In squares: near by every
## house, further away one block for all in 80 metres, then in 200. A square is divided only when all four or sixteen in
## it are there, so nothing is ever missing and nothing stands twice. Other cores build them, the coarse ones first.

## Metres from the player to a square in which so many details are drawn: every house, one block for 80 metres, for 200.
@export var reaches: Array[float] = [5000.0, 18000.0, 45000.0]
## While a place loads, every house stands only so far around; the rest comes a moment later.
@export var at_once: float = 1200.0
## A square goes when it is so much further away.
@export var keeps: float = 1.35
@export var look_ahead: float = 6.0
@export var tasks_at_once: int = 3
@export var looks_per_second: float = 4.0
## Everything stands, and whoever looks has not gone so far since: then nothing can be missing, metres. A look takes 5 ms.
@export var looks_after: float = 60.0
## Shadows of squares no further away than this, metres.
@export var shadows_within: float = 500.0

## Its zero never changes: this whole node is moved instead.
var shape: TrueShape
## StreamTowns says where the player is; else they are looked for here.
var led: bool = false
## These belong to a place with so much land to each side: when it is seen, its own houses count.
var place_half: float = 0.0

## Square -> what stands there, null while it is being built.
var _squares: Dictionary[Vector3i, Node3D] = {}
## Square -> [task, node].
var _tasks: Dictionary[Vector3i, Array] = {}
var _wait: float = 0.0
var _filled: bool = false
var _left_out: float = 0.0
var _looked_at := Vector2.INF
var _solids := HouseSolids.new()


func _init(land: TrueShape) -> void:
	name = "HouseTiles"
	shape = land
	add_child(_solids)


## On any core, before it is in the scene: everything around a spot, in metres from zero.
func fill(at: Vector2) -> void:
	# Nobody waits for single houses kilometres away: blocks stand there until _process() brings them.
	var all: float = reaches[0]
	reaches[0] = minf(all, at_once)
	var first: Array[Vector3i] = _wanted(at, at)
	reaches[0] = all
	for square: Vector3i in first:
		var node := Node3D.new()
		_build(node, square)
		_squares[square] = node
		add_child(node)
	_show(at)


## A place comes or stands around the zero of the world: do its own houses stand there instead? half 0 = no place.
func leave_out(half: float) -> void:
	var middle: Vector2 = shape.to_swiss(-global_position.x, -global_position.z)
	_left_out = half if RealHouses.is_taken(middle) else 0.0
	HouseLooks.leave_out(_left_out)
	for square: Vector3i in _squares:
		_dim(_squares[square])


## The lamps of a square have a material of their own.
func _dim(square: Node3D) -> void:
	if square != null:
		for part: Node in square.get_children():
			if part is TownLights:
				(part as TownLights).leave_out(_left_out)


func _ready() -> void:
	if not led:
		leave_out(place_half)


func _process(delta: float) -> void:
	if led:
		return
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player != null:
		follow(player.global_position, player.velocity, delta)


func follow(at: Vector3, velocity: Vector3, delta: float) -> void:
	var here := Vector2(at.x - global_position.x, at.z - global_position.z)
	_solids.follow(at, self)
	var is_new: bool = _hang_up()
	_wait -= delta
	if _wait > 0.0 and not is_new:
		return
	_wait = 1.0 / looks_per_second
	if _filled and not is_new and _looked_at.distance_to(here) < looks_after:
		return
	_looked_at = here
	for square: Vector3i in _squares.keys():
		if not _tasks.has(square) and _away(square, here) > reaches[square.z] * keeps + RealHouses.SIDES[mini(square.z + 1, 2)] * 1.5:
			_squares[square].queue_free()
			_squares.erase(square)
	_filled = false
	for square: Vector3i in _wanted(here, here + Vector2(velocity.x, velocity.z) * look_ahead):
		if _tasks.size() >= tasks_at_once or not Ahead.has_room(true):
			_show(here)
			return
		var node := Node3D.new()
		_squares[square] = null
		_tasks[square] = [Ahead.add(_build.bind(node, square), false, "houses"), node]
	_filled = _tasks.is_empty()
	_show(here)


## Squares that are missing, the most urgent first: coarse before fine, then the nearest.
func _wanted(here: Vector2, soon: Vector2) -> Array[Vector3i]:
	var found: Array[Vector3i] = []
	var urgent: Dictionary[Vector3i, float] = {}
	var swiss: Vector2 = shape.to_swiss(here.x, here.y)
	var first: Vector3i = RealHouses.tile_at(swiss.x - reaches[2], swiss.y + reaches[2], 2)
	var last: Vector3i = RealHouses.tile_at(swiss.x + reaches[2], swiss.y - reaches[2], 2)
	for row: int in range(first.y, last.y + 1):
		for column: int in range(first.x, last.x + 1):
			var square := Vector3i(column, row, 2)
			if RealHouses.has_tile(square) and _away(square, here) < reaches[2]:
				_want(square, here, soon, urgent)
	found.assign(urgent.keys())
	found.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return urgent[a] < urgent[b])
	return found


func _want(square: Vector3i, here: Vector2, soon: Vector2, urgent: Dictionary[Vector3i, float]) -> void:
	if not _squares.has(square):
		urgent[square] = _away(square, soon) - square.z * 1.0e6
	if square.z > 0 and minf(_away(square, here), _away(square, soon)) < reaches[square.z - 1]:
		for part: Vector3i in _parts_of(square):
			_want(part, here, soon, urgent)


## The next finer squares in one, those with houses.
static func _parts_of(square: Vector3i) -> Array[Vector3i]:
	var times: int = roundi(RealHouses.SIDES[square.z] / RealHouses.SIDES[square.z - 1])
	var parts: Array[Vector3i] = []
	for i: int in times * times:
		@warning_ignore("integer_division")
		var part := Vector3i(square.x * times + i % times, square.y * times + i / times, square.z - 1)
		if RealHouses.has_tile(part):
			parts.append(part)
	return parts


## Metres from a spot to the border of a square, 0 inside.
func _away(square: Vector3i, at: Vector2) -> float:
	var corner: Vector2 = shape.from_swiss(RealHouses.corner_of(square))
	var side: float = RealHouses.SIDES[square.z]
	return (corner - at).max(at - corner - Vector2.ONE * side).max(Vector2.ZERO).length()


func _show(here: Vector2) -> void:
	var seen: Dictionary[Vector3i, bool] = {}
	for square: Vector3i in _squares:
		if square.z == 2:
			_choose(square, here, seen)
	for square: Vector3i in _squares:
		var node: Node3D = _squares[square]
		if node == null:
			continue
		node.visible = seen.has(square)
		if square.z == 0 and node.visible:
			var shadows := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if _away(square, here) < shadows_within else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for part: Node in node.get_children():
				if not part is TownLights:
					(part as GeometryInstance3D).cast_shadow = shadows


func _choose(square: Vector3i, here: Vector2, seen: Dictionary[Vector3i, bool]) -> void:
	if square.z > 0 and _away(square, here) < reaches[square.z - 1]:
		var parts: Array[Vector3i] = _parts_of(square)
		for part: Vector3i in parts:
			if _squares.get(part) == null:
				seen[square] = true
				return
		for part: Vector3i in parts:
			_choose(part, here, seen)
		return
	seen[square] = true


func _hang_up() -> bool:
	for square: Vector3i in _tasks.keys():
		if WorkerThreadPool.is_task_completed(_tasks[square][0]):
			WorkerThreadPool.wait_for_task_completion(_tasks[square][0])
			var node: Node3D = _tasks[square][1]
			_tasks.erase(square)
			_squares[square] = node
			node.visible = false
			_dim(node)
			add_child(node)
			return true  # one per frame
	return false


## On another core.
func _build(node: Node3D, square: Vector3i) -> void:
	var tile: RealHouses.Tile = RealHouses.tile(square)
	var corner: Vector2 = RealHouses.corner_of(square)
	var at: Vector2 = shape.from_swiss(corner)
	node.position = Vector3(at.x, -TrueShape.SEA_LEVEL_OF_ZERO, at.y)
	if tile != null:
		HouseLooks.put_up(node, tile)


# --- What others ask ----------------------------------------------------------------

func is_filled() -> bool:
	return _filled


func is_idle() -> bool:
	return _tasks.values().all(func(one: Array) -> bool: return WorkerThreadPool.is_task_completed(one[0]))


## All that stand there, near by and far, for tests.
func houses() -> int:
	var sum: int = 0
	for square: Vector3i in _squares:
		if _squares[square] != null and _squares[square].visible:
			for part: Node in _squares[square].get_children():
				if not part is TownLights:
					sum += (part as MultiMeshInstance3D).multimesh.instance_count
	return sum


## Ground plans of the houses within so many metres of a point in the world, each one metre wide, and [RealHouses.Tile, number] of each.
func near(at: Vector2, far: float, who: Array[Array] = []) -> Array[Transform3D]:
	var found: Array[Transform3D] = []
	var swiss: Vector2 = shape.to_swiss(at.x - global_position.x, at.y - global_position.z)
	var first: Vector3i = RealHouses.tile_at(swiss.x - far, swiss.y + far, 0)
	var last: Vector3i = RealHouses.tile_at(swiss.x + far, swiss.y - far, 0)
	for row: int in range(first.y, last.y + 1):
		for column: int in range(first.x, last.x + 1):
			# Only what is there already: nobody waits for the disk.
			var square := Vector3i(column, row, 0)
			if _squares.get(square) == null:
				continue
			var tile: RealHouses.Tile = RealHouses.tile(square)
			var corner: Vector2 = RealHouses.corner_of(square)
			var middle: Vector2 = shape.from_swiss(corner)
			var spot: Vector2 = at - middle - Vector2(global_position.x, global_position.z)
			for i: int in tile.around(spot, far):
				var house: Vector3 = tile.middles[i]
				var size: Vector3 = tile.sizes[i]
				if Vector2(house.x, house.z).distance_to(spot) > far + (size.x + size.z) * 0.5 or maxf(absf(house.x + middle.x + global_position.x), absf(house.z + middle.y + global_position.z)) < _left_out:
					continue
				found.append(Transform3D(Basis(Vector3.UP, tile.turns[i]) * Basis.from_scale(size),
						house + Vector3(middle.x, -TrueShape.SEA_LEVEL_OF_ZERO - HouseLooks.INTO_GROUND, middle.y) + global_position))
				who.append([tile, i])
	return found


## Not in _exit_tree(): see StreamTowns.
func _notification(what: int) -> void:
	if what != NOTIFICATION_PREDELETE:
		return
	for square: Vector3i in _tasks:
		Ahead.wait_for(_tasks[square][0])
		(_tasks[square][1] as Node).free()
	_tasks.clear()
