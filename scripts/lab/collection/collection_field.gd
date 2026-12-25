class_name CollectionField
extends Node3D
## One group of the collection: its things in rows on white plinths. Each is made on
## another core and joins as soon as it is ready, so one can walk about meanwhile.

signal complete

## Inner breadth of a field.
const WIDE: float = 46.0
## Front of the first row.
const FRONT: float = -7.0
## Room to walk round every thing, and between two rows, metres.
const GAP: float = 1.5
const AISLE: float = 3.4
## Before a row with a heading.
const HEADING: float = 2.4
const EDGE: float = 0.08
const LEAST: float = 0.56
## Things lower than x stand on a plinth as high as y.
const PLINTHS: Array[Vector2] = [Vector2(0.62, 0.82), Vector2(1.3, 0.42), Vector2(INF, 0.12)]
## Milliseconds of one frame for putting things up.
const BUDGET: float = 4.0
## Made ahead at most, so that whoever walks on does not wait for much.
const AHEAD: int = 6

var group: CollectionGroup
var is_complete: bool = false

var _things: Array[Exhibit] = []
## First things of a line: thing -> word of the line.
var _headings: Dictionary[Exhibit, String] = {}
var _floor: MeshInstance3D
var _x: float = -WIDE * 0.5
var _z: float = FRONT
var _deep: float = 0.0
## The row that is being filled. It shows when it is full and stands in the middle.
var _row: Array[Node3D] = []
var _in_row: Array[Exhibit] = []
## Things made and not yet put up, in their order.
var _made: Array[Node3D] = []
var _lock := Mutex.new()
var _task: int = -1
var _next: int = 0
var _put_up: int = 0
var _stopped: bool = false


func _init(of: CollectionGroup) -> void:
	group = of
	group.fill()
	for one: Dictionary in group.lines:
		if not (one.things as Array[Exhibit]).is_empty():
			_headings[one.things[0]] = one.word
	_things = group.all()


func _ready() -> void:
	_floor = LabParts.slab(Vector3(0, -0.015, -0.5), Vector3(WIDE + 4.0, 0.05, 1.0), LabParts.WAY)
	add_child(_floor)
	_grow_floor()
	var whole: Node3D = group.extra()
	if whole != null:
		# Part of the land, so it knows its places by itself.
		whole.top_level = true
		add_child(whole)


# --- Making, on another core ----------------------------------------------------------

func _make() -> void:
	while _next < _things.size() and not _stopped and _waiting() < AHEAD:
		var node: Node3D = _things[_next].make.call()
		Ahead.build(node)
		_lock.lock()
		_made.append(node)
		_lock.unlock()
		_next += 1


func _waiting() -> int:
	_lock.lock()
	var count: int = _made.size()
	_lock.unlock()
	return count


## Nobody looks any more.
func stop() -> void:
	_stopped = true


func is_idle() -> bool:
	return _task < 0 or WorkerThreadPool.is_task_completed(_task)


func _exit_tree() -> void:
	_stopped = true
	if _task >= 0:
		Ahead.wait_for(_task)
		_task = -1
	for one: Node3D in _made:
		one.free()
	_made.clear()


func _process(_delta: float) -> void:
	if _stopped or is_complete:
		return
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		Ahead.wait_for(_task)
		_task = -1
	if _task < 0 and _next < _things.size() and _waiting() < AHEAD:
		_task = WorkerThreadPool.add_task(_make, false, "collection")
	var began: int = Time.get_ticks_usec()
	while _waiting() > 0 and Time.get_ticks_usec() - began < BUDGET * 1000.0:
		_lock.lock()
		var node: Node3D = _made.pop_front()
		_lock.unlock()
		_put(_things[_put_up], node)
		_put_up += 1
	if _put_up == _things.size():
		_close_row()
		is_complete = true
		complete.emit()


# --- Putting up -----------------------------------------------------------------------

func _put(one: Exhibit, node: Node3D) -> void:
	if _headings.has(one):
		_new_line(_headings[one])
	one.stand = Node3D.new()
	one.stand.name = one.word.replace(".", "_")
	one.stand.rotation.y = one.turn
	if not one.alive:
		node.process_mode = Node.PROCESS_MODE_DISABLED
	_join(one.stand)
	one.stand.add_child(node)
	if node.top_level:
		node.top_level = false
		node.transform = Transform3D.IDENTITY
	_calm(node)
	if not one.alive:
		_hide_strays(node)
	if one.area.has_area():
		_label(one, one.area.get_center().x, one.area.end.y, 0.0, one.area.size.x)
		_deep = maxf(_deep, one.area.size.y)
		_grow_floor()
		return
	var box: AABB = _size_of(one)
	one.times = Exhibit.enlarged(maxf(box.size.x, maxf(box.size.y, box.size.z)))
	one.stand.scale = Vector3.ONE * one.times
	box = AABB(box.position * one.times, box.size * one.times)
	var plinth: Vector2 = one.foot if one.foot != Vector2.ZERO else (Vector2(box.size.x, box.size.z) + Vector2.ONE * EDGE * 2.0).max(Vector2.ONE * LEAST)
	var room: Vector2 = plinth.max(Vector2(box.size.x, box.size.z))
	if _x > -WIDE * 0.5 and _x + room.x > WIDE * 0.5:
		_row.erase(one.stand)
		_new_row()
		_row.append(one.stand)
	_in_row.append(one)
	var middle := Vector3(_x + room.x * 0.5, 0, _z - room.y * 0.5)
	var high: float = _plinth_for(box.size.y)
	_join(LabParts.box(self, middle, Vector3(plinth.x, high, plinth.y)))
	one.stand.position = middle + Vector3.UP * high
	if one.foot == Vector2.ZERO:
		one.stand.position -= Vector3(box.get_center().x, 0, box.get_center().z)
	if not one.rooted:
		one.stand.position.y -= box.position.y
	one.area = Rect2(middle.x - room.x * 0.5, middle.z - room.y * 0.5, room.x, room.y)
	if not one.own_body:
		_make_solid(one, middle + Vector3.UP * high, box.size)
	_label(one, middle.x, middle.z + plinth.y * 0.5, high, plinth.x)
	_x += room.x + GAP
	_deep = maxf(_deep, room.y)
	_grow_floor()


func _plinth_for(height: float) -> float:
	for step: Vector2 in PLINTHS:
		if height < step.x:
			return step.y
	return PLINTHS[-1].y


## In the row, hidden until it is full.
func _join(part: Node3D) -> void:
	part.visible = false
	_row.append(part)
	if part.get_parent() == null:
		add_child(part)


func _close_row() -> void:
	var aside: float = 0.0
	if not _in_row.is_empty():
		aside = (WIDE * 0.5 - (_x - GAP)) * 0.5
	for part: Node3D in _row:
		part.position.x += aside
		part.visible = true
	for one: Exhibit in _in_row:
		one.area.position.x += aside
	_row.clear()
	_in_row.clear()


func _new_row() -> void:
	_close_row()
	_x = -WIDE * 0.5
	if _deep > 0.0:
		_z -= _deep + AISLE
	_deep = 0.0


func _new_line(word: String) -> void:
	_new_row()
	# The first heading of a group that has only one says nothing new.
	if group.lines.size() > 1:
		LabParts.floor_words(self, word, Vector3(0, 0, _z + 0.4), 0.42)
		_z -= HEADING - 1.0


func _grow_floor() -> void:
	var long: float = -_z + _deep + AISLE
	(_floor.mesh as BoxMesh).size.z = long
	_floor.position.z = -long * 0.5


## On the plinth, or on the floor before it when it is too low.
func _label(one: Exhibit, x: float, front: float, high: float, wide: float) -> void:
	var text: String = one.title() + ("" if one.times == 1.0 else "  ×%d" % roundi(one.times))
	var label: Label3D
	if high > 0.3:
		label = LabParts.sign_at(self, text, Vector3(x, high * 0.62, front + 0.012), 0.062)
	else:
		label = LabParts.floor_words(self, text, Vector3(x, 0, front + 0.35), clampf(wide * 0.07, 0.13, 0.28))
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	# Never breaks inside a word: a long one makes its sign smaller.
	label.autowrap_mode = TextServer.AUTOWRAP_WORD
	var room: float = maxf(wide * 0.94, LEAST) if high > 0.3 else wide + GAP * 0.6
	var longest: float = 0.0
	for part: String in text.split(" ", false):
		longest = maxf(longest, label.font.get_string_size(part, HORIZONTAL_ALIGNMENT_LEFT, -1, label.font_size).x)
	label.pixel_size = minf(label.pixel_size, room / (longest * 1.04))
	label.width = room / label.pixel_size
	label.line_spacing = -18.0
	label.visibility_range_end = maxf(label.visibility_range_end, 16.0)
	one.stand.set_meta(&"label", label)
	_join(label)


## Parts that place themselves in the world, as the ropes of a sail: at rest they
## would lie somewhere else.
func _hide_strays(node: Node3D) -> void:
	for part: Node in node.find_children("*", "Node3D", true, false):
		if (part as Node3D).top_level:
			(part as Node3D).visible = false


## It is only looked at: no blow, no hand, no driver and no sound finds it.
func _calm(node: Node) -> void:
	for one: Node in [node] + node.find_children("*", "", true, false):
		for name_of: StringName in one.get_groups():
			if not String(name_of).begins_with("_"):
				one.remove_from_group(name_of)
		if one is Interactable or one is AudioStreamPlayer3D or one is AudioStreamPlayer:
			one.queue_free()


## Size as it stands there turned, seen from its own foot.
func _size_of(one: Exhibit) -> AABB:
	var turned := Transform3D(one.stand.basis, Vector3.ZERO)
	if one.box.has_volume():
		return turned * one.box
	var whole := AABB()
	var seen: bool = false
	var from: Transform3D = one.stand.global_transform.affine_inverse()
	for part: Node in one.stand.find_children("*", "GeometryInstance3D", true, false):
		if not (part is MeshInstance3D or part is MultiMeshInstance3D):
			continue
		var shape := part as GeometryInstance3D
		var box: AABB = (turned * from * shape.global_transform) * shape.get_aabb()
		if box.size.is_zero_approx() or not _shows(shape, one.stand):
			continue
		whole = whole.merge(box) if seen else box
		seen = true
	return whole


## Is it meant to be seen? The row itself still hides.
static func _shows(part: Node, stand: Node) -> bool:
	while part != stand:
		if part is Node3D and not (part as Node3D).visible:
			return false
		part = part.get_parent()
	return true


func _make_solid(one: Exhibit, foot: Vector3, size: Vector3) -> void:
	var wide: Vector2 = Vector2(size.x, size.z) * 0.8 if one.foot == Vector2.ZERO else one.foot * 0.25
	if minf(wide.x, wide.y) < 0.05 or size.y < 0.05:
		return
	var body := StaticBody3D.new()
	var form := BoxShape3D.new()
	form.size = Vector3(wide.x, size.y * 0.95, wide.y)
	var shape := CollisionShape3D.new()
	shape.shape = form
	body.add_child(shape)
	body.position = foot + Vector3.UP * form.size.y * 0.5
	_join(body)
