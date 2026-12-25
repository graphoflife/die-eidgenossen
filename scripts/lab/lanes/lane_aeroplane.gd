extends LabLane
## The small aeroplane: a meadow to rise from and to land on, and a round of
## rings between pylons and under a bridge.

## Metres from the middle of the lane and from the way.
const MEADOW_X: float = -62.0
const MEADOW := Vector2(16.0, 170.0)
const MEADOW_FROM: float = 12.0
const GREEN := Color(0.36, 0.52, 0.24)
## The round, and the rings: point of the round, metres over the ground.
const COURSE: Array[Vector2] = [Vector2(-62, -150), Vector2(-62, -250), Vector2(-60, -340), Vector2(-34, -430), Vector2(-40, -520), Vector2(-4, -605), Vector2(52, -600), Vector2(80, -520),
		Vector2(66, -430), Vector2(78, -330), Vector2(66, -240), Vector2(20, -170), Vector2(-20, -120)]
const RINGS: Array[Vector2] = [Vector2(1, 24), Vector2(2, 36), Vector2(3, 44), Vector2(4, 50), Vector2(6, 40), Vector2(7, 26), Vector2(8, 14), Vector2(9, 12), Vector2(10, 22), Vector2(11, 30)]
const RING: float = 7.5
const LINES := Vector2(20.0, 12.0)
## Pylons one goes round, as high as they are wide; the bridge.
const PYLONS: Array[Vector3] = [Vector3(-52, -430, 58), Vector3(-18, -515, 64), Vector3(24, -560, 70), Vector3(54, -480, 46), Vector3(92, -425, 38)]
const BRIDGE := Vector2(78, -330)

static var _way: StringName = &"easy"
static var _best: Dictionary[StringName, float] = {}

var plane: Aeroplane

var _race: Race
var _highest: float = 0.0

var _planes := Spare.new(func() -> Node: return Aeroplane.new())


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_planes.drop()


func _init() -> void:
	id = &"aeroplane"
	title = "Small aeroplane of 1970"
	title_de = "Kleinflugzeug von 1970"
	card = &"aeroplane"
	wide = 230.0
	long = 660.0
	haze = Vector2(110.0, 880.0)


func furnish() -> void:
	_planes.make()
	var middle := Vector3(MEADOW_X, 0.0, -MEADOW_FROM - MEADOW.y * 0.5)
	add_child(LabParts.slab(middle + Vector3.UP * 0.012, Vector3(MEADOW.x, 0.024, MEADOW.y), GREEN))
	for i: int in 9:
		add_child(LabParts.slab(Vector3(MEADOW_X, 0.026, -MEADOW_FROM - 12.0 - i * 18.0), Vector3(0.5, 0.012, 8.0), LabParts.PLAIN))
	for side: float in [-1.0, 1.0]:
		add_child(LabParts.slab(middle + Vector3(side * MEADOW.x * 0.5, 0.02, 0), Vector3(0.35, 0.04, MEADOW.y), LabParts.ACCENT))
	for one: Vector3 in PYLONS:
		for k: int in 4:
			LabParts.box(self, Vector3(one.x, k * one.z * 0.25, one.y), Vector3(6.0 - k, one.z * 0.25, 6.0 - k), LabParts.ACCENT if k == 3 else LabParts.WHITE)
	for side: float in [-1.0, 1.0]:
		LabParts.box(self, Vector3(BRIDGE.x + side * 17.0, 0, BRIDGE.y), Vector3(5, 26, 9), LabParts.GREY)
	LabParts.box(self, Vector3(BRIDGE.x, 26, BRIDGE.y), Vector3(60, 3.5, 9), LabParts.WHITE)
	var sock := WindSock.new()
	sock.position = Vector3(MEADOW_X - MEADOW.x * 0.5 - 2.5, 0, -MEADOW_FROM - 26.0)
	add_child(sock)
	add_pad(&"up", UP_PAD, "↑", start, Words.of({title = "Get in", title_de = "Einsteigen"}, "title")).is_chosen = true


func _ready() -> void:
	super()
	var points := PackedVector2Array()
	for at: Vector2 in COURSE:
		points.append(at + Vector2(position.x, 0))
	_race = Race.along(points)
	_race.kind = RingGate
	_race.from = LINES.x
	_race.to = _along(COURSE.size() - 1) - LINES.y
	_race.best = _best.get(_way, INF)
	_race.position.x = -position.x
	add_child(_race)
	for i: int in RINGS.size():
		_race.add_gate(_along(int(RINGS[i].x)), 0.0, i % 2 == 1, RING)
		_race.gates[-1].position.y += RINGS[i].y
	_race.finished.connect(func(_seconds: float, _missed: int, best: bool) -> void:
		if best:
			_best[_way] = _race.best)
	if plane == null:
		_put_up()


func _along(point: int) -> float:
	var goal: Vector2 = COURSE[point] + Vector2(position.x, 0)
	var best: float = INF
	var found: float = 0.0
	for down: int in 1700:
		var d: float = (_race.middle.call(float(down)) as Vector2).distance_squared_to(goal)
		if d < best:
			best = d
			found = down
	return found


func put_up_loose(_to: Node3D) -> void:
	if is_inside_tree():
		_put_up()


func _put_up() -> void:
	plane = _planes.take() as Aeroplane
	plane.kind = Aeroplane.Kind.EASY if _way == &"easy" else Aeroplane.Kind.FEELING
	plane.room = FlightRoom.of(Vector2(position.x, -330.0), Vector2(620.0, 640.0), 330.0)
	plane.position = Vector3(MEADOW_X, 0.0, -MEADOW_FROM - 10.0)
	_loose.add_child(plane)


func put_back() -> void:
	_let_out()
	super()


func versions() -> Array[Dictionary]:
	return [{id = &"easy", title = "A: Point and fly", title_de = "A: Zeigen und fliegen"},
			{id = &"feeling", title = "B: Roll and throttle", title_de = "B: Rollen und Gas", card = &"aeroplane_b"}]


func chosen() -> StringName:
	return _way


func choose_version(version: StringName) -> void:
	_way = version
	if is_instance_valid(plane):
		plane.kind = Aeroplane.Kind.EASY if version == &"easy" else Aeroplane.Kind.FEELING
	if _race != null:
		_race.best = _best.get(_way, INF)


## In the seat at once, at the beginning of the meadow.
func start() -> void:
	var who: Player = player()
	_let_out()
	plane.go_home()
	who.put_at(plane.global_position + Vector3(-1.8, 0.05, 0.2), 0.0)
	who.get_node(^"CameraRig").set("yaw", 0.0)
	who.go_by(plane.taken_by())
	Prompt.hints(HowTo.pairs(HowTo.find(&"aeroplane" if _way == &"easy" else &"aeroplane_b")))


func _let_out() -> void:
	var who: Player = player()
	if who != null and who.other_way is Driving:
		who.on_foot()


## Whoever flies, or hangs on the parachute, still belongs here.
func keeps(who: Player) -> bool:
	return who.other_way is Piloting and is_instance_valid(plane) and plane.flying or who.other_way is WingSuit


func arrive(_who: Player) -> void:
	_highest = 0.0


func leave(_who: Player) -> void:
	_let_out()


func numbers() -> Array:
	if not is_instance_valid(plane) or _race == null:
		return []
	_highest = maxf(_highest, plane.above())
	return [["speed", "%d km/h" % roundi(plane.velocity.length() * 3.6)], ["highest", "%.0f m" % _highest], ["throttle", "%d %%" % roundi(plane.throttle * 100.0)],
			["time", Race.clock(_race.seconds)], ["best", Race.clock(_race.best) if _race.best < INF else "-"]]
