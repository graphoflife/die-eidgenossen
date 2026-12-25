extends LabLane
## The motor boat of the sixties on open water: a round of buoys against the
## clock, and a ramp in the middle.

## The round, metres from the middle of the lane and from the way.
const COURSE: Array[Vector2] = [Vector2(14, -36), Vector2(22, -72), Vector2(12, -108), Vector2(23, -144), Vector2(18, -186), Vector2(0, -206),
		Vector2(-18, -186), Vector2(-23, -144), Vector2(-12, -108), Vector2(-22, -72), Vector2(-14, -36)]
## Gates stand at these points of the round.
const GATES: Array[int] = [1, 2, 3, 5, 7, 8, 9]
const GATE_HALF: float = 3.6
## The clock starts so far along, and stops so far before the end.
const LINES := Vector2(8.0, 6.0)
const RAMP := Vector3(5.0, 0.24, 11.0)
const RAMP_AT := Vector3(0, LabLake.LEVEL - 0.30, -118.0)
const RAMP_STEEP: float = 16.0
const JETTY := Vector3(4.0, 0, -LabLake.NEAR)
const JETTY_LONG: float = 9.0
const BOAT_AT := Vector3(6.3, LabLake.LEVEL, -19.0)

## Kept while the game runs.
static var _best: float = INF

var boat: MotorBoat

var _race: Race
var _ramp: StaticBody3D
var _highest: float = 0.0
var _longest: float = 0.0
var _boats := Spare.new(func() -> Node: return MotorBoat.new())


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_boats.drop()


func _init() -> void:
	id = &"boat"
	title = "Motor boat of 1965"
	title_de = "Motorboot von 1965"
	card = &"boating"
	wide = LabLake.WIDE + 10.0
	long = 270.0
	paved = LabLake.NEAR


func land() -> LabGround:
	return LabLake.ground()


func furnish() -> void:
	_boats.make()
	var lake := LabLake.new()
	lake.position.z = -LabLake.NEAR
	lake.build()
	add_child(lake)
	for part: Node in lake.get_children():
		if part is MeshInstance3D and (part as MeshInstance3D).material_override is WaterMaterial:
			part.add_to_group(Swell.GROUP)
	LabParts.box(self, JETTY + Vector3(0, -0.2, -JETTY_LONG * 0.5), Vector3(2.2, 0.2, JETTY_LONG))
	for i: int in 3:
		for side: float in [-1.0, 1.0]:
			LabParts.box(self, JETTY + Vector3(side * 0.9, LabLake.LEVEL - LabLake.DEEP, -1.0 - i * 3.6), Vector3(0.16, -LabLake.LEVEL + LabLake.DEEP - 0.2, 0.16), LabParts.PLAIN)
	var tilt: float = deg_to_rad(RAMP_STEEP)
	_ramp = LabParts.box(self, RAMP_AT + Vector3.UP * sin(tilt) * RAMP.z * 0.5, RAMP, LabParts.WHITE, Vector3(tilt, 0, 0))
	# Its edge in orange, and two floats that carry it.
	var lip: MeshInstance3D = LabParts.slab(Vector3(0, RAMP.y * 0.5 + 0.02, -RAMP.z * 0.5 + 0.2), Vector3(RAMP.x, 0.05, 0.4), LabParts.ACCENT)
	_ramp.add_child(lip)
	for side: float in [-1.0, 1.0]:
		var floater: MeshInstance3D = LabParts.slab(Vector3(side * (RAMP.x * 0.5 - 0.35), LabLake.LEVEL + 0.85, RAMP_AT.z - RAMP.z * 0.5 + 0.9), Vector3(0.5, 3.0, 0.9), LabParts.PLAIN)
		add_child(floater)


func _ready() -> void:
	super()
	# The race thinks in metres of the whole hall.
	var points := PackedVector2Array()
	for at: Vector2 in COURSE:
		points.append(at + Vector2(position.x, 0))
	_race = Race.along(points)
	_race.on_water = true
	_race.kind = BuoyGate
	_race.from = LINES.x
	_race.to = _along(COURSE.size() - 1) - LINES.y
	_race.best = _best
	_race.position.x = -position.x
	add_child(_race)
	for i: int in GATES.size():
		_race.add_gate(_along(GATES[i]), 0.0, i % 2 == 1, GATE_HALF)
	_race.finished.connect(func(_seconds: float, _missed: int, _is_best: bool) -> void: _best = _race.best)
	for down: float in [_race.from, _race.to]:
		_line(down)
	if boat == null:
		_put_up()


## How far along the round this point lies.
func _along(point: int) -> float:
	var goal: Vector2 = COURSE[point] + Vector2(position.x, 0)
	var best: float = INF
	var found: float = 0.0
	var down: float = 0.0
	while down < 620.0:
		var d: float = (_race.middle.call(down) as Vector2).distance_squared_to(goal)
		if d < best:
			best = d
			found = down
		down += 1.0
	return found


## Start and finish: a row of small white floats.
func _line(down: float) -> void:
	var at: Vector2 = _race.middle.call(down)
	var ahead: Vector2 = ((_race.middle.call(down + 1.0) as Vector2) - at).normalized()
	for i: int in 9:
		var spot: Vector2 = at + Vector2(-ahead.y, ahead.x) * (i - 4) * 1.6
		var ball := SphereMesh.new()
		ball.radius = 0.16
		ball.height = 0.32
		var made := MeshInstance3D.new()
		made.mesh = ball
		made.material_override = LabParts.material(LabParts.ACCENT if i % 2 == 0 else LabParts.WHITE)
		made.position = Vector3(spot.x - position.x, LabLake.LEVEL + 0.02, spot.y)
		add_child(made)


func put_up_loose(_to: Node3D) -> void:
	if is_inside_tree():
		_put_up()


func _put_up() -> void:
	boat = _boats.take() as MotorBoat
	boat.position = BOAT_AT
	boat.ramps = [_ramp]
	_loose.add_child(boat)


func put_back() -> void:
	var who: Player = player()
	if who != null and who.other_way is Driving:
		who.on_foot()
	super()


func arrive(_who: Player) -> void:
	_highest = 0.0
	_longest = 0.0


func leave(who: Player) -> void:
	if who.other_way is Driving and (who.other_way as Driving).what is MotorBoat:
		who.on_foot()


func numbers() -> Array:
	if not is_instance_valid(boat) or _race == null:
		return []
	_highest = maxf(_highest, boat.global_position.y - LabLake.LEVEL)
	_longest = maxf(_longest, boat.sliding)
	return [["speed", "%d km/h" % roundi(boat.velocity.length() * 3.6)], ["highest", "%.1f m" % _highest], ["longest slide", "%.1f s" % _longest],
			["time", Race.clock(_race.seconds)], ["best", Race.clock(_race.best) if _race.best < INF else "-"]]
