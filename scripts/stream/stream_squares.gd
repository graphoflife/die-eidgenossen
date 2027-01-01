class_name StreamSquares
extends Node3D
## The woods outside of what is built, in squares of the country: the same square always looks the
## same, whoever comes from wherever. Far away one tree stands for a few, near by NearWoods shows each
## on its spot; which trees there are, TreeSpots says, for these and for an open place alike.
## They belong to an open place and go with the player over its end into the next one, see WorldStream.
## Other cores plan the squares, nearest to where the player will soon be first; the main thread only
## hangs them up.

const SIDE: float = 256.0

@export var reach: float = 1500.0
## Squares go when they are so much further away, metres.
@export var keeps: float = 300.0
## The flier looks so far ahead, seconds.
@export var look_ahead: float = 3.0
@export var tasks_at_once: int = 4
@export var budget_ms: float = 1.0
## Leaves nearer to the camera than this draw back: it hangs behind whoever flies low between them, metres.
@export var draws_back: float = 6.0

## Its zero never changes: this whole node is moved instead.
var shape: StreamShape
## WorldStream says where the player is; else they are looked for here.
var led: bool = false
## The place they stand around: seen with it, gone with it.
var home: Node
## Not seen until all are there.
var waits: bool = false
## Here a place stands with its own trees; in the numbers of this node. No size = nowhere.
var hole := Rect2()

## Square of the country -> Node3D, or null while it is planned or empty.
var _squares: Dictionary[Vector2i, Node3D] = {}
## Where its trees stand, from its own zero.
var _trunks: Dictionary[Vector2i, PackedVector2Array] = {}
var _tasks: Dictionary[Vector2i, int] = {}
var _done: Array[Array] = []
var _lock := Mutex.new()
var _material: ShaderMaterial
var _flier := Vector2.ZERO
## Squares that are missing, the most urgent one last, and for which spot that was found out.
var _wanted: Array[Vector2i] = []
var _stale: bool = false
var _wanted_for := Vector2.INF
## Squares that were planned with another hole, and must be planned again.
var _cut_by: Dictionary[Vector2i, Rect2] = {}
var _near: NearWoods

## Which cores ask about the land just now: each has its own view of it, used again for the next square.
var _views: Array[SquareLand] = []


func _init(land: StreamShape) -> void:
	name = "Woods"
	shape = land
	_material = TreeKinds.material().duplicate()
	_material.set_shader_parameter(&"draws_back", draws_back)
	TreeKinds.show_always(_material, TreeKinds.Shape.TINY)
	_near = NearWoods.new(land)
	add_child(_near)


func _process(delta: float) -> void:
	if not is_instance_valid(home):
		queue_free()
		return
	visible = not waits and (not home is Node3D or (home as Node3D).is_visible_in_tree())
	if led or not home.can_process():
		return
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player != null:
		follow(player.global_position, player.velocity, delta)


## A place stands here from now on, with its own trees; in the numbers of this node.
func keep_out(from: Rect2) -> void:
	hole = from
	_near.keep_out(from)
	for square: Vector2i in _squares.keys():
		_show(square)
		if _cut_by.has(square) and _cut_by[square] != _cut(square):
			_plan_again(square)


## The next place will stand here, see NearWoods; no size = it does not come after all.
func expect(next: Rect2) -> void:
	_near.expect(next)


func is_ready_for_next() -> bool:
	return _near.is_ready_for_next()


## The part of a square that the hole takes, if it takes some and leaves some; else nothing.
func _cut(square: Vector2i) -> Rect2:
	var side := Rect2(_middle(square) - Vector2.ONE * SIDE * 0.5, Vector2.ONE * SIDE)
	return Rect2() if hole.grow(0.5).encloses(side) else side.intersection(hole.grow(-0.5)) if hole.has_area() else Rect2()


func _show(square: Vector2i) -> void:
	if _squares.get(square) != null:
		_squares[square].visible = not (hole.has_area() and hole.has_point(_middle(square)) and not _cut(square).has_area())


func _plan_again(square: Vector2i) -> void:
	if not _tasks.has(square):
		_tasks[square] = Ahead.add(_plan.bind(square, _cut(square)), true, "square of woods")


## Before anybody sees it: all squares within so many metres at once. Any core may ask.
func plan_now(within: float) -> void:
	var squares: Array[Vector2i] = _around(Vector2.ZERO, within)
	Ahead.share_out(func(i: int) -> void: _plan(squares[i], _cut(squares[i])), squares.size())
	for one: Array in _done:
		_take(one)
	_done.clear()


## Light of the night sky on the trees, 0-1.
func fill_night(share: float) -> void:
	_material.set_shader_parameter(&"night_fill", share)


## at and velocity in the world, once per frame.
func follow(at: Vector3, velocity: Vector3, delta: float) -> void:
	var here: Vector3 = at - position
	_flier = Vector2(here.x, here.z)
	var soon: Vector2 = _flier + Vector2(velocity.x, velocity.z) * look_ahead
	_hang_up()
	if soon.distance_to(_wanted_for) > SIDE * 0.25:
		_wanted_for = soon
		# In one frame the old ones go, in the next one new ones are looked for.
		_drop(soon)
		_stale = true
	elif _stale:
		_stale = false
		_wanted = _missing(soon)
	_order()
	_near.follow(here, velocity, delta)
	# There the full trees stand, and here the ones that stand for a few give way.
	_material.set_shader_parameter(&"far_until", _near.until())


## Everything near by is there?
func is_complete() -> bool:
	if not _tasks.is_empty() or not _done.is_empty():
		return false
	return _around(_flier, reach).all(func(square: Vector2i) -> bool: return _squares.has(square))


## Squares within the last reach that are neither there nor known to be empty.
func holes() -> int:
	var missing: int = 0
	for square: Vector2i in _around(_flier, reach - keeps):
		if not _squares.has(square) or _tasks.has(square):
			missing += 1
	return missing


## How far away the nearest square is that is missing now, metres; INF = none.
func nearest_hole() -> float:
	var nearest: float = INF
	for square: Vector2i in _around(_flier, reach - keeps):
		if not _squares.has(square) or _tasks.has(square):
			nearest = minf(nearest, _middle(square).distance_to(_flier))
	return nearest


func count() -> int:
	return _squares.size()


## Trees within so many metres of a point in the world.
func trees_near(at: Vector2, far: float) -> PackedVector2Array:
	var here: Vector2 = at - Vector2(position.x, position.z)
	var found: PackedVector2Array = _near.trees_near(here, far, at - here)
	if _near.until().x >= far:
		return found
	for square: Vector2i in _trunks:
		if _middle(square).distance_to(here) < far + SIDE:
			for trunk: Vector2 in _trunks[square]:
				if trunk.distance_to(here) < far:
					found.append(trunk + at - here)
	return found


## The place in the middle is gone.
func fill_hole() -> void:
	keep_out(Rect2())


## Not when it leaves the tree: it goes from one place into the next.
func _notification(what: int) -> void:
	if what != NOTIFICATION_PREDELETE:
		return
	for square: Vector2i in _tasks:
		WorkerThreadPool.wait_for_task_completion(_tasks[square])
	_tasks.clear()
	for one: Array in _done:
		if one[1] != null:
			(one[1] as Node).free()
	_done.clear()


func is_idle() -> bool:
	return _tasks.values().all(WorkerThreadPool.is_task_completed)


func _order() -> void:
	# A square with nothing on it near by is a hole beside the player, the others are far away.
	while _tasks.size() < tasks_at_once and Ahead.has_room(not _wanted.is_empty() and _middle(_wanted[-1]).distance_to(_flier) > SIDE * 2.0) and not _wanted.is_empty():
		var square: Vector2i = _wanted.pop_back()
		if _squares.has(square):
			continue
		_squares[square] = null
		_tasks[square] = Ahead.add(_plan.bind(square, _cut(square)), true, "square of woods")


## Squares that are missing around a point, the nearest one last.
func _missing(around: Vector2) -> Array[Vector2i]:
	var found: Array[Array] = []
	# Also beside the flier: at full speed these lie at the very end of the reach ahead.
	var near: Dictionary[Vector2i, bool] = {}
	for square: Vector2i in _around(around, reach) + _around(_flier, reach):
		if not _squares.has(square) and not near.has(square):
			near[square] = true
			found.append([_middle(square).distance_squared_to(around), square])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var squares: Array[Vector2i] = []
	for one: Array in found:
		squares.append(one[1])
	return squares


func _around(point: Vector2, far: float) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	var swiss: Vector2 = shape.to_swiss(point.x, point.y)
	var most: int = ceili(far / SIDE)
	var under := Vector2i((swiss / SIDE).floor())
	# In Swiss coordinates and squares, without asking the shape each time.
	var here: Vector2 = swiss / SIDE - Vector2(under) - Vector2(0.5, 0.5)
	var far_squared: float = (far / SIDE) ** 2
	for y: int in range(-most, most + 1):
		for x: int in range(-most, most + 1):
			if here.distance_squared_to(Vector2(x, y)) < far_squared:
				found.append(under + Vector2i(x, y))
	return found


func _middle(square: Vector2i) -> Vector2:
	return shape.from_swiss((Vector2(square) + Vector2(0.5, 0.5)) * SIDE)


func _drop(soon: Vector2) -> void:
	for square: Vector2i in _squares.keys():
		var middle: Vector2 = _middle(square)
		if not _tasks.has(square) and minf(middle.distance_to(_flier), middle.distance_to(soon)) > reach + keeps:
			if _squares[square] != null:
				GentleEnd.let_go(_squares[square])
			_squares.erase(square)
			_trunks.erase(square)
			_cut_by.erase(square)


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
		_take(one)


## One planned square: [square, its trees or null, the trunks, what the hole took of it].
func _take(one: Array) -> void:
	var square: Vector2i = one[0]
	if _squares.get(square) != null:
		GentleEnd.let_go(_squares[square])
	_squares[square] = one[1]
	_trunks[square] = one[2]
	_cut_by[square] = one[3]
	if one[3] != _cut(square):
		# The hole has moved meanwhile.
		_plan_again(square)
	if one[1] != null:
		add_child(one[1])
		_show(square)


## On another core: a view of the land that nobody else uses, for this part of it.
func _borrow(around: Rect2) -> SquareLand:
	_lock.lock()
	var view: SquareLand = _views.pop_back() if not _views.is_empty() else null
	_lock.unlock()
	if view == null:
		view = SquareLand.like(shape)
	view.go_to(around)
	return view


func _give_back(view: SquareLand) -> void:
	view.let_go()
	_lock.lock()
	_views.append(view)
	_lock.unlock()


## On another core. Same square, same trees.
func _plan(square: Vector2i, cut: Rect2) -> void:
	var middle: Vector2 = _middle(square)
	var land: SquareLand = _borrow(Rect2(middle - Vector2.ONE * (SIDE * 0.5 + 20.0), Vector2.ONE * (SIDE + 40.0)))
	var spots := TreeSpots.on(land)
	var origin := Vector3(middle.x, land.compute_height(middle.x, middle.y), middle.y)
	var places: Dictionary[String, Array] = {}
	var customs: Dictionary[String, Array] = {}
	var trunks := PackedVector2Array()
	@warning_ignore("integer_division")
	var across: int = TreeSpots.ACROSS / TreeSpots.BLOCK
	for row: int in across:
		for column: int in across:
			var one: TreeSpots.One = spots.of_block(square * across + Vector2i(column, row))
			if one == null:
				continue
			var foot := Vector2(one.place.origin.x, one.place.origin.z)
			if cut.has_area() and cut.has_point(foot):
				continue
			trunks.append(foot)
			var group: String = "flown_beech" if TreeKinds.is_leafy(one.kind) else "tiny_larch" if one.kind == "larch" else "tiny_conifer"
			if not places.has(group):
				places[group] = [] as Array[Transform3D]
				customs[group] = [] as Array[Color]
			(places[group] as Array[Transform3D]).append(one.place)
			(customs[group] as Array[Color]).append(spots.custom_at(one.kind, foot.x, foot.y))
	var made: Node3D = null
	for group: String in places:
		if made == null:
			made = Node3D.new()
		made.add_child(Planting.make(TreeKinds.far(group), places[group], customs[group], origin, _material))
	_give_back(land)
	_lock.lock()
	_done.append([square, made, trunks, cut])
	_lock.unlock()
