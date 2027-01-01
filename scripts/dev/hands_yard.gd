class_name HandsYard
extends Node3D
## Trial of the two hands: a wall with three ways past it, one man at the gate,
## and a jug, a lantern and a hen that all have to get to the other side.
##   low wall: wants both hands, so things go onto it first
##   gate:     one hand, and it falls shut; behind it stands the guard
##   ladder:   one hand, slow

const MIDDLE := Vector2(-49.0, 34.0)
const WALL_HIGH: float = 2.25
const LOW: float = 1.15
const PLATFORM: float = 2.2
## From the middle: where the things begin, and the table behind the wall.
const TABLE := Vector2(0.0, 6.0)
const GOAL := Vector2(1.0, -6.4)
## So close to the goal a thing has arrived, metres.
const ARRIVED: float = 1.5
## Comes a stranger so close, the guard speaks up.
@export var guard_sees: float = 3.4

var ground: PracticeGround
var jug: Jug
var lantern: Lantern
var hen: LiveHen
var egg: Egg
var gate := HandGate.new()
var ladder := Ladder.new(PLATFORM)
var guard: Opponent
## The guard has had his fight in this round.
var passed: bool = false

var _shape: TerrainShape = TerrainShape.shared()
var _rng := RandomNumberGenerator.new()
var _sketch := MeshSketch.new()
var _body := StaticBody3D.new()
var _greeted: float = -1.0


func _init(practice: PracticeGround) -> void:
	ground = practice


func _ready() -> void:
	_rng.seed = 14
	position = _shape.on_ground(MIDDLE)
	add_child(_body)
	_walls()
	_ladder_and_platform()
	_table(TABLE)
	_table(GOAL)
	BuildingParts.add_mesh(self, _sketch)
	guard = Opponent.new(FightTemper.friend())
	guard.position = Vector3(1.6, 0.05, -4.2)
	guard.rotation.y = PI
	add_child(guard)
	var board: Station = ground.add_station(&"hands", MIDDLE + Vector2(-3.4, 7.6), 20.0, "Two hands", "Begin again", begin_again)
	board.say_below(sign_text("hands_sign_1"))
	begin_again()


## The words on a board in the chosen language: "en" or "de".
static func sign_text(id: String, language: String = "en") -> String:
	for line: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/hands_lines.json")):
		if line.id == id:
			return line[language]
	return ""


func begin_again() -> void:
	var hands: TwoHands = ground.player().hands if ground.player() != null else null
	for old: Carried in [jug, lantern, hen, egg]:
		if is_instance_valid(old):
			if hands != null and old in hands.things:
				hands.drop(hands.things.find(old))
			old.queue_free()
	for heap: Node in get_tree().get_nodes_in_group(&"shards"):
		heap.queue_free()
	egg = null
	jug = Jug.new()
	lantern = Lantern.new()
	hen = LiveHen.new()
	var x: float = -0.6
	for thing: Carried in [jug, lantern, hen]:
		add_child(thing)
		thing.global_position = to_global(Vector3(TABLE.x + x, 0.78, TABLE.y))
		thing.came_to_rest.connect(_look_at_table)
		x += 0.6
	jug.lost.connect(func() -> void:
		get_tree().create_timer(0.9).timeout.connect(func() -> void: Lines.say("hands_shards", 3.0)))
	gate.shut()
	passed = false
	_greeted = -1.0


## Everything that still exists has arrived.
func all_there() -> bool:
	for thing: Carried in [jug, lantern, hen]:
		if thing.state == Carried.State.GONE:
			continue
		var far: Vector3 = to_local(thing.global_position) - Vector3(GOAL.x, 0, GOAL.y)
		if thing.state != Carried.State.STANDS or Vector2(far.x, far.z).length() > ARRIVED:
			return false
	return hen.state != Carried.State.GONE


func _look_at_table() -> void:
	if egg != null or not all_there():
		return
	egg = Egg.new()
	add_child(egg)
	egg.global_position = hen.global_position + hen.global_basis.z * 0.24
	SkillSounds.play(self, &"life_hen", hen.global_position, 4.0, 1.15)
	SkillSounds.play(self, &"life/wings_pigeon", hen.global_position, -5.0, 0.92)
	Lines.say("hands_egg", 4.0)


# --- The man at the gate ---------------------------------------------------------------

func _process(delta: float) -> void:
	var player: Player = ground.player()
	if player == null:
		return
	guard.process_mode = Node.PROCESS_MODE_DISABLED if player.global_position.distance_to(global_position) > 60.0 and guard.state == Opponent.State.REST else Node.PROCESS_MODE_INHERIT
	if passed or player.skill != null or player.other_way != null or guard.state != Opponent.State.REST:
		return
	var inside: bool = to_local(player.global_position).z < -0.4 and player.global_position.y < global_position.y + 1.0
	if not inside or player.global_position.distance_to(guard.global_position) > guard_sees:
		_greeted = -1.0
		return
	# First the word, then the wood: time to put something down.
	if _greeted < 0.0:
		_greeted = 0.0
		Lines.say("hands_guard", 3.0)
	_greeted += delta
	if _greeted > 2.0:
		challenge()


func challenge() -> void:
	passed = true
	var skill := Fencing.new()
	skill.kind = FightWeapon.Kind.LONG_SWORD
	skill.speaker.quiet = true  # he has lines of his own
	skill.opponents = [guard]
	skill.ring = guard.global_position
	skill.finished.connect(func(won: bool) -> void:
		gate.propped = true
		Lines.say("hands_through" if won else "hands_lost", 3.6))
	ground.player().take_up(skill)


# --- Building ----------------------------------------------------------------------------

func _walls() -> void:
	# In front, from the west: ladder, high wall, gate, high wall, low wall, high wall.
	_wall(Vector3(-9, 0, 0), Vector3(-0.65, 0, 0), WALL_HIGH)
	_wall(Vector3(0.75, 0, 0), Vector3(4.0, 0, 0), WALL_HIGH)
	_low_wall(Vector3(4.0, 0, 0), Vector3(6.6, 0, 0))
	_wall(Vector3(6.6, 0, 0), Vector3(9, 0, 0), WALL_HIGH)
	_wall(Vector3(-9, 0, -9.5), Vector3(-9, 0, 0), WALL_HIGH)
	_wall(Vector3(9, 0, 0), Vector3(9, 0, -9.5), WALL_HIGH)
	_wall(Vector3(9, 0, -9.5), Vector3(-9, 0, -9.5), WALL_HIGH)
	gate.position = Vector3(-0.60, 0, 0)
	add_child(gate)
	for x: float in [-0.68, 0.78]:
		_sketch.stick(Vector3(x, -0.3, 0), Vector3(x, 2.5, 0), 0.10, 0.09, 8, BuildingParts.OLD_LOG)


## Split logs, one above the other, between posts.
func _wall(from: Vector3, to: Vector3, high: float) -> void:
	var along: Vector3 = to - from
	var turn := Basis(Vector3.UP, atan2(-along.z, along.x))
	var long: float = along.length()
	var rows: int = roundi(high / 0.225)
	for i: int in rows:
		_sketch.box((from + to) * 0.5 + Vector3(0, (i + 0.5) * high / rows, 0), Vector3(long, high / rows - 0.012, _rng.randf_range(0.13, 0.17)), BuildingParts.shade(BuildingParts.PLANK, _rng, 0.3), turn)
	for i: int in int(long / 2.4) + 1:
		var foot: Vector3 = from + along * minf(i * 2.4 / long, 1.0)
		_sketch.stick(foot + Vector3(0, -0.3, 0), foot + Vector3(0, high + 0.12, 0), 0.105, 0.095, 8, BuildingParts.OLD_LOG)
	BuildingParts.add_box(_body, (from + to) * 0.5 + Vector3(0, high * 0.5, 0), Vector3(long, high, 0.2), turn)


## Dry stone with flat slabs on top, wide enough for a jug.
func _low_wall(from: Vector3, to: Vector3) -> void:
	var long: float = from.distance_to(to)
	const WIDE: float = 0.42
	for row: int in 5:
		var x: float = -0.1 * (row % 2)
		while x < long - 0.05:
			var piece: float = minf(_rng.randf_range(0.26, 0.52), long - x)
			_sketch.box(from + Vector3(x + piece * 0.5, (row + 0.5) * 0.208, 0), Vector3(piece - 0.012, 0.200, WIDE - _rng.randf_range(0.0, 0.05)), BuildingParts.shade(BuildingParts.STONE, _rng, 0.3))
			x += piece
	for i: int in 4:
		_sketch.box(from + Vector3((i + 0.5) * long / 4.0, LOW - 0.055, 0), Vector3(long / 4.0 - 0.015, 0.11, WIDE + 0.06), BuildingParts.shade(BuildingParts.STONE, _rng, 0.2))
	BuildingParts.add_box(_body, (from + to) * 0.5 + Vector3(0, LOW * 0.5, 0), Vector3(long, LOW, WIDE))


func _ladder_and_platform() -> void:
	ladder.position = Vector3(-7.0, 0, 0.18)
	ladder.step_off = Vector3(0, 0.12, -1.0)
	add_child(ladder)
	var deck := Vector3(-7.0, 0, -1.05)
	for i: int in 8:
		_sketch.box(deck + Vector3(-1.05 + i * 0.3, PLATFORM + 0.02, 0), Vector3(0.285, 0.06, 1.9), BuildingParts.shade(BuildingParts.PLANK, _rng))
	for x: float in [-1.0, 1.0]:
		_sketch.stick(deck + Vector3(x, -0.2, -0.85), deck + Vector3(x, PLATFORM, -0.85), 0.09, 0.08, 7, BuildingParts.OLD_LOG)
	BuildingParts.add_box(_body, deck + Vector3(0, PLATFORM * 0.5 + 0.025, 0), Vector3(2.4, PLATFORM + 0.05, 1.9))
	const STEPS: int = 9
	for i: int in STEPS:
		var top: float = PLATFORM * (STEPS - i) / (STEPS + 1)
		var at: Vector3 = deck + Vector3(1.2 + (i + 0.5) * 0.32, 0, 0)
		_sketch.box(at + Vector3(0, top - 0.03, 0), Vector3(0.34, 0.06, 1.2), BuildingParts.shade(BuildingParts.PLANK, _rng))
		_sketch.box(at + Vector3(0, top * 0.5 - 0.05, 0.52), Vector3(0.10, top, 0.10), BuildingParts.OLD_LOG)
		_sketch.box(at + Vector3(0, top * 0.5 - 0.05, -0.52), Vector3(0.10, top, 0.10), BuildingParts.OLD_LOG)
		BuildingParts.add_box(_body, at + Vector3(0, top * 0.5, 0), Vector3(0.32, top, 1.2))


func _table(at: Vector2) -> void:
	var foot := Vector3(at.x, 0, at.y)
	for k: int in 4:
		_sketch.box(foot + Vector3(0, 0.75, -0.30 + k * 0.2), Vector3(2.2, 0.05, 0.19), BuildingParts.shade(BuildingParts.PLANK, _rng))
	for x: float in [-0.9, 0.9]:
		_sketch.box(foot + Vector3(x, 0.36, 0), Vector3(0.09, 0.73, 0.62), BuildingParts.OLD_LOG)
	BuildingParts.add_box(_body, foot + Vector3(0, 0.3875, 0), Vector3(2.2, 0.775, 0.82))
