extends LabLane
## Riding a log down a stream: bends, rocks to steer round, gates, a small fall and
## a pool at the end, against the clock. The ride is the one of the story, LogRide.

const NEAR: float = 8.0
const LOG_AT := Vector2(0.3, 2.3)
## One steps on from here, beside the log: x, length.
const JETTY := Vector2(-1.9, 4.4)
## The clock runs between these, metres down the stream.
const LINES := Vector2(7.0, 148.0)
## Gates: metres down, metres right of the middle. They lead past the rocks.
const GATES: Array[Vector2] = [Vector2(27, -1.2), Vector2(44, 1.2), Vector2(61, -1.8), Vector2(96, 1.3), Vector2(124, 1.9), Vector2(138, -1.0)]
const GATE_HALF: float = 1.15
## On the far bank, straight ahead of whoever comes out of the pool.
const AGAIN_AT := Vector3(0, 0, -NEAR - 189.5)
## A new log lies at the quay when the old one has gone so far.
const GONE: float = 12.0

## Kept while the game runs.
static var _best: float = INF

var log_: FloatLog

var _race: Race
var _bumps: int = 0


func _init() -> void:
	id = &"log"
	title = "Riding a log"
	title_de = "Baumstamm reiten"
	card = &"log_ride"
	wide = LabStream.HALF * 2.0 + 4.0
	long = NEAR + LabStream.LONG + 6.0
	paved = NEAR


func land() -> LabGround:
	return LabStream.ground(NEAR)


func furnish() -> void:
	var stream := LabStream.new()
	stream.position.z = -NEAR
	stream.build()
	add_child(stream)
	LabParts.box(self, Vector3(JETTY.x, -0.2, -NEAR - JETTY.y * 0.5), Vector3(2.2, 0.2, JETTY.y))
	for down: float in [1.4, JETTY.y - 0.4]:
		for side: float in [-0.9, 0.9]:
			LabParts.box(self, Vector3(JETTY.x + side, -1.6, -NEAR - down), Vector3(0.16, 1.4, 0.16), LabParts.PLAIN)
	add_pad(&"again", AGAIN_AT, "↑", back_to_the_quay, "", {title = "Once more", title_de = "Nochmals"})


func _ready() -> void:
	super()
	_race = Race.new()
	# It thinks in metres of the whole hall.
	_race.middle = func(down: float) -> Vector2: return Vector2(position.x + LabStream.middle(down), -NEAR - down)
	_race.on_water = true
	_race.from = LINES.x
	_race.to = LINES.y
	_race.half = LabStream.EDGE
	_race.best = _best
	_race.position.x = -position.x
	add_child(_race)
	for i: int in GATES.size():
		_race.add_gate(GATES[i].x, GATES[i].y, i % 2 == 1, GATE_HALF)
	_race.started.connect(func() -> void: _bumps = 0)
	_race.finished.connect(func(_seconds: float, _missed: int, _is_best: bool) -> void: _best = _race.best)
	for down: float in [LINES.x, LINES.y]:
		_line(down)
	if log_ == null:
		_put_up()


## Start and finish: a bar over the stream, high enough for a hop.
func _line(down: float) -> void:
	const HIGH: float = 3.6
	var at := Vector3(LabStream.middle(down), LabStream.level(down), -NEAR - down)
	for side: float in [-1.0, 1.0]:
		LabParts.box(self, at + Vector3(side * (LabStream.EDGE + 0.9), 0, 0), Vector3(0.2, HIGH, 0.2), LabParts.PLAIN)
	add_child(LabParts.slab(at + Vector3.UP * HIGH, Vector3(LabStream.EDGE * 2.0 + 2.0, 0.3, 0.12), LabParts.ACCENT))


func put_up_loose(_to: Node3D) -> void:
	if is_inside_tree():
		_put_up()


func _put_up() -> void:
	log_ = FloatLog.new()
	log_.position = Vector3(LOG_AT.x, LabStream.LEVEL, -NEAR - LOG_AT.y)
	log_.ridden.connect(func() -> void: (player().other_way as LogRide).did.connect(_count), CONNECT_DEFERRED)
	_loose.add_child(log_)


func _count(what: StringName) -> void:
	_bumps += 1 if what == &"knock" else 0


func put_back() -> void:
	_step_off(player())
	super()


func back_to_the_quay() -> void:
	put_back()
	hall.go_to(id)


func arrive(_who: Player) -> void:
	_bumps = 0


func leave(who: Player) -> void:
	_step_off(who)


func _step_off(who: Player) -> void:
	if who != null and who.other_way is LogRide:
		who.on_foot()


## Whoever walks back finds a log at the quay again.
func _process(_delta: float) -> void:
	var who: Player = player()
	if hall.current != id or who == null or log_ == null or log_.rides:
		return
	if who.global_position.z > -NEAR - 1.0 and log_.position.z < -NEAR - GONE:
		put_back()


func numbers() -> Array:
	if _race == null:
		return []
	return [["time", Race.clock(_race.seconds)], ["best", Race.clock(_race.best) if _race.best < INF else "-"], ["bumps", str(_bumps)]]
