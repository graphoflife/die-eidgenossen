extends LabLane
## One hill with snow and three ways down: modern skis, old skis, sledge. In this
## lane it is winter.

const HALF_PISTE: float = 15.0
## Poles and lines stand so many metres apart.
const EVERY: float = 20.0

## Gates: metres down, metres aside. Old skis and sledge take only the lower ones.
const GATES: Array[Vector2] = [Vector2(48, 3), Vector2(90, -4), Vector2(134, 4), Vector2(168, 0), Vector2(262, -3.5), Vector2(304, 3.5)]
const GATE_HALF: float = 3.6
## Where the clock starts, at the top and lower down, and where it stops.
const CLOCK := Vector3(24.0, 236.0, 345.0)

## Kept while the game runs.
static var _way: StringName = &"alpine"

static var _best: Dictionary[StringName, float] = {}

var _race: Race
var _all_gates: Array[PisteGate] = []
var _sledge: HornSledge
var _fastest: float = 0.0


func _init() -> void:
	id = &"snow"
	title = "Skis and sledge"
	title_de = "Ski und Schlitten"
	card = &"sliding"
	season = &"winter"
	wide = 46.0
	long = LabHill.LONG + LabHill.NEAR


func land() -> LabGround:
	return LabHill.ground()


## The gates ask the land where they stand, so they come when the hill is there.
func _ready() -> void:
	_race = Race.new()
	_race.middle = func(down: float) -> Vector2: return Vector2(position.x, LabHill.z_of(down))
	_race.half = HALF_PISTE
	_race.to = CLOCK.z
	_race.position.x = -position.x
	add_child(_race)
	for i: int in GATES.size():
		_race.add_gate(GATES[i].x, GATES[i].y, i % 2 == 1, GATE_HALF)
	_all_gates = _race.gates.duplicate()
	_race.finished.connect(func(_seconds: float, _missed: int, best: bool) -> void:
		if best:
			_best[_way] = _race.best)
	_set_clock()


func _set_clock() -> void:
	_race.from = CLOCK.x if _way == &"alpine" else CLOCK.y
	_race.best = _best.get(_way, INF)
	_race.gates.assign(_all_gates.filter(func(gate: PisteGate) -> bool: return float(gate.get_meta(&"down")) > _race.from))


func _enter_tree() -> void:
	SkiSnow.lay(_snow)


func _exit_tree() -> void:
	SkiSnow.take_away(_snow)


func _snow(x: float, z: float) -> int:
	return SkiSnow.Kind.GROOMED if absf(x - position.x) < HALF_PISTE and z < -LabHill.NEAR and z > LabHill.z_of(0.0) else -1


func furnish() -> void:
	var hill := LabHill.new()
	hill.build()
	add_child(hill)
	# The ribbon thinks in metres of the whole hall.
	var middle: Callable = func(down: float) -> Vector2: return Vector2(position.x, LabHill.z_of(down))
	var ribbon: PisteRibbon = PisteRibbon.along(middle, 1.0, LabHill.LONG - 2.0, HALF_PISTE + 2.0, _snow)
	# Blue lines before the edge and the jump.
	for line: Vector2 in [Vector2(LabHill.EDGE - 5.0, HALF_PISTE), Vector2(LabHill.EDGE - 0.4, HALF_PISTE), Vector2(LabHill.JUMP.x - 5.0, LabHill.JUMP.y), Vector2(LabHill.JUMP.x - 0.4, LabHill.JUMP.y)]:
		ribbon.dye(PackedVector2Array([middle.call(line.x) - Vector2(line.y, 0), middle.call(line.x) + Vector2(line.y, 0)]), 0.28)
	# Thin lines across: something for the eye to feel the speed by.
	for i: int in range(1, int(LabHill.LONG / EVERY)):
		ribbon.dye(PackedVector2Array([middle.call(i * EVERY) - Vector2(HALF_PISTE, 0), middle.call(i * EVERY) + Vector2(HALF_PISTE, 0)]), 0.10)
	# Start and finish.
	for down: float in [CLOCK.x, CLOCK.y, CLOCK.z]:
		ribbon.dye(PackedVector2Array([middle.call(down) - Vector2(HALF_PISTE, 0), middle.call(down) + Vector2(HALF_PISTE, 0)]), 0.45)
	ribbon.finish()
	ribbon.position.x = -position.x
	add_child(ribbon)
	_mark(hill)
	add_pad(&"up", UP_PAD, "↑", start, "", {title = "Up, and off you go", title_de = "Hinauf und los"}).is_chosen = true


## Poles along both edges, the lip of the jump and the end of the hill in orange.
func _mark(hill: LabHill) -> void:
	var pole := BoxMesh.new()
	pole.size = Vector3(0.12, 1.7, 0.12)
	var poles := MultiMesh.new()
	poles.transform_format = MultiMesh.TRANSFORM_3D
	poles.mesh = pole
	var count: int = int(LabHill.LONG / EVERY)
	poles.instance_count = count * 2
	for i: int in count * 2:
		var down: float = ((i >> 1) + 0.5) * EVERY
		var x: float = (HALF_PISTE + 1.0) * (1.0 if i % 2 == 0 else -1.0)
		poles.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(x, LabHill.height(x, down) + 0.8, LabHill.z_of(down))))
	var row := MultiMeshInstance3D.new()
	row.multimesh = poles
	row.material_override = LabParts.material(LabParts.ACCENT)
	hill.add_child(row)
	hill.add_child(LabParts.slab(Vector3(0, LabHill.height(0.0, LabHill.JUMP.x) + 0.03, LabHill.z_of(LabHill.JUMP.x) - 0.15), Vector3(LabHill.JUMP.y * 2.0, 0.07, 0.35), LabParts.ACCENT))
	hill.add_child(LabParts.slab(Vector3(0, 0.02, -LabHill.NEAR), Vector3(LabHill.WIDE, 0.06, 0.4), LabParts.ACCENT))


func leave(who: Player) -> void:
	# Whoever only drives, rides or flies through stays where they sit.
	if not (who.other_way is Driving or who.other_way is Riding):
		who.on_foot()
	_clear()


func versions() -> Array[Dictionary]:
	return [{id = &"alpine", title = "A: Modern skis", title_de = "A: Moderne Ski"},
			{id = &"old", title = "B: Old skis", title_de = "B: Alte Ski"},
			{id = &"sledge", title = "C: Sledge", title_de = "C: Schlitten"}]


func chosen() -> StringName:
	return _way


func choose_version(version: StringName) -> void:
	_way = version
	if _race != null:
		_set_clock()


## Up the hill, and down on whatever is chosen. Old skis and sledge begin below the jump.
func start() -> void:
	var who: Player = player()
	_clear()
	_fastest = 0.0
	var down: float = start_at()
	who.put_at(Vector3(position.x, LabHill.height(0.0, down) + 0.05, LabHill.z_of(down)), PI)
	match _way:
		&"alpine":
			who.go_by(AlpineSkiing.new(false, SkiOutfit.Kind.JACKET))
		&"old":
			who.go_by(Skiing.new())
		&"sledge":
			_sledge = HornSledge.new(HornSledge.Load.EMPTY)
			who.go_by(Sledging.new(_sledge))
	var keys: Array = HowTo.pairs(HowTo.find(card))
	if _way == &"sledge":
		# There the button only means: jump on.
		keys = keys.filter(func(pair: Array) -> bool: return not (pair[0] as Array).has("jump") and not (pair[0] as Array).has(&"jump"))
	Prompt.hints(keys)


func start_at() -> float:
	return LabHill.START if _way == &"alpine" else LabHill.START_LOW


func _clear() -> void:
	if is_instance_valid(_sledge):
		_sledge.queue_free()
	_sledge = null


func numbers() -> Array:
	var who: Player = player()
	if who == null:
		return []
	var now: float = who.velocity.length() * 3.6
	_fastest = maxf(_fastest, now)
	var best: String = Race.clock(_race.best) if _race.best < INF else "-"
	return [["speed", "%.0f km/h" % now], ["fastest", "%.0f km/h" % _fastest], ["time", Race.clock(_race.seconds)], ["best", best]]
