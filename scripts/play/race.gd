class_name Race
extends Node3D
## A race against the clock for everybody and everywhere: watches the player
## between start and finish: time, gates missed, best time. Whatever carries them
## (skis today, a car or a boat later) does not matter. Nobody sees a clock until
## they cross the start. The course is any line: a function, or points as in a
## quest file, see along().

signal started
signal finished(seconds: float, missed: int, best: bool)
## Given up or carried away before the finish.
signal broken_off

const GROUP: StringName = &"race"

## Metres of the way at start and finish, and how wide the lines are.
var middle: Callable
var from: float = 0.0
var to: float = 100.0
var half: float = 8.0
var gates: Array[PisteGate] = []
## What the gates look like: PisteGate, BuoyGate, RingGate; on the water they float.
var kind: GDScript = PisteGate
var on_water: bool = false
## False: whoever holds the race tells the time at the finish.
var tells: bool = true

var running: bool = false
var seconds: float = 0.0
var missed: int = 0
var best: float = INF

var _before: float = INF
var _crossed: int = 0


## A course through these points, rounded at the corners. Beyond both ends it goes straight on.
static func along(points: PackedVector2Array) -> Race:
	var race := Race.new()
	var line := Curve2D.new()
	line.bake_interval = 1.0
	for i: int in points.size():
		var bend: Vector2 = (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]) / 6.0
		line.add_point(points[i], -bend, bend)
	var length: float = line.get_baked_length()
	var ahead: Vector2 = (line.sample_baked(1.0) - points[0]).normalized()
	var on: Vector2 = (points[-1] - line.sample_baked(length - 1.0)).normalized()
	race.middle = func(down: float) -> Vector2:
		if down < 0.0:
			return points[0] + ahead * down
		return line.sample_baked(down, true) if down <= length else points[-1] + on * (down - length)
	return race


func _enter_tree() -> void:
	add_to_group(GROUP)


## Only one race at a time: the others of the place are not there meanwhile.
func rest(resting: bool) -> void:
	_stop()
	visible = not resting
	process_mode = Node.PROCESS_MODE_DISABLED if resting else Node.PROCESS_MODE_INHERIT


func add_gate(down: float, aside: float, blue: bool, open: float = 4.0) -> void:
	var gate: PisteGate = kind.new(open, blue)
	var ahead: Vector2 = ((middle.call(down + 1.0) as Vector2) - (middle.call(down - 1.0) as Vector2)).normalized()
	var at: Vector2 = (middle.call(down) as Vector2) + Vector2(-ahead.y, ahead.x) * aside
	gate.position = Vector3(at.x, TerrainShape.shared().water_level_at(at.x, at.y), at.y) if on_water else TerrainShape.shared().on_ground(at)
	gate.rotation.y = atan2(-ahead.x, -ahead.y)
	gate.set_meta(&"down", down)
	gate.passed.connect(_on_gate.bind(gate))
	gates.append(gate)
	add_child(gate)


func _on_gate(clean: bool, gate: PisteGate) -> void:
	if not running:
		return
	_crossed += 1
	var player := get_tree().get_first_node_in_group(&"player") as Player
	# A little ahead, or a fast skier leaves the sound behind.
	gate.answer(clean, player.global_position + player.velocity * 0.25 + Vector3.UP)
	if not clean:
		missed += 1
		Prompt.tell(SkiTexts.of("missed"), 1.4)


## Reads the player itself, whatever they ride.
func _process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player == null or player.other_way == null:
		_stop()
		return
	var at: Vector3 = player.global_position
	for gate: PisteGate in gates:
		gate.watch(at, player.velocity)
	var down: float = _down(Vector2(at.x, at.z))
	if running:
		seconds += delta
	if _before != INF and absf(down - _before) < 8.0:
		if not running and _before < from and down >= from:
			running = true
			# The part of this frame after the line.
			seconds = delta * clampf((down - from) / maxf(down - _before, 0.001), 0.0, 1.0)
			missed = 0
			_crossed = 0
			started.emit()
		elif running and _before < to and down >= to:
			seconds -= delta * clampf((down - to) / maxf(down - _before, 0.001), 0.0, 1.0)
			missed += maxi(gates.size() - _crossed, 0)
			running = false
			var is_best: bool = missed == 0 and seconds < best
			if is_best:
				best = seconds
			finished.emit(seconds, missed, is_best)
			if tells:
				_tell(is_best)
	elif running and _before != INF:
		_stop()  # carried elsewhere
	_before = down


## Metres of the way that the runner has come to.
func reached() -> float:
	return _before if _before != INF else from


func _tell(is_best: bool) -> void:
	var time: String = clock(seconds)
	if missed > 0:
		Prompt.tell(SkiTexts.of("done_missed") % [time, missed], 6.0)
	else:
		Prompt.tell(SkiTexts.of("done_best" if is_best else "done") % time, 6.0)


func _stop() -> void:
	var was: bool = running
	running = false
	_before = INF
	if was:
		broken_off.emit()


## Metres of the way nearest to a point: from the last one, in small steps.
func _down(at: Vector2) -> float:
	var guess: float = _before if _before != INF else from
	# After a round the finish may lie beside the start: only the start counts then.
	if not running and (middle.call(guess) as Vector2).distance_to(at) > 12.0:
		guess = from
	if (middle.call(guess) as Vector2).distance_to(at) > 60.0:
		guess = from - 20.0
		var nearest: float = INF
		for i: int in ceili((to - from + 40.0) / 10.0):
			var d: float = (middle.call(from - 20.0 + i * 10.0) as Vector2).distance_to(at)
			if d < nearest:
				nearest = d
				guess = from - 20.0 + i * 10.0
	for i: int in 4:
		var here: Vector2 = middle.call(guess)
		var ahead: Vector2 = (middle.call(guess + 1.0) as Vector2) - here
		guess += clampf((at - here).dot(ahead) / ahead.length_squared(), -12.0, 12.0)
	return clampf(guess, from - 60.0, to + 60.0)


static func clock(s: float) -> String:
	return "%d:%05.2f" % [int(s / 60.0), fmod(s, 60.0)] if s >= 60.0 else "%.2f" % s
