extends LabLane
## The wingsuit: off the platform, down a steep gully close to the rock, through
## rings, and home under a parachute. The mountain is built only when somebody
## comes near, so that the hall opens as quickly as before.

## Rings: metres down, aside of the middle of the gully, metres over the ground.
const RINGS: Array[Vector3] = [Vector3(62, 0, 56), Vector3(122, 3, 19), Vector3(178, 0, 7), Vector3(236, -6, 7), Vector3(292, 6, 7), Vector3(348, 3, 7), Vector3(405, 0, 7), Vector3(462, -4, 7)]
const RING: float = 5.2
const CLOCK := Vector2(20.0, 520.0)
const COMES_NEAR: float = 70.0
## One stands so far before the edge.
const STANDS: float = 2.2

static var _way: StringName = &"glide"
## Kept while the game runs, for each version.
static var _best: Dictionary[StringName, float] = {}
static var _most: Dictionary[StringName, int] = {}

var mountain: WingMountain

var _task: int = -1
var _race: Race
var _flight: WingSuit
var _points: int = 0
## Everything stands: mountain, rings and clock.
var _stands: bool = false


func _init() -> void:
	id = &"wingsuit"
	title = "Wingsuit"
	title_de = "Flügelanzug"
	card = &"wingsuit"
	wide = WingMountain.WIDE + 10.0
	haze = Vector2(90.0, 860.0)
	long = WingMountain.LONG + WingMountain.NEAR


func land() -> LabGround:
	return WingMountain.ground()


func furnish() -> void:
	add_pad(&"up", UP_PAD, "↑", start, Words.of({title = "Up, and jump", title_de = "Hinauf und springen"}, "title")).is_chosen = true


func _exit_tree() -> void:
	if _task >= 0:
		Ahead.wait_for(_task)
		_task = -1
	if mountain != null and mountain.get_parent() == null:
		mountain.free()


func _process(_delta: float) -> void:
	if _stands:
		set_process(false)
	elif mountain != null and mountain.is_inside_tree():
		# One part in each frame, so that nobody feels it.
		_stands = mountain.come() and _put_ring()
	elif _task >= 0:
		if WorkerThreadPool.is_task_completed(_task):
			_put_up_mountain()
	elif player() != null and absf(player().global_position.x - global_position.x) < wide * 0.5 + COMES_NEAR:
		_build_mountain()


func _build_mountain() -> void:
	mountain = WingMountain.new()
	_task = Ahead.add(mountain.build, true, "mountain of the lab")


func _put_up_mountain() -> void:
	Ahead.wait_for(_task)
	_task = -1
	add_child(mountain)
	_race = Race.new()
	_race.middle = func(down: float) -> Vector2: return Vector2(position.x + WingMountain.bend(down), WingMountain.z_of(down))
	_race.kind = RingGate
	_race.from = CLOCK.x
	_race.to = CLOCK.y
	_race.best = _best.get(_way, INF)
	_race.position.x = -position.x
	add_child(_race)
	_race.finished.connect(func(_seconds: float, _missed: int, best: bool) -> void:
		if best:
			_best[_way] = _race.best)


## The next ring; true = all of them hang.
func _put_ring() -> bool:
	var i: int = _race.gates.size()
	if i < RINGS.size():
		_race.add_gate(RINGS[i].x, RINGS[i].y, i % 2 == 1, RING)
		_race.gates[-1].position.y += RINGS[i].z
	return _race.gates.size() == RINGS.size()


## Whoever flies is still here, wherever that leads.
func keeps(who: Player) -> bool:
	return who.other_way is WingSuit


func versions() -> Array[Dictionary]:
	return [{id = &"glide", title = "A: Glide", title_de = "A: Gleiten"},
			{id = &"dive", title = "B: Dive for speed", title_de = "B: Sturzflug", card = &"wingsuit_dive"}]


func chosen() -> StringName:
	return _way


func choose_version(version: StringName) -> void:
	_way = version
	if _race != null:
		_race.best = _best.get(_way, INF)


## Up on the platform, before the edge.
func start() -> void:
	if mountain == null:
		_build_mountain()
	if not mountain.is_inside_tree():
		_put_up_mountain()
	mountain.stand()
	while not _put_ring():
		pass
	_stands = true
	var who: Player = player()
	var down: float = WingMountain.EDGE - STANDS
	who.put_at(Vector3(position.x, WingMountain.height(0.0, down) + 0.05, WingMountain.z_of(down)), PI)
	who.get_node(^"CameraRig").set("yaw", PI)
	who.get_node(^"CameraRig").set("pitch", -0.30)
	Prompt.hints(HowTo.pairs(HowTo.find(&"wingsuit" if _way == &"glide" else &"wingsuit_dive")))


## Whoever steps off any height of this mountain flies.
func _physics_process(_delta: float) -> void:
	var who: Player = player()
	if mountain == null or not mountain.is_inside_tree() or who == null or hall == null or hall.current != id or who.other_way != null or who.is_on_floor() or who.velocity.y > -0.5:
		return
	var at: Vector3 = who.global_position
	if at.y - TerrainShape.shared().height_at(at.x, at.z) < 5.0:
		return
	_flight = WingSuit.new(WingSuit.Kind.GLIDE if _way == &"glide" else WingSuit.Kind.DIVE)
	_flight.crashed.connect(start)
	_flight.landed.connect(_count)
	who.go_by(_flight)


func _count() -> void:
	_most[_way] = maxi(_most.get(_way, 0), int(_flight.points))


## Flying out over the neighbours is fine: the parachute brings one down there.
func leave(who: Player) -> void:
	# Whoever only drives, rides or flies through stays where they sit.
	if not (who.other_way is Driving or who.other_way is Riding or who.other_way is WingSuit):
		who.on_foot()


func numbers() -> Array:
	var who: Player = player()
	if who == null:
		return []
	if is_instance_valid(_flight):
		_points = int(_flight.points)
	var best: String = Race.clock(_race.best) if _race != null and _race.best < INF else "-"
	return [["speed", "%.0f km/h" % (who.velocity.length() * 3.6)], ["near the rock", "%d" % _points], ["most", "%d" % _most.get(_way, 0)], ["time", Race.clock(_race.seconds) if _race != null else "-"], ["best", best]]
