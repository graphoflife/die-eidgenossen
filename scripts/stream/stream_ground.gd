class_name StreamGround
extends Node3D
## Ground to stand on by square, where no place stands: the very triangles of the finest net of the
## far land, so that feet and wheels touch what one sees. With points every 4 m, not every 2 as drawn, feet sank up to
## 1.7 m into rough land (tools/ground_gap_test.tscn). Other cores calculate them, below
## whoever flies low and along the way. Hangs below WorldStream, not in the place: it carries
## until the ground of the next place is awake.

const NOWHERE := Vector4(INF, INF, INF, INF)
## As FarLand.FINE_CELL.
const CELL: float = 2.0
const CELLS: int = 32
const SIDE: float = CELL * CELLS

## So far around the eye there is ground, metres: whoever is higher needs a smaller circle.
@export var reach: float = 310.0
## The smallest circle, also around the way ahead.
@export var least: float = 150.0
## And so far ahead, seconds.
@export var look_ahead: float = 4.0
## The whole circle is laid also around where one will be in a moment: a tile takes a few pictures, seconds
## and metres at most.
@export var leads := Vector2(0.6, 180.0)
@export var most_ahead: float = 400.0
## Nobody higher than this needs any.
@export var low: float = 500.0
## One core is quick enough even for a jet, 40 squares of 7 ms each second. See Ahead.SHARE.
@export var tasks_at_once: int = 1
## What is needed is looked up again after so many metres, or when the way ahead has changed by so many.
@export var looks_after: float = 16.0
@export var budget_ms: float = 0.6

## Its zero never changes: this whole node is moved instead.
var shape: StreamShape
## Half the side of the place that still stands around the first zero: it has its own ground. A tile that lies
## across its end is laid without that part, and once more when the place has gone.
var hole: float = 0.0:
	set(value):
		for tile: Vector2i in _tiles.keys():
			if _is_cut(tile):
				_tiles[tile].queue_free()
				_tiles.erase(tile)
		hole = value
		if hole == 0.0:
			place = null
		_wanted_for = NOWHERE
## Steps in which somebody stood where the ground was late, for tests.
var late: int = 0
## Half the side of a patch of the next place, and so far from its middle a new one is laid, metres.
const PATCH: int = 64
const PATCH_REACH: float = 30.0

## The place that is seen already while its own ground still wakes.
var _next: TrueShape
## The patches of it, the last one below the traveller.
var _patch_at := Vector3.INF
var _tiles: Dictionary[Vector2i, StaticBody3D] = {}
## Being calculated, or calculated and not yet hung up.
var _tasks: Dictionary[Vector2i, int] = {}
var _done: Array[Array] = []
## Missing, the most urgent one last, and for which spot and way ahead that was found out.
var _wanted: Array[Vector2i] = []
var _wanted_for := NOWHERE
## How high one was then, metres.
var _wanted_over: float = INF
var _lock := Mutex.new()
## As in StreamSquares: a view of the land for each core.
var _views: Array[SquareLand] = []
var _grass: StreamGrass
## The place that stands in the hole, null = none.
var place: TrueShape
var _grass_task: int = -1


func _init(land: StreamShape) -> void:
	shape = land


func _ready() -> void:
	place = TerrainShape.shared() as TrueShape if hole > 0.0 else null
	_grass = StreamGrass.new(self)
	_grass_task = Ahead.add(Ahead.build.bind(_grass), false, "grass outside")


## at and velocity in the world, once per frame.
func follow(at: Vector3, velocity: Vector3) -> void:
	if _next != null:
		if Vector2(at.x - _patch_at.x, at.z - _patch_at.z).length() > PATCH_REACH:
			stand_on(_next, at)
		return
	if _grass_task >= 0 and WorkerThreadPool.is_task_completed(_grass_task):
		WorkerThreadPool.wait_for_task_completion(_grass_task)
		_grass_task = -1
		add_child(_grass)
	_hang_up()
	var here: Vector3 = at - position
	var point := Vector2(here.x, here.z)
	var over: float = here.y - shape.compute_height(point.x, point.y)
	if over > low:
		_wanted.clear()
		_wanted_for = NOWHERE
		_drop({})
		return
	var way: Vector2 = (Vector2(velocity.x, velocity.z) * look_ahead).limit_length(most_ahead)
	if Vector2(_wanted_for.x, _wanted_for.y).distance_to(point) > looks_after or Vector2(_wanted_for.z, _wanted_for.w).distance_to(way) > looks_after * 2.0 or absf(over - _wanted_over) > looks_after:
		_wanted_for = Vector4(point.x, point.y, way.x, way.y)
		_wanted_over = over
		_look_around(point, way, (Vector2(velocity.x, velocity.z) * leads.x).limit_length(leads.y), sqrt(maxf(reach * reach - over * over, least * least)))
	# Does not ask Ahead.has_room(): trees and towns had taken all of it, and nothing is needed sooner than this.
	while _tasks.size() < tasks_at_once and not _wanted.is_empty():
		var tile: Vector2i = _wanted.pop_back()
		if not _tiles.has(tile) and not _tasks.has(tile):
			_tasks[tile] = Ahead.add(_plan.bind(tile, hole), true, "ground to touch")


## First what lies around, the nearest before the rest, then along the way.
func _look_around(point: Vector2, way: Vector2, lead: Vector2, far: float) -> void:
	var keeps: Dictionary[Vector2i, float] = {}
	_add_around(keeps, point, far + looks_after, 0.0)
	if lead.length() > looks_after:
		_add_around(keeps, point + lead, far, 0.0)
	var stops: int = ceili(way.length() / SIDE)
	for i: int in range(1, stops + 1):
		_add_around(keeps, point + way * (float(i) / stops), least, far + way.length() * i / stops)
	_drop(keeps)
	var found: Array[Array] = []
	for tile: Vector2i in keeps:
		if not _tiles.has(tile) and not _tasks.has(tile) and not _is_in_hole(tile):
			found.append([keeps[tile], tile])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	_wanted.clear()
	for one: Array in found:
		_wanted.append(one[1])


## Also a square inside of the place, right at its end.
func has_heights(tile: Vector2i) -> bool:
	return _tiles.has(tile) or _is_in_hole(tile) and _farthest(tile) > hole - CELL


## In cells, not in metres; no number where a place stands. See _points().
func heights_of(tile: Vector2i) -> PackedFloat32Array:
	if not _tiles.has(tile):
		var nothing := PackedFloat32Array()
		nothing.resize((CELLS + 1) * (CELLS + 1))
		nothing.fill(NAN)
		return nothing
	return ((_tiles[tile].get_child(0) as CollisionShape3D).shape as HeightMapShape3D).map_data


## Can one stand here?
func is_there(at: Vector3) -> bool:
	return _tiles.has(_tile_of(Vector2(at.x - position.x, at.z - position.z)))


## Nobody waits for the ground: if the square below is not there yet, it is made now, about 5 ms.
func make_sure(at: Vector3) -> void:
	var tile: Vector2i = _tile_of(Vector2(at.x - position.x, at.z - position.z))
	if not _tiles.has(tile) and not _is_in_hole(tile):
		_hang(tile, _points(tile, hole))


## The next place is seen, but its ground sleeps for some pictures more: a piece of the very same one
## carries whoever is at this spot, given in the numbers of that place. The simple ground goes.
func stand_on(next: TrueShape, at: Vector3) -> void:
	if _next != next:
		_keep_beside(next)
		_grass.end()
	_next = next
	_wanted.clear()
	_patch_at = at
	var last: int = next.res - 1
	# Near the end of the place it is moved inwards, never cut: the engine turns a map that is not square into
	# single triangles, which took 43 ms in the picture of the change.
	var side: int = mini(PATCH * 2, last)
	var from := Vector2i(clampi(floori(at.x + next.half) - PATCH, 0, last - side), clampi(floori(at.z + next.half) - PATCH, 0, last - side))
	var to: Vector2i = from + Vector2i.ONE * side
	var points := PackedFloat32Array()
	for z: int in range(from.y, to.y + 1):
		points.append_array(next.heights.slice(z * next.res + from.x, z * next.res + to.x + 1))
	var map := HeightMapShape3D.new()
	map.map_width = to.x - from.x + 1
	map.map_depth = to.y - from.y + 1
	map.map_data = points
	var solid := CollisionShape3D.new()
	solid.shape = map
	var body := StaticBody3D.new()
	body.add_child(solid)
	add_child(body)
	body.global_position = Vector3((from.x + to.x) * 0.5 - next.half, 0.0, (from.y + to.y) * 0.5 - next.half)


## Only the tiles that lie wholly outside of the next place stay.
func _keep_beside(next: TrueShape) -> void:
	var square := Rect2(-position.x, -position.z, 0.0, 0.0).grow(next.half)
	for tile: Vector2i in _tiles.keys():
		if square.intersects(Rect2(Vector2(tile) * SIDE, Vector2.ONE * SIDE)):
			_tiles[tile].queue_free()
			_tiles.erase(tile)


## Not needed any more. What one could stand on goes at once, the rest, far away, by and by.
func go(at: Vector3) -> void:
	_grass.end()
	for body: Node3D in get_children():
		if body != _grass and Vector2(body.global_position.x - at.x, body.global_position.z - at.z).length() < SIDE * 2.0:
			body.queue_free()
	GentleEnd.let_go(self)


func is_idle() -> bool:
	return _tasks.values().all(WorkerThreadPool.is_task_completed) and (_grass_task < 0 or WorkerThreadPool.is_task_completed(_grass_task))


func _is_in_hole(tile: Vector2i) -> bool:
	return _farthest(tile) <= hole


## Partly in the hole.
func _is_cut(tile: Vector2i) -> bool:
	var middle: Vector2 = ((Vector2(tile) + Vector2(0.5, 0.5)) * SIDE).abs()
	return maxf(middle.x, middle.y) - SIDE * 0.5 < hole and _farthest(tile) > hole


## Metres to each side from zero.
func _farthest(tile: Vector2i) -> float:
	var middle: Vector2 = ((Vector2(tile) + Vector2(0.5, 0.5)) * SIDE).abs()
	return maxf(middle.x, middle.y) + SIDE * 0.5


func _exit_tree() -> void:
	for tile: Vector2i in _tasks:
		Ahead.wait_for(_tasks[tile])
	_tasks.clear()
	if _grass_task >= 0:
		Ahead.wait_for(_grass_task)
		_grass_task = -1
		_grass.free()


func _tile_of(point: Vector2) -> Vector2i:
	return Vector2i((point / SIDE).floor())


## Tiles that a circle touches -> how urgent, the smaller the sooner: metres to them, and what is added.
func _add_around(into: Dictionary[Vector2i, float], point: Vector2, far: float, later: float) -> void:
	var first: Vector2i = _tile_of(point - Vector2.ONE * far)
	var last: Vector2i = _tile_of(point + Vector2.ONE * far)
	for z: int in range(first.y, last.y + 1):
		for x: int in range(first.x, last.x + 1):
			var low_end: Vector2 = Vector2(x, z) * SIDE
			var away: float = point.distance_to(point.clamp(low_end, low_end + Vector2.ONE * SIDE))
			if away <= far:
				var tile := Vector2i(x, z)
				into[tile] = minf(into.get(tile, INF), away + later)


func _drop(wanted: Dictionary[Vector2i, float]) -> void:
	for tile: Vector2i in _tiles.keys():
		if not wanted.has(tile):
			GentleEnd.let_go(_tiles[tile])
			_tiles.erase(tile)


func _hang_up() -> void:
	var began: int = Time.get_ticks_usec()
	while Time.get_ticks_usec() - began < budget_ms * 1000.0:
		_lock.lock()
		var one: Array = _done.pop_front() if not _done.is_empty() else []
		_lock.unlock()
		if one.is_empty():
			return
		Ahead.wait_for(_tasks[one[0]])
		_tasks.erase(one[0])
		if one[2] != hole:
			# The place has gone meanwhile.
			_wanted_for = NOWHERE
		elif not _tiles.has(one[0]):
			_hang(one[0], one[1])


## As a map of heights, whose squares the engine divides as PlaneMesh does. The same triangles one by one took
## 2 to 4 ms to hang up, this 0.1. Its points lie 1 m apart: all of it is made CELL times larger.
func _hang(tile: Vector2i, points: PackedFloat32Array) -> void:
	var form := HeightMapShape3D.new()
	form.map_width = CELLS + 1
	form.map_depth = CELLS + 1
	form.map_data = points
	var solid := CollisionShape3D.new()
	solid.shape = form
	solid.scale = Vector3.ONE * CELL
	solid.position = Vector3(SIDE, 0.0, SIDE) * 0.5
	var body := StaticBody3D.new()
	body.position = Vector3(tile.x, 0.0, tile.y) * SIDE
	body.add_child(solid)
	add_child(body)
	_tiles[tile] = body


## On another core.
func _plan(tile: Vector2i, without: float) -> void:
	var points: PackedFloat32Array = _points(tile, without)
	_lock.lock()
	_done.append([tile, points, without])
	_lock.unlock()


## Heights in cells, not in metres: see _hang(). Where a point is no number the engine leaves a hole.
func _points(tile: Vector2i, without: float) -> PackedFloat32Array:
	var points := PackedFloat32Array()
	points.resize((CELLS + 1) * (CELLS + 1))
	_lock.lock()
	var land: SquareLand = _views.pop_back() if not _views.is_empty() else null
	_lock.unlock()
	if land == null:
		land = SquareLand.like(shape)
	land.go_to(Rect2(Vector2(tile) * SIDE, Vector2.ONE * SIDE))
	var i: int = 0
	for z: int in CELLS + 1:
		for x: int in CELLS + 1:
			var at: Vector2 = Vector2(tile.x * CELLS + x, tile.y * CELLS + z) * CELL
			points[i] = NAN if maxf(absf(at.x), absf(at.y)) < without else land.floor_at(at.x, at.y, true) / CELL
			i += 1
	land.let_go()
	_lock.lock()
	_views.append(land)
	_lock.unlock()
	return points
