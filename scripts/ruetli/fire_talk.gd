extends Node3D
## Three people by the fire on the Ruetli in the evening. They talk about boats,
## cows and salt. Nobody swears anything. One speaks at a time, the others look
## at him; whoever comes close can listen.

const FROM_HOUR: float = 17.5
const UNTIL_HOUR: float = 23.0
## Lines in data/rest_lines.json.
const LINES: String = "ruetli_fire"
@export var hear_within: float = 8.0
@export var turn_seconds := Vector2(3.0, 7.0)
@export var silence_seconds := Vector2(2.0, 9.0)
@export var line_seconds: float = 4.8

## Where they sit, seen from the log: feet x and z, height of the seat.
const SEATS: Array[Vector3] = [Vector3(0.47, 0.30, 0.42), Vector3(0.47, 1.15, 0.42), Vector3(0.62, 2.31, 0.42)]
const FACES: Array[StringName] = [&"man_4", &"old_man_2", &"man_2"]
const KINDS: Array[TownPeople.Kind] = [TownPeople.Kind.BOATMAN, TownPeople.Kind.ELDER, TownPeople.Kind.CARRIER]
const HATS: Array[FigureLook.Headwear] = [FigureLook.Headwear.NONE, FigureLook.Headwear.HOOD, FigureLook.Headwear.HOOD]

## Wool as it comes from the sheep, or dyed with bark and walnut.
const COATS: Array[Color] = [Color(0.150, 0.170, 0.180), Color(0.205, 0.150, 0.095), Color(0.105, 0.085, 0.065)]
const HOSES: Array[Color] = [Color(0.120, 0.090, 0.060), Color(0.150, 0.130, 0.105), Color(0.090, 0.095, 0.080)]
const HOODS: Array[Color] = [Color(0.110, 0.080, 0.050), Color(0.110, 0.080, 0.050), Color(0.190, 0.120, 0.060)]

var _people: Array[QuietPerson] = []
var _speaker: int = -1
var _left: float = 3.0
var _said: Array[String] = []
var _shape: TerrainShape = TerrainShape.shared()


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1291
	var fire: Vector3 = _shape.on_ground(RuetliPlan.FIRE, 0.4)
	for i: int in SEATS.size():
		var person := QuietPerson.new()
		var look: FigureLook = TownPeople.dress(KINDS[i], rng)
		look.face = FACES[i]
		look.headwear = HATS[i]
		look.main_color = COATS[i]
		look.second_color = COATS[i].darkened(0.2)
		look.hose_left = HOSES[i]
		look.hose_right = HOSES[i]
		look.hat_color = HOODS[i]
		look.trimmed = false
		look.garment = FigureLook.Garment.TUNIC
		look.carries = FigureLook.Carries.NOTHING
		look.tall_boots = false
		look.stoop = minf(look.stoop, 0.3)
		person.look = look
		person.trade = [&"boatman", &"elder", &"carrier"][i]
		person.seat_height = SEATS[i].z
		person.from_hour = FROM_HOUR
		person.until_hour = UNTIL_HOUR
		person.watches = fire
		var feet: Vector2 = RuetliPlan.LOOKOUT + Vector2(SEATS[i].x, SEATS[i].y)
		person.position = _shape.on_ground(feet)
		# The two on the log look over the lake, the one on the stump at the fire.
		var ahead: Vector2 = Vector2.RIGHT if i < 2 else (RuetliPlan.FIRE - feet).normalized()
		person.rotation.y = atan2(-ahead.x, -ahead.y)
		add_child(person)
		_people.append(person)


func _process(delta: float) -> void:
	if not _people[0].is_here():
		return
	_left -= delta
	if _left < 0.0:
		_next_turn()
	for i: int in _people.size():
		_people[i].talks = move_toward(_people[i].talks, 1.0 if i == _speaker else 0.0, delta * 3.0)
		_people[i].listens_to = Vector3.INF if _speaker < 0 or i == _speaker else _people[_speaker].global_position + Vector3.UP * 1.1


func _next_turn() -> void:
	if _speaker >= 0:
		_speaker = -1
		_left = randf_range(silence_seconds.x, silence_seconds.y)
		return
	_speaker = randi() % _people.size()
	_left = randf_range(turn_seconds.x, turn_seconds.y)
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player != null and player.global_position.distance_to(_people[0].global_position) < hear_within and Lines.say_new(LINES, _said, line_seconds) != "":
		_left = line_seconds
