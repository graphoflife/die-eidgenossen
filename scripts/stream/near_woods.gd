class_name NearWoods
extends Node3D
## Outside of what is built, every tree around the player on its own spot, as it will stand in the next
## place (TreeSpots): detailed, then simple, then tiny (RingTrees). Further away than until() StreamSquares
## shows one for a few; the shader lets the ones shrink and the others grow, by distance. That limit follows what is
## there: whoever is quicker than the trees sees the far ones a little longer, never a gap.

const SIDE: float = 64.0
const CELLS: int = int(SIDE / TreeSpots.STEP)

## Every tree stands so far around, metres, and is planned a little earlier.
@export var reach: float = 345.0
## From this share of it on they give way to the ones that stand for a few.
@export var whole: float = 0.88
@export var margin: float = 80.0
## Whoever is quick needs them farther ahead, seconds and metres at most.
@export var leads := Vector2(0.8, 200.0)
## Whoever is quicker or higher than this looks at the wood, not at trees, m/s and metres.
@export var too_quick: float = 400.0
@export var too_high: float = 320.0
## The limit moves outwards so quickly, metres per second.
@export var opens: float = 260.0
## By jet some 40 cells are needed a second, a third of the time of one core. More at once only hold up the picture:
## whoever makes things for the scene and the main thread wait for each other.
@export var tasks_at_once: int = 2
@export var budget_ms: float = 0.8

var shape: StreamShape
var _hole := Rect2()
## Where the next place will stand; no size = nobody knows. What the change will lay open is planted before, unseen.
var _next_hole := Rect2()
## Cell -> [its trees or null, the trunks, what the next hole takes of it].
var _ready_for_next: Dictionary[Vector2i, Array] = {}
## Of the cells being planned, those for the next place.
var _for_next: Dictionary[Vector2i, bool] = {}
var _cells: Dictionary[Vector2i, Node3D] = {}
var _trunks: Dictionary[Vector2i, PackedVector2Array] = {}
var _cut_by: Dictionary[Vector2i, Rect2] = {}
var _tasks: Dictionary[Vector2i, int] = {}
var _done: Array[Array] = []
var _lock := Mutex.new()
var _wanted: Array[Vector2i] = []
var _wanted_for := Vector2.INF
var _material: ShaderMaterial
var _ring := RingTrees.new()
var _open: float = 0.0
## As in StreamSquares: a view of the land for each core.
var _views: Array[SquareLand] = []


func _init(land: StreamShape) -> void:
	name = "NearWoods"
	shape = land
	_material = TreeKinds.material().duplicate()
	_tell()


func _ready() -> void:
	Quality.changed.connect(_renew_all)


## Between these distances the trees for a few turn into each for itself.
func until() -> Vector2:
	return Vector2(-2.0, -1.0) if _open < 40.0 else Vector2(_open * whole, _open)


func keep_out(from: Rect2) -> void:
	if _next_hole.has_area() and _next_hole.is_equal_approx(from):
		for cell: Vector2i in _ready_for_next:
			_put(cell, _ready_for_next[cell])
		_ready_for_next.clear()
	_hole = from
	expect(Rect2())
	# Each place says from where on its trees are tiny.
	_tell()


## The next place will stand here: whoever is near gets the woods beside it ready.
func expect(next: Rect2) -> void:
	_next_hole = next
	_for_next.clear()
	for cell: Vector2i in _ready_for_next:
		if _ready_for_next[cell][0] != null:
			GentleEnd.let_go(_ready_for_next[cell][0])
	_ready_for_next.clear()
	_wanted_for = Vector2.INF


## Nothing will be missing when the next place comes.
func is_ready_for_next() -> bool:
	return _next_hole.has_area() and _wanted_for != Vector2.INF and _wanted.is_empty() and _tasks.is_empty()


## here: in the numbers of this node.
func follow(here: Vector3, velocity: Vector3, delta: float) -> void:
	var flat := Vector2(here.x, here.z)
	_hang_up()
	var way := Vector2(velocity.x, velocity.z)
	var soon: Vector2 = flat + (way * 1.5).limit_length(maxf(margin, minf(way.length() * leads.x, leads.y)))
	if soon.distance_to(_wanted_for) > maxf(14.0, velocity.length() * 0.12):
		_wanted_for = soon
		var is_near: bool = velocity.length() < too_quick and here.y - shape.compute_height(flat.x, flat.y) < too_high
		_look_around(flat, soon, is_near)
	_order()
	var there: float = _whole_until(flat) if not _wanted.is_empty() or not _cells.is_empty() or not _tasks.is_empty() else reach
	var before: float = _open
	_open = minf(move_toward(_open, reach, opens * delta), there)
	if velocity.length() >= too_quick:
		_open = maxf(before - opens * 3.0 * delta, 0.0)
	if _open != before:
		_tell()
		visible = _open >= 40.0


## Trees within so many metres; to = added to each.
func trees_near(here: Vector2, far: float, to: Vector2) -> PackedVector2Array:
	var found := PackedVector2Array()
	for cell: Vector2i in _trunks:
		if _middle(cell).distance_to(here) < far + SIDE:
			for trunk: Vector2 in _trunks[cell]:
				if trunk.distance_to(here) < far:
					found.append(trunk + to)
	return found


## Tests: is every tree there that is wanted now?
func is_complete() -> bool:
	return _tasks.is_empty() and _wanted.is_empty() and _wanted_for != Vector2.INF


func is_idle() -> bool:
	return _tasks.values().all(WorkerThreadPool.is_task_completed)


func _tell() -> void:
	# Before the ring has opened so far, the simple ones end with it.
	var simple: Vector2 = TreeKinds.far_until() if until().y > TreeKinds.far_until().y else until()
	_material.set_shader_parameter(&"near_until", TreeKinds.near_until())
	_material.set_shader_parameter(&"far_until", simple)
	_ring.tell(simple, until())


## How far from here nothing is missing.
func _whole_until(here: Vector2) -> float:
	var nearest: float = reach
	for some: Array in [_wanted, _tasks.keys()]:
		for cell: Vector2i in some:
			# In the hole the place has its own: those are for the next one.
			if not _cells.has(cell) and not _is_inside(cell):
				var off: Vector2 = (_middle(cell) - here).abs() - Vector2.ONE * SIDE * 0.5
				nearest = minf(nearest, off.max(Vector2.ZERO).length())
	return nearest


func _look_around(here: Vector2, soon: Vector2, is_near: bool) -> void:
	var middle := Vector2i((shape.to_swiss(here.x, here.y) / SIDE).floor())
	# From here on in steps, without asking the shape for each of the 300.
	var origin: Vector2 = _middle(middle)
	var most: int = ceili((reach + margin * 2.0) / SIDE)
	var found: Array[Array] = []
	var keeps: Dictionary[Vector2i, bool] = {}
	var is_asked: Dictionary[Vector2i, bool] = {}
	if is_near:
		for y: int in range(-most, most + 1):
			for x: int in range(-most, most + 1):
				var cell: Vector2i = middle + Vector2i(x, y)
				var at: Vector2 = origin + Vector2(x, -y) * SIDE
				var away: float = minf(at.distance_to(here), at.distance_to(soon))
				if away > reach + margin + SIDE or _is_inside(cell):
					continue
				keeps[cell] = true
				if away < reach + margin and not _tasks.has(cell) and (not _cells.has(cell) or _cut_by[cell] != _cut(cell)):
					found.append([at.distance_squared_to(soon), cell])
					is_asked[cell] = true
	for cell: Vector2i in _cells.keys():
		if not keeps.has(cell):
			if _cells[cell] != null:
				GentleEnd.let_go(_cells[cell])
			_cells.erase(cell)
			_trunks.erase(cell)
			_cut_by.erase(cell)
	_for_next.clear()
	if is_near and _next_hole.has_area():
		_look_for_next(middle, most, here, soon, found, is_asked)
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	_wanted.clear()
	for one: Array in found:
		_wanted.append(one[1])


## Cells that will look different when the next place stands: after those that are missing now.
func _look_for_next(middle: Vector2i, most: int, here: Vector2, soon: Vector2, found: Array[Array], is_asked: Dictionary[Vector2i, bool]) -> void:
	var origin: Vector2 = _middle(middle)
	for y: int in range(-most, most + 1):
		for x: int in range(-most, most + 1):
			var cell: Vector2i = middle + Vector2i(x, y)
			var at: Vector2 = origin + Vector2(x, -y) * SIDE
			if minf(at.distance_to(here), at.distance_to(soon)) > reach + margin or _tasks.has(cell) or is_asked.has(cell) or _ready_for_next.has(cell) or _is_inside(cell, _next_hole):
				continue
			if (_is_inside(cell) or _cut(cell) != _cut(cell, _next_hole)):
				_for_next[cell] = true
				found.append([at.distance_squared_to(soon) + 1.0e9, cell])


func _order() -> void:
	while _tasks.size() < tasks_at_once and Ahead.has_room() and not _wanted.is_empty():
		var cell: Vector2i = _wanted.pop_back()
		var hole: Rect2 = _next_hole if _for_next.has(cell) else _hole
		_tasks[cell] = Ahead.add(_plan.bind(cell, _cut(cell, hole), hole), true, "trees near by")


func _hang_up() -> void:
	var began: int = Time.get_ticks_usec()
	while Time.get_ticks_usec() - began < budget_ms * 1000.0:
		_lock.lock()
		var one: Array = _done.pop_front() if not _done.is_empty() else []
		_lock.unlock()
		if one.is_empty():
			return
		var cell: Vector2i = one[0]
		# It has nothing more to do than to end.
		WorkerThreadPool.wait_for_task_completion(_tasks[cell])
		_tasks.erase(cell)
		if one[1] != null:
			add_child(one[1])
		if one[4] == _hole:
			_put(cell, one.slice(1, 4))
		elif one[4] == _next_hole:
			if one[1] != null:
				(one[1] as Node3D).visible = false
			_ready_for_next[cell] = one.slice(1, 4)
		else:
			# Planned for a place that does not come.
			_wanted_for = Vector2.INF
			if one[1] != null:
				(one[1] as Node).queue_free()


func _put(cell: Vector2i, made: Array) -> void:
	if _cells.get(cell) != null:
		GentleEnd.let_go(_cells[cell])
	_cells[cell] = made[0]
	_trunks[cell] = made[1]
	_cut_by[cell] = made[2]
	if made[0] != null:
		(made[0] as Node3D).visible = true


func _is_inside(cell: Vector2i, hole: Rect2 = _hole) -> bool:
	return hole.has_area() and hole.grow(0.5).encloses(_box(cell))


func _cut(cell: Vector2i, hole: Rect2 = _hole) -> Rect2:
	return Rect2() if not hole.has_area() or _is_inside(cell, hole) else _box(cell).intersection(hole.grow(-0.5))


func _box(cell: Vector2i) -> Rect2:
	return Rect2(_middle(cell) - Vector2.ONE * SIDE * 0.5, Vector2.ONE * SIDE)


func _middle(cell: Vector2i) -> Vector2:
	return shape.from_swiss((Vector2(cell) + Vector2(0.5, 0.5)) * SIDE)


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


## On another core: each tree of a cell of the country.
func _plan(cell: Vector2i, cut: Rect2, hole: Rect2 = Rect2()) -> void:
	var land: SquareLand = _borrow(_box(cell).grow(20.0))
	var spots := TreeSpots.on(land)
	var places: Dictionary[String, Array] = {}
	var customs: Dictionary[String, Array] = {}
	var trunks := PackedVector2Array()
	for row: int in CELLS:
		for column: int in CELLS:
			var one: TreeSpots.One = spots.tree(cell * CELLS + Vector2i(column, row))
			if one == null:
				continue
			var foot := Vector2(one.place.origin.x, one.place.origin.z)
			if cut.has_area() and cut.has_point(foot):
				continue
			trunks.append(foot)
			if not places.has(one.kind):
				places[one.kind] = [] as Array[Transform3D]
				customs[one.kind] = [] as Array[Color]
			(places[one.kind] as Array[Transform3D]).append(one.place)
			(customs[one.kind] as Array[Color]).append(spots.custom_at(one.kind, foot.x, foot.y))
	var made: Node3D = null
	for kind: String in places:
		if made == null:
			made = Node3D.new()
		_draw(made, kind, places[kind], customs[kind])
	if made != null:
		_ring.draw(made, places, customs, reach)
	_give_back(land)
	_lock.lock()
	_done.append([cell, made, trunks, cut, hole])
	_lock.unlock()


## Detailed and simple trees and the shadow of both.
func _draw(into: Node3D, kind: String, places: Array[Transform3D], customs: Array[Color]) -> void:
	var middle: Vector3 = places[0].origin
	var box: AABB = TreeKinds.box_of(places, middle)
	var spread: float = TreeKinds.spread_of(places, middle, box)
	var shaded: Array[Transform3D] = []
	for place: Transform3D in places:
		shaded.append(place.scaled_local(TreeKinds.shadow_scale(kind)))
	var near: MultiMeshInstance3D = Planting.make(TreeKinds.near(kind), places, customs, middle, _material)
	near.visibility_range_end = TreeKinds.near_until().y + spread
	var simple: MultiMeshInstance3D = Planting.make(TreeKinds.far(TreeKinds.KINDS[kind][0]), places, customs, middle, _material)
	simple.visibility_range_end = TreeKinds.far_until().y + spread
	var shadow: MultiMeshInstance3D = Planting.make(TreeKinds.far(TreeKinds.shadow_group(kind)), shaded, customs, middle, TreeKinds.shadow_material())
	shadow.visibility_range_end = 110.0 + spread
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	for part: MultiMeshInstance3D in [near, simple, shadow]:
		part.custom_aabb = box
		into.add_child(part)


## Another quality: how far the detailed ones reach is part of each cell.
func _renew_all() -> void:
	for cell: Vector2i in _cells:
		_cut_by[cell] = Rect2(0, 0, -1, -1)
	_wanted_for = Vector2.INF
	_tell()


func _notification(what: int) -> void:
	if what != NOTIFICATION_PREDELETE:
		return
	for cell: Vector2i in _tasks:
		WorkerThreadPool.wait_for_task_completion(_tasks[cell])
	for one: Array in _done:
		if one[1] != null:
			(one[1] as Node).free()
