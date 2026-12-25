class_name StreamSquares
extends Node3D
## Simple woods around whoever flies, in squares of the country: the same square
## always looks the same, whoever comes from wherever. Other cores plan the
## squares, nearest to where the flier will soon be first; the main thread only
## hangs them up. Houses and fields by square belong in here later.

const SIDE: float = 256.0
## As in forest.gd, in the climate of the game.
const TREE_LINE: float = 400.0

@export var reach: float = 1500.0
## Squares go when they are so much further away, metres.
@export var keeps: float = 300.0
@export var spacing: float = 13.0
## The flier looks so far ahead, seconds.
@export var look_ahead: float = 3.0
@export var tasks_at_once: int = 4
@export var budget_ms: float = 1.0

## Its zero never changes: this whole node is moved instead.
var shape: StreamShape
## Squares touching this half side around the first zero stay unseen: a place stands there.
var hole: float = 0.0

## Square of the country -> Node3D, or null while it is planned or empty.
var _squares: Dictionary[Vector2i, Node3D] = {}
var _tasks: Dictionary[Vector2i, int] = {}
var _done: Array[Array] = []
var _lock := Mutex.new()
var _material: ShaderMaterial
var _flier := Vector2.ZERO


func _init(land: StreamShape) -> void:
	shape = land


func _ready() -> void:
	_material = TreeKinds.material().duplicate()
	_material.set_shader_parameter(&"dissolve_distance", 0.0)


## at and velocity in the world, once per frame.
func follow(at: Vector3, velocity: Vector3) -> void:
	var here: Vector3 = at - position
	_flier = Vector2(here.x, here.z)
	var soon: Vector2 = _flier + Vector2(velocity.x, velocity.z) * look_ahead
	_hang_up()
	_drop(soon)
	_order(soon)


## Everything near by is there?
func is_complete() -> bool:
	if not _tasks.is_empty() or not _done.is_empty():
		return false
	return _next(_flier) == Vector2i.MAX


## Squares within the last reach that are neither there nor known to be empty.
func holes() -> int:
	var missing: int = 0
	for square: Vector2i in _around(_flier, reach - keeps):
		if not _squares.has(square) or _tasks.has(square):
			missing += 1
	return missing


func count() -> int:
	return _squares.size()


## The place in the middle is gone.
func fill_hole() -> void:
	hole = 0.0
	for square: Vector2i in _squares:
		if _squares[square] != null:
			_squares[square].visible = true


func _exit_tree() -> void:
	for square: Vector2i in _tasks:
		WorkerThreadPool.wait_for_task_completion(_tasks[square])
	_tasks.clear()
	for one: Array in _done:
		if one[1] != null:
			(one[1] as Node).free()
	_done.clear()


func is_idle() -> bool:
	return _tasks.values().all(WorkerThreadPool.is_task_completed)


func _order(soon: Vector2) -> void:
	while _tasks.size() < tasks_at_once:
		var square: Vector2i = _next(soon)
		if square == Vector2i.MAX:
			return
		_squares[square] = null
		_tasks[square] = WorkerThreadPool.add_task(_plan.bind(square), true, "square of woods")


## The nearest square that is missing around a point.
func _next(around: Vector2) -> Vector2i:
	var best := Vector2i.MAX
	var nearest: float = INF
	for square: Vector2i in _around(around, reach):
		if _squares.has(square):
			continue
		var away: float = _middle(square).distance_squared_to(around)
		if away < nearest:
			nearest = away
			best = square
	return best


func _around(point: Vector2, far: float) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	var swiss: Vector2 = shape.to_swiss(point.x, point.y)
	var most: int = ceili(far / SIDE)
	var home := Vector2i((swiss / SIDE).floor())
	for y: int in range(-most, most + 1):
		for x: int in range(-most, most + 1):
			var square: Vector2i = home + Vector2i(x, y)
			if _middle(square).distance_to(point) < far:
				found.append(square)
	return found


func _middle(square: Vector2i) -> Vector2:
	return shape.from_swiss((Vector2(square) + Vector2(0.5, 0.5)) * SIDE)


func _drop(soon: Vector2) -> void:
	for square: Vector2i in _squares.keys():
		var middle: Vector2 = _middle(square)
		if not _tasks.has(square) and minf(middle.distance_to(_flier), middle.distance_to(soon)) > reach + keeps:
			if _squares[square] != null:
				_squares[square].queue_free()
			_squares.erase(square)


func _hang_up() -> void:
	for square: Vector2i in _tasks.keys():
		if WorkerThreadPool.is_task_completed(_tasks[square]):
			WorkerThreadPool.wait_for_task_completion(_tasks[square])
			_tasks.erase(square)
	var began: int = Time.get_ticks_usec()
	while Time.get_ticks_usec() - began < budget_ms * 1000.0:
		_lock.lock()
		var one: Array = _done.pop_front() if not _done.is_empty() else []
		_lock.unlock()
		if one.is_empty():
			return
		var made: Node3D = one[1]
		if made == null:
			continue
		var middle: Vector2 = _middle(one[0])
		made.visible = maxf(absf(middle.x), absf(middle.y)) > hole
		_squares[one[0]] = made
		add_child(made)


## On another core. Same square, same trees.
func _plan(square: Vector2i) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(square)
	var middle: Vector2 = _middle(square)
	var origin := Vector3(middle.x, shape.compute_height(middle.x, middle.y), middle.y)
	var places: Dictionary[String, Array] = {"conifer": [] as Array[Transform3D], "beech": [] as Array[Transform3D]}
	var customs: Dictionary[String, Array] = {"conifer": [] as Array[Color], "beech": [] as Array[Color]}
	var across: int = int(SIDE / spacing)
	for row: int in across:
		for column: int in across:
			var x: float = middle.x - SIDE * 0.5 + (column + rng.randf()) * SIDE / across
			var z: float = middle.y - SIDE * 0.5 + (row + rng.randf()) * SIDE / across
			var dice: float = rng.randf()
			var size: float = rng.randf_range(1.0, 1.7)
			var turn: float = rng.randf() * TAU
			var y: float = shape.compute_height(x, z)
			if y * TrueShape.CLIMATE_SHARE > TREE_LINE or shape.wood_at(x, z, y) <= 0.5 or not shape.is_dry_far(x, z):
				continue
			var kind: String = "beech" if dice < shape.leaf_wood_at(x, z, y) else "conifer"
			(places[kind] as Array[Transform3D]).append(Transform3D(Basis(Vector3.UP, turn).scaled(Vector3(size * 1.25, size, size * 1.25)), Vector3(x, y - 1.0, z)))
			(customs[kind] as Array[Color]).append(TreeKinds.custom("beech" if kind == "beech" else "spruce", rng))
	var made: Node3D = null
	for kind: String in places:
		if not (places[kind] as Array).is_empty():
			if made == null:
				made = Node3D.new()
			made.add_child(Planting.make(TreeKinds.far("tiny_" + kind), places[kind], customs[kind], origin, _material))
	_lock.lock()
	_done.append([square, made])
	_lock.unlock()
