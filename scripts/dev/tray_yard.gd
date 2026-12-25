class_name TrayYard
extends Node3D
## Trial of tray and crowd: a grey room with three tables and ten people, a low
## door, a barrel outside, up to six jugs. Whoever raises a hand is thirsty.

const MIDDLE := Vector2(-50.0, 8.0)
## Half width and half depth of the room; the door is in the +z wall.
const ROOM := Vector2(4.0, 3.5)
const WALL_HIGH: float = 2.4
const DOOR_X: float = -2.6
const DOOR_WIDE: float = 1.15
const LINTEL: float = 1.65
const STORE := Vector3(-0.6, 0, 5.4)
const JUGS: int = 9
const CHALK := Color(0.80, 0.80, 0.76, 0.0)

## Below this bow of the head, 0-1, one hits the lintel.
@export var bows_enough: float = 0.42

var ground: PracticeGround
var tray: Tray
var jugs: Array[WineJug] = []
var tables: Array[GuestTable] = []
var barrel := JugBarrel.new()
var served: int = 0
var broken: int = 0

var _shape: TerrainShape = TerrainShape.shared()
var _rng := RandomNumberGenerator.new()
var _sketch := MeshSketch.new()
var _body := StaticBody3D.new()
var _marks := Node3D.new()
var _before_z: float = 99.0
var _cheered: bool = false
var _knocked: bool = false


func _init(practice: PracticeGround) -> void:
	ground = practice


func _ready() -> void:
	_rng.seed = 23
	position = _shape.on_ground(MIDDLE) + Vector3.UP * 0.03
	add_child(_body)
	_room()
	_store()
	BuildingParts.add_mesh(self, _sketch)
	add_child(_marks)
	_table(Vector3(-2.0, 0, -1.9), 90.0, [Vector2(-0.5, 1), Vector2(0.5, 1), Vector2(-0.5, -1), Vector2(0.5, -1)], -1, 0.86)
	_table(Vector3(2.0, 0, -1.9), 90.0, [Vector2(-0.5, 1), Vector2(0.5, 1), Vector2(0.0, -1)], 1, 1.0)
	_table(Vector3(1.0, 0, 1.35), 0.0, [Vector2(-0.5, 1), Vector2(-0.5, -1), Vector2(0.5, -1)], -1, 1.16)
	var board: Station = ground.add_station(&"tray", MIDDLE + Vector2(-3.4, 7.6), 20.0, "Tray and crowd", "Begin again", begin_again)
	board.say_below(HandsYard.sign_text("tray_sign_1"))
	begin_again()
	ground.when_player_is_here(func(_player: Player) -> void: _camera_sees_past())


## Backs in the room must not push the camera about.
func _camera_sees_past() -> void:
	if ground.player() != null:
		for table: GuestTable in tables:
			ground.player().get_node("CameraRig").call("ignore", table.body)


func begin_again() -> void:
	var hands: TwoHands = ground.player().hands if ground.player() != null else null
	if is_instance_valid(tray):
		if hands != null and tray in hands.things:
			hands.drop(hands.things.find(tray))
		tray.queue_free()
	for old: WineJug in jugs:
		if is_instance_valid(old):
			if hands != null and old in hands.things:
				hands.drop(hands.things.find(old))
			old.queue_free()
	jugs.clear()
	for heap: Node in get_tree().get_nodes_in_group(&"shards"):
		heap.queue_free()
	for mark: Node in _marks.get_children():
		mark.queue_free()
	for table: GuestTable in tables:
		for guest: SeatedGuest in table.guests:
			guest.start_again()
	served = 0
	broken = 0
	_cheered = false
	tray = Tray.new()
	add_child(tray)
	tray.global_position = to_global(STORE + Vector3(-0.95, 0.80, 0))
	tray.gave.connect(_on_gave)
	tray.fell.connect(_on_fell)
	tray.saved.connect(func(thing: Carried) -> void: _nearest_table(thing.global_position).say_oh(thing.global_position))
	for i: int in JUGS:
		var jug := WineJug.new()
		add_child(jug)
		jug.global_position = to_global(STORE + Vector3(-0.40 + (i % 5) * 0.21, 0.80, -0.14 + 0.25 * floorf(i / 5.0)))
		jugs.append(jug)


func _nearest_table(at: Vector3) -> GuestTable:
	var best: GuestTable = tables[0]
	for table: GuestTable in tables:
		if table.global_position.distance_to(at) < best.global_position.distance_to(at):
			best = table
	return best


func inside(at: Vector3) -> bool:
	var here: Vector3 = to_local(at)
	return absf(here.x) < ROOM.x and absf(here.z) < ROOM.y


func _on_gave(thing: Carried) -> void:
	if thing is WineJug and (thing as WineJug).in_use:
		served += 1
		_chalk(served - 1, false)


func _on_fell(thing: Carried) -> void:
	broken += 1
	_chalk(broken - 1, true)
	var at: Vector3 = thing.global_position
	get_tree().create_timer(0.45).timeout.connect(func() -> void:
		if inside(at):
			for table: GuestTable in tables:
				table.laugh(at)
			if broken in [1, 4]:
				Lines.say("tray_fell", 3.4))


func _on_bumped(player: Player, guest: SeatedGuest) -> void:
	var away: Vector3 = player.global_position - guest.back_place()
	away.y = 0.0
	away = away.normalized()
	player.velocity += away * 1.6
	SkillSounds.play(self, &"fight_thud", guest.back_place() + Vector3.UP, -10.0, 1.4)
	if player.hands.things[0] is Tray:
		(player.hands.things[0] as Tray).nudge(away * 2.4)
	else:
		player.hands.felt.emit(0.3, 0.06)


func _process(_delta: float) -> void:
	var player: Player = ground.player()
	if player == null:
		return
	var far: bool = player.global_position.distance_to(global_position) > 45.0
	var mode: ProcessMode = Node.PROCESS_MODE_DISABLED if far else Node.PROCESS_MODE_INHERIT
	for table: GuestTable in tables:
		if table.process_mode != mode:
			table.process_mode = mode
			table.visible = not far
			table.hush(far)
	if far:
		return
	_door(player)
	if not _cheered and inside(player.global_position) and player.hands.things[0] == tray and tray.board.pieces.size() == 6 \
			and tray.things().all(func(one: Carried) -> bool: return one is WineJug and (one as WineJug).full > 0.9) and to_local(player.global_position).z < 1.6:
		_cheered = true
		for table: GuestTable in tables:
			table.say_oh(player.global_position + Vector3.UP * 1.4)
			table.drum()
		Lines.say("tray_six", 3.2)


## The lintel stops nobody. It only makes itself felt.
func _door(player: Player) -> void:
	var here: Vector3 = to_local(player.global_position)
	var through: bool = absf(here.x - DOOR_X) < DOOR_WIDE * 0.5 and (_before_z - ROOM.y) * (here.z - ROOM.y) <= 0.0 and absf(_before_z - here.z) < 1.0
	var way: float = signf(here.z - _before_z)
	_before_z = here.z
	if not through or player.bows() > bows_enough or player.other_way != null or player.moves.busy() and player.moves.kind != Moves.Kind.SPIN:
		return
	player.stagger(0.24, global_basis * Vector3(0, 0, -way * 1.4))
	SkillSounds.play(self, &"fight_thud", player.global_position + Vector3.UP * 1.6, 0.0, 1.25)
	SkillSounds.play(self, &"step_wood", player.global_position + Vector3.UP * 1.6, 2.0, 0.6)
	player.hands.felt.emit(0.7, 0.12)
	if player.hands.things[0] is Tray:
		(player.hands.things[0] as Tray).nudge(global_basis * Vector3(0, 0, way * 2.6))
	_nearest_table(player.global_position).laugh(player.global_position + Vector3.UP * 1.4)
	if not _knocked:
		_knocked = true
		Lines.say("tray_lintel", 3.4)


# --- Building -----------------------------------------------------------------------------------

func _table(at: Vector3, turn: float, seats: Array[Vector2], abstains: int, tone: float) -> void:
	var table := GuestTable.new()
	table.seats = seats
	table.abstains = abstains
	table.tone = tone
	table.random_seed = 5 + tables.size() * 11
	table.position = at
	table.rotation.y = deg_to_rad(turn)
	add_child(table)
	tables.append(table)
	for guest: SeatedGuest in table.guests:
		guest.bumped.connect(_on_bumped.bind(guest))


func _room() -> void:
	for i: int in 28:
		_sketch.box(Vector3(0, -0.02, -ROOM.y + (i + 0.5) * 0.25), Vector3(ROOM.x * 2.0, 0.05, 0.242), BuildingParts.shade(BuildingParts.PLANK, _rng, 0.12))
	BuildingParts.add_box(_body, Vector3(0, -0.10, 0), Vector3(ROOM.x * 2.0 + 0.2, 0.21, ROOM.y * 2.0 + 0.2))
	_wall(Vector3(-ROOM.x, 0, -ROOM.y), Vector3(ROOM.x, 0, -ROOM.y))
	_wall(Vector3(-ROOM.x, 0, ROOM.y), Vector3(-ROOM.x, 0, -ROOM.y))
	_wall(Vector3(ROOM.x, 0, ROOM.y), Vector3(ROOM.x, 0, -ROOM.y))
	var left: float = DOOR_X - DOOR_WIDE * 0.5
	var right: float = DOOR_X + DOOR_WIDE * 0.5
	_wall(Vector3(-ROOM.x, 0, ROOM.y), Vector3(left, 0, ROOM.y))
	_wall(Vector3(right, 0, ROOM.y), Vector3(ROOM.x, 0, ROOM.y))
	for x: float in [left, right]:
		_sketch.box(Vector3(x, LINTEL * 0.5, ROOM.y), Vector3(0.12, LINTEL, 0.24), BuildingParts.OLD_LOG)
	# Worn smooth by many foreheads.
	_sketch.box(Vector3(DOOR_X, LINTEL + 0.11, ROOM.y), Vector3(DOOR_WIDE + 0.36, 0.22, 0.26), BuildingParts.OLD_LOG * 1.25)
	_sketch.box(Vector3(DOOR_X, (LINTEL + 0.22 + WALL_HIGH) * 0.5, ROOM.y), Vector3(DOOR_WIDE, WALL_HIGH - LINTEL - 0.22, 0.14), BuildingParts.shade(BuildingParts.PLANK, _rng))
	# The slate for the chalk, beside the door.
	_sketch.box(Vector3(0.0, 1.55, ROOM.y - 0.11), Vector3(1.7, 0.62, 0.03), Color(0.035, 0.038, 0.042, 0.0))


func _wall(from: Vector3, to: Vector3) -> void:
	var along: Vector3 = to - from
	var turn := Basis(Vector3.UP, atan2(-along.z, along.x))
	const ROWS: int = 10
	for i: int in ROWS:
		_sketch.box((from + to) * 0.5 + Vector3(0, (i + 0.5) * WALL_HIGH / ROWS, 0), Vector3(along.length(), WALL_HIGH / ROWS - 0.012, _rng.randf_range(0.13, 0.17)), BuildingParts.shade(BuildingParts.PLANK, _rng, 0.2), turn)
	BuildingParts.add_box(_body, (from + to) * 0.5 + Vector3(0, WALL_HIGH * 0.5, 0), Vector3(along.length(), WALL_HIGH, 0.18), turn)


func _store() -> void:
	for k: int in 3:
		_sketch.box(STORE + Vector3(-0.25, 0.77, -0.22 + k * 0.22), Vector3(2.1, 0.05, 0.21), BuildingParts.shade(BuildingParts.PLANK, _rng))
	for x: float in [-1.15, 0.65]:
		_sketch.box(STORE + Vector3(x, 0.37, 0), Vector3(0.09, 0.74, 0.55), BuildingParts.OLD_LOG)
	BuildingParts.add_box(_body, STORE + Vector3(-0.25, 0.3975, 0), Vector3(2.1, 0.795, 0.68))
	barrel.position = STORE + Vector3(1.35, 0, 0)
	add_child(barrel)
	StreetProps.barrel(_sketch, Transform3D(Basis.IDENTITY, barrel.position), _rng)
	BuildingParts.add_box(_body, barrel.position + Vector3(0, 0.45, 0), Vector3(0.6, 0.9, 0.6))


## Strokes in bundles of five above; below, crosses for the shards.
func _chalk(number: int, cross: bool) -> void:
	if number >= 45:
		return
	var sketch := MeshSketch.new()
	var column: int = number % 25
	var at := Vector3(0.74 - column * 0.05 - floorf(column / 5.0) * 0.045, (1.76 - 0.16 * floorf(number / 25.0)) if not cross else 1.34, ROOM.y - 0.135)
	if cross:
		for lean: float in [-0.7, 0.7]:
			sketch.box(at, Vector3(0.010, 0.085, 0.004), CHALK, Basis(Vector3.BACK, lean))
	elif number % 5 == 4:
		sketch.box(at + Vector3(0.125, 0, -0.002), Vector3(0.010, 0.24, 0.004), CHALK, Basis(Vector3.BACK, 1.15))
	else:
		sketch.box(at, Vector3(0.010, 0.11, 0.004), CHALK, Basis(Vector3.BACK, _rng.randf_range(-0.10, 0.10)))
	BuildingParts.add_mesh(_marks, sketch)
