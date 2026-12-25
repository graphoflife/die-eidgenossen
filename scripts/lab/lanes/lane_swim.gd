extends LabLane
## Swimming and diving in a tank of glass.

const NEAR := Vector2(-1.3, -8.0)
## Hoops to dive through: x, height, metres from the near end.
const HOOPS: Array[Vector3] = [Vector3(-3.0, 3.6, 12), Vector3(2.5, 1.8, 19), Vector3(-1.0, 3.8, 27)]
## Hoops over the water, for leaps.
const HIGH_HOOPS: Array[Vector3] = [Vector3(-3.0, 7.9, 16), Vector3(0.0, 8.6, 25)]
const KINDS: Array[Dictionary] = [{"id": &"quick", "title": "A: Quick", "title_de": "A: Flink"},
	{"id": &"dolphin", "title": "B: Dolphin", "title_de": "B: Delfin", "card": &"dolphin"}, {"id": &"real", "title": "C: Real", "title_de": "C: Echt"}]

var _highest: float = 0.0
var _life: WaterLife
var _was_in: bool = false


func _init() -> void:
	id = &"swim"
	title = "Swimming and diving"
	title_de = "Schwimmen und tauchen"
	card = &"swimming"
	wide = 24.0
	long = 66.0


func land() -> LabGround:
	return LabBasin.ground(NEAR)


func furnish() -> void:
	var basin := LabBasin.new()
	basin.position = Vector3(NEAR.x, 0, NEAR.y)
	basin.build()
	add_child(basin)
	add_pad(&"up", UP_PAD, "↑", up, "", {title = "Up to the water", title_de = "Hinauf ans Wasser"}).is_chosen = true
	_life = WaterLife.new(AABB(Vector3(-LabBasin.WIDE * 0.5, 0, -36.0), Vector3(LabBasin.WIDE, LabBasin.LEVEL, 36.0)), LabBasin.bottom)
	_life.position = basin.position
	_life.build()
	_life.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(_life)
	for hoop: Vector3 in HOOPS + HIGH_HOOPS:
		var ring := MeshInstance3D.new()
		var mesh := TorusMesh.new()
		mesh.inner_radius = 1.05
		mesh.outer_radius = 1.17
		ring.mesh = mesh
		ring.material_override = LabParts.material(LabParts.ACCENT)
		ring.rotation.x = PI * 0.5
		ring.position = basin.position + Vector3(hoop.x, hoop.y, -hoop.z)
		add_child(ring)


## Beside the water, looking at it.
func up() -> void:
	player().put_at(to_global(Vector3(NEAR.x, 0, NEAR.y) + LabBasin.edge()), PI * 0.5)


func versions() -> Array[Dictionary]:
	return KINDS


func chosen() -> StringName:
	if Levels.of(Swimmer.LEVEL) == Levels.Kind.REAL:
		return &"real"
	return PlayWays.of(Swimmer.LEVEL, &"quick")


func choose_version(version: StringName) -> void:
	Levels.choose(Swimmer.LEVEL, Levels.Kind.REAL if version == &"real" else Levels.Kind.PLAYFUL)
	if version != &"real":
		PlayWays.choose(Swimmer.LEVEL, version)


func arrive(_player: Player) -> void:
	_highest = 0.0
	_life.process_mode = Node.PROCESS_MODE_INHERIT


func leave(_player: Player) -> void:
	_life.process_mode = Node.PROCESS_MODE_DISABLED


## Whoever comes into the water sees what one can do there.
func _process(_delta: float) -> void:
	var who: Player = player()
	var now: bool = who != null and hall.current == id and (who.other_way is Swimmer or who.other_way is Diving)
	if now and not _was_in:
		Prompt.hints(HowTo.pairs(HowTo.find(&"dolphin" if who.other_way is Dolphin else card)))
	_was_in = now


func numbers() -> Array:
	var who: Player = player()
	if who == null:
		return []
	var here: Vector3 = who.global_position
	var wet: bool = TerrainShape.shared().water_depth_at(here.x, here.z) > 0.0
	if wet:
		_highest = maxf(_highest, here.y - LabBasin.LEVEL)
	return [["speed", "%.1f m/s" % who.velocity.length()], ["depth", "%.1f m" % (maxf(LabBasin.LEVEL - here.y, 0.0) if wet else 0.0)], ["highest", "%.1f m" % _highest]]
