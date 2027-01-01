class_name LabHall
extends Node3D
## The line: all mechanics side by side along one straight way. The way runs
## along x at z = 0 to 9, every lane goes off to -z. In the group "lab" for the
## interface, which shows list, versions, numbers and cards.

signal lane_changed(id: StringName)
signal version_changed(id: StringName, version: StringName)

## In this order along the way.
const LANES: Array[String] = [
	"res://scripts/lab/lanes/lane_moves.gd",
	"res://scripts/lab/lanes/lane_swim.gd",
	"res://scripts/lab/lanes/lane_sword.gd",
	"res://scripts/lab/lanes/lane_weapons.gd",
	"res://scripts/lab/lanes/lane_fight.gd",
	"res://scripts/lab/lanes/lane_bow.gd",
	"res://scripts/lab/lanes/lane_hook.gd",
	"res://scripts/lab/lanes/lane_bomb.gd",
	"res://scripts/lab/lanes/lane_boomerang.gd",
	"res://scripts/lab/lanes/lane_moving.gd",
	"res://scripts/lab/lanes/lane_felling.gd",
	"res://scripts/lab/lanes/lane_rock.gd",
	"res://scripts/lab/lanes/lane_swinging.gd",
	"res://scripts/lab/lanes/lane_carry.gd",
	"res://scripts/lab/lanes/lane_fishing.gd",
	"res://scripts/lab/lanes/lane_smithing.gd",
	"res://scripts/lab/lanes/lane_music.gd",
	"res://scripts/lab/lanes/lane_plank.gd",
	"res://scripts/lab/lanes/lane_horse.gd",
	"res://scripts/lab/lanes/lane_car.gd",
	"res://scripts/lab/lanes/lane_snow.gd",
	"res://scripts/lab/lanes/lane_boat.gd",
	"res://scripts/lab/lanes/lane_log.gd",
	"res://scripts/lab/lanes/lane_wingsuit.gd",
	"res://scripts/lab/lanes/lane_aeroplane.gd",
	"res://scripts/lab/lanes/lane_helicopter.gd",
	"res://scripts/lab/lanes/lane_jet.gd",
]
## Other places one gets to from here, by the id that Journey.travel() knows.
const DOORS: Array[Dictionary] = [
	{"id": &"dev", "title": "Old practice ground", "title_de": "Alter Übungsplatz"},
	{"id": &"lab_collection", "title": "Collection", "title_de": "Sammlung"},
	{"id": &"lab_meadow", "title": "Meadow and wood", "title_de": "Wiese und Wald"},
	{"id": &"lab_high", "title": "Rock and snow", "title_de": "Fels und Schnee"},
	{"id": &"lab_shore", "title": "Lake shore", "title_de": "Seeufer"},
	{"id": &"lab_gorge", "title": "Brook in the gorge", "title_de": "Bach in der Schlucht"},
	{"id": &"lab_village", "title": "Village street", "title_de": "Dorfstrasse"},
]
## So many lanes stand when the hall opens; the others are built meanwhile on
## another core and join one by one, far away along the way.
const AT_ONCE: int = 2
const WAY_WIDE: float = 9.0
const FLOOR_HALF: float = 1500.0
const FLOOR_THICK: float = 20.0
## The guiding line runs along the way here, z and width.
const LINE: float = 4.0
const LINE_WIDE: float = 0.22
## One arrives so far inside a lane, before its pads.
const ARRIVES: float = 0.8

## Lanes that a test wants to try as well, after the others.
static var trying: Array[String] = []

## For the interface: id, title, title_de, card, versions.
var lanes: Array[Dictionary] = []
var doors: Array[Dictionary] = DOORS
## The lane one stands in, "" = none.
var current: StringName = &""

var _lanes: Array[LabLane] = []
var _gates: Array[LabPad] = []
## Lanes that are not in the scene yet, the next one first, and the task that builds it.
var _waiting: Array[LabLane] = []
var _task: int = -1
## The first of them, while it comes into the scene piece by piece.
var _entry: LaneEntry
var _grounds: Array[LabGround] = []


func _init() -> void:
	add_to_group(&"lab")
	LabShape.names = {}
	var all: Array[String] = LANES + trying
	for i: int in all.size():
		var one: LabLane = (load(all[i]) as GDScript).new()
		one.name = String(one.id).to_pascal_case()
		one.number = i + 1
		one.hall = self
		one.position.x = 0.0 if i == 0 else _lanes[i - 1].position.x + (_lanes[i - 1].wide + one.wide) * 0.5
		_lanes.append(one)
		LabShape.names[one.words()] = Vector2(one.position.x, -ARRIVES)
		var ground: LabGround = one.land()
		if ground != null:
			ground.middle.x = one.position.x
			_grounds.append(ground)
			LabShape.grounds.append(ground)
		if i < AT_ONCE:
			add_child(one)
		else:
			_waiting.append(one)
		lanes.append({id = one.id, title = one.title, title_de = one.title_de, card = one.card, versions = one.versions()})


## Only its own: the next hall may stand already.
func _exit_tree() -> void:
	if _task >= 0:
		Ahead.wait_for(_task)
		_task = -1
	if _entry != null:
		_entry.drop()
		_entry = null
	# On a journey the lanes that stand are taken away one by one, before the hall.
	for i: int in _waiting.size():
		if is_instance_valid(_waiting[i]) and _waiting[i].get_parent() == null:
			_waiting[i].free()
	_waiting.clear()
	for one: LabGround in _grounds:
		LabShape.grounds.erase(one)


func build_ahead() -> void:
	TreeKinds.near("beech")
	_floor()
	var from: float = -LabLane.USUAL_WIDE * 1.5
	var to: float = _lanes[-1].position.x + _lanes[-1].wide * 0.5
	add_child(LabParts.slab(Vector3((from + to) * 0.5, -0.015, WAY_WIDE * 0.5), Vector3(to - from, 0.05, WAY_WIDE), LabParts.WAY))
	var last: float = _lanes[-1].position.x
	var first: float = -LabLane.USUAL_WIDE
	add_child(LabParts.slab(Vector3((first + last) * 0.5, 0.0, LINE), Vector3(last - first + LINE_WIDE, 0.04, LINE_WIDE), LabParts.ACCENT))
	for i: int in DOORS.size():
		_gate(DOORS[i], Vector3(-LabLane.USUAL_WIDE - i * 4.0, 0, 0.5))


## Level and wide, left open where a lane has sunk ground. Lanes stand side by
## side, so the openings never lie one behind the other.
func _floor() -> void:
	var body := StaticBody3D.new()
	add_child(body)
	var from: float = -FLOOR_HALF
	for one: LabGround in _grounds:
		if not one.sunk:
			continue
		var hole := Rect2(one.area.position + one.middle, one.area.size)
		_piece(body, Rect2(from, -FLOOR_HALF, hole.position.x - from, FLOOR_HALF * 2.0))
		_piece(body, Rect2(hole.position.x, -FLOOR_HALF, hole.size.x, hole.position.y + FLOOR_HALF))
		_piece(body, Rect2(hole.position.x, hole.end.y, hole.size.x, FLOOR_HALF - hole.end.y))
		from = hole.end.x
	_piece(body, Rect2(from, -FLOOR_HALF, FLOOR_HALF - from, FLOOR_HALF * 2.0))


func _piece(body: StaticBody3D, area: Rect2) -> void:
	var middle: Vector2 = area.get_center()
	var form := BoxShape3D.new()
	form.size = Vector3(area.size.x, FLOOR_THICK, area.size.y)
	var shape := CollisionShape3D.new()
	shape.shape = form
	shape.position = Vector3(middle.x, -FLOOR_THICK * 0.5, middle.y)
	body.add_child(shape)
	# Seen a little lower, so that the light floor of way and lanes lies on it.
	var seen: MeshInstance3D = LabParts.slab(Vector3(middle.x, -0.55, middle.y), Vector3(area.size.x, 1.0, area.size.y), LabParts.FLOOR)
	seen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(seen)


func _ready() -> void:
	Ahead.finish(self)
	# While the hall is still being loaded, not at the first tree that joins.
	FirstBlow.prepare(self)


## From the way one also looks past the signs of the neighbours.
func _clear_the_view(delta: float) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	var camera: Camera3D = get_viewport().get_camera_3d()
	if player == null or camera == null:
		return
	var chest: Vector3 = player.global_position + Vector3.UP * 1.1
	for one: LabLane in _lanes:
		if one not in _waiting and absf(one.position.x - chest.x) < one.wide * 0.5 + 8.0:
			one.signs_make_way(camera.global_position, chest, delta)


func _process(delta: float) -> void:
	_clear_the_view(delta)
	if _waiting.is_empty():
		return
	elif Journey.is_busy():
		return
	elif _entry != null:
		if _entry.go_on(self):
			_stands()
	elif _task < 0:
		_task = Ahead.add(Ahead.build.bind(_waiting[0]), false, "lane of the lab")
	elif WorkerThreadPool.is_task_completed(_task):
		_begin_entry()


func _begin_entry() -> void:
	if _task >= 0:
		Ahead.wait_for(_task)
		_task = -1
	if not _waiting[0].has_meta(Ahead.BUILT):
		Ahead.build(_waiting[0])
	_entry = LaneEntry.new(_waiting[0])


## The first waiting lane stands at once, waited for if need be.
func _join() -> void:
	if _entry == null:
		_begin_entry()
	_entry.finish(self)
	_stands()


func _stands() -> void:
	_entry = null
	_waiting.pop_front()


## A race looks at the player wherever they are: that of the next lane must not start.
## Asked anew all the time, for a lane may put up its race late, and anywhere below itself.
func _only_its_races() -> void:
	for race: Node in get_tree().get_nodes_in_group(Race.GROUP):
		var of: Node = race.get_parent()
		while of != null and not of is LabLane:
			of = of.get_parent()
		if of != null:
			race.process_mode = Node.PROCESS_MODE_INHERIT if (of as LabLane).id == current else Node.PROCESS_MODE_DISABLED


## A white frame with a plate inside.
func _gate(door: Dictionary, at: Vector3) -> void:
	for side: float in [-1.0, 1.0]:
		LabParts.box(self, at + Vector3(side * 1.25, 0, 0), Vector3(0.25, 2.9, 0.4))
	LabParts.box(self, at + Vector3(0, 2.9, 0), Vector3(2.75, 0.5, 0.4))
	LabParts.sign_at(self, Words.of(door, "title"), at + Vector3(0, 3.15, 0.22), 0.16)
	add_child(LabParts.slab(Vector3(at.x, 0.0, (LINE + at.z) * 0.5), Vector3(LINE_WIDE, 0.044, LINE - at.z), LabParts.ACCENT))
	var pad := LabPad.new(at, "↑")
	pad.is_chosen = true
	pad.stepped_on.connect(go_through.bind(StringName(door.id)))
	add_child(pad)
	_gates.append(pad)


func _physics_process(_delta: float) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player == null or Journey.is_busy() or _passes(player):
		return
	var inside: LabLane = _lane_at(player.global_position)
	var now: StringName = inside.id if inside != null else &""
	if now != current:
		var before: LabLane = lane(current)
		if before != null and before.keeps(player):
			return
		current = now
		if before != null:
			before.leave(player)
		# Nothing the lane before gave stays: no tool, no line of keys.
		player.put_away()
		Prompt.end_hints(0.0)
		if inside != null:
			inside.arrive(player)
		lane_changed.emit(now)
	_only_its_races()
	if inside != null:
		inside.look_at_pads(player)
	for gate: LabPad in _gates:
		gate.look(player)


## Whoever came in a vehicle of their own, not one of a lane, drives and flies over all lanes undisturbed.
func _passes(player: Player) -> bool:
	if Creative.is_from_page(player.other_way):
		return true
	var drives := player.other_way as Driving
	return drives != null and not _lanes.any(func(one: LabLane) -> bool: return one.is_ancestor_of(drives.what))


func go_to(id: StringName) -> void:
	var to: LabLane = lane(id)
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if to == null or player == null:
		return
	player.put_away()
	if player.other_way != null:
		player.on_foot()
	player.put_at(to.position + Vector3(0, 0.05, -ARRIVES), 0.0)


## The next lane, or the one before with -1; after the last comes the first.
func step(by: int) -> void:
	go_to(_lanes[posmod(_lanes.find(lane(current)) + by, _lanes.size())].id)


func put_back(id: StringName) -> void:
	lane(id).put_back()


func choose(id: StringName, version: StringName) -> void:
	lane(id).choose_version(version)
	lane(id).paint_pads()
	version_changed.emit(id, version)


func chosen(id: StringName) -> StringName:
	return lane(id).chosen()


func numbers(id: StringName) -> Array:
	return lane(id).numbers()


func go_through(door: StringName) -> void:
	if not Journey.is_busy():
		Journey.travel(door)


## Every lane that is asked for stands: if it is not built yet, that happens now.
func lane(id: StringName) -> LabLane:
	for one: LabLane in _lanes:
		if one.id == id:
			return _standing(one)
	return null


func _standing(one: LabLane) -> LabLane:
	if one in _waiting:
		if _waiting[0] != one:
			if _task >= 0 or _entry != null:
				_join()
			_waiting.erase(one)
			_waiting.push_front(one)
		_join()
	return one


func _lane_at(at: Vector3) -> LabLane:
	for one: LabLane in _lanes:
		if absf(at.x - one.position.x) < one.wide * 0.5 and at.z < 0.0 and at.z > -one.long - 10.0:
			return _standing(one)
	return null
