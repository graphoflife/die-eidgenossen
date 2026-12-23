class_name SkyCirclers
extends LifeKind
## Birds that ride the warm air in wide circles, hardly moving a wing.

@export var radius_min: float = 22.0
@export var radius_max: float = 45.0
@export var high_min: float = 38.0
@export var high_max: float = 80.0
@export var pace: float = 9.0
## Never closer to a slope than this, metres.
@export var least_clearance: float = 7.0
## Metres per second upwards when a slope comes near.
@export var fastest_climb: float = 8.0
## Share of time with wing beats.
@export var flapping: float = 0.12
## A dense flock that streams around like one body, instead of single birds.
@export var together: bool = false
@export var voice: StringName = &"kite"
@export var voices: int = 2
@export var voice_db: float = 2.0
@export var call_pause: float = 28.0

var _next_call: float = randf_range(4.0, 20.0)


func live(delta: float) -> void:
	super(delta)
	_next_call -= delta
	if _next_call <= 0.0 and not animals.is_empty():
		_next_call = call_pause * randf_range(0.6, 1.5)
		say(voice, voices, animals.pick_random().at, voice_db)


func find_place() -> Vector3:
	return somewhere()


func settle(animal: Animal, _number: int) -> void:
	# home: middle of the circle; goal.x radius, goal.y height, goal.z side.
	animal.goal = Vector3(randf_range(radius_min, radius_max), randf_range(high_min, high_max), animal.group.direction.x)
	if _number == 0:
		animal.group.direction.x = 1.0 if randf() < 0.5 else -1.0
		animal.group.left = 0.0
	animal.goal.z = animal.group.direction.x
	animal.clock = randf() * 60.0
	if together:
		animal.goal.y = (high_min + high_max) * 0.5
	animal.left = randf() * TAU
	if together:
		animal.left = animal.group.home.x + randf_range(-0.55, 0.55)
		animal.goal.x = (radius_min + radius_max) * 0.5 + randf_range(-3.0, 3.0)
	animal.home.y = _ground_below(animal.home) + animal.goal.y
	animal.fold = 0.0
	_place(animal, 0.0)
	animal.at.y = maxf(animal.at.y, ground_at(animal.at) + least_clearance)
	animal.yaw = _heading(animal)
	if not sense.arrived and animal.shown > 0.0 and not sense.hidden(animal.at, 2.0):
		# Its circle can be seen from here: not now, the next try finds another.
		animal.shown = 0.0
		animal.gone = true


## Highest ground around the circle, so that no slope comes in the way.
func _ground_below(middle: Vector3) -> float:
	var top: float = -100.0
	for i: int in 8:
		var angle: float = TAU * i / 8.0
		top = maxf(top, sense.shape.compute_height(middle.x + cos(angle) * radius_max, middle.z + sin(angle) * radius_max))
	return maxf(top, sense.shape.compute_height(middle.x, middle.z))


func lead(group: LifeGroup, delta: float) -> void:
	group.left -= delta
	if group.left > 0.0:
		return
	# The bubble of warm air drifts with the wind and dies; they look for the next.
	group.left = randf_range(14.0, 30.0)
	var next: Vector3 = sense.around(sense.eye, nearest * 0.5, furthest)
	if fits_height(next) and sense.is_inside_land(next.x, next.z):
		group.home = next
		group.goal.y = _ground_below(next)


func _heading(animal: Animal) -> float:
	var side: float = animal.goal.z
	return atan2(sin(animal.left) * side, -cos(animal.left) * side)


func _place(animal: Animal, delta: float) -> void:
	var radius: float = animal.goal.x * (1.0 + 0.15 * sin(animal.clock * 0.13 + animal.luck * 6.0))
	animal.left += animal.goal.z * pace / radius * delta
	if together:
		# Waves run through the flock; it narrows and widens.
		var wave: float = sin(animal.group.age * 0.5 + animal.left)
		radius = animal.goal.x * (1.0 + 0.25 * sin(animal.group.age * 0.23))
		animal.at = animal.home + Vector3(cos(animal.left) * radius, 3.5 * wave + (animal.luck - 0.5) * 4.0, sin(animal.left) * radius)
		return
	animal.at = animal.home + Vector3(cos(animal.left) * radius, 2.0 * sin(animal.clock * 0.31), sin(animal.left) * radius)


## The land there: as computed, and as it is drawn. On rock they differ by metres.
func ground_at(spot: Vector3) -> float:
	return maxf(sense.shape.compute_height(spot.x, spot.z), sense.shape.height_at(spot.x, spot.z))


func act(animal: Animal, delta: float) -> void:
	var target: Vector3 = animal.group.home
	var drift: float = 1.6 * delta
	animal.home.x = move_toward(animal.home.x, target.x, drift)
	animal.home.z = move_toward(animal.home.z, target.z, drift)
	var ground: float = maxf(animal.group.goal.y, sense.shape.compute_height(animal.at.x, animal.at.z))
	# A slope that comes closer along the way lifts them faster.
	var short: float = 0.0
	for seconds: float in [0.0, 1.0, 2.0, 3.5]:
		var ahead: Vector3 = animal.at + animal.ahead() * pace * seconds
		short = maxf(short, sense.shape.height_at(ahead.x, ahead.z) + least_clearance - animal.at.y)
	animal.home.y = move_toward(animal.home.y, ground + animal.goal.y + short, minf(1.4 + short * 2.5, fastest_climb) * delta)
	if animal.leaving:
		# Off over the ridge, higher and higher, until it is a dot.
		animal.goal.x += 5.0 * delta
		animal.goal.y += 3.0 * delta
		animal.shown = maxf(animal.shown - delta * 0.75, 0.0) if animal.at.distance_to(sense.eye) > unseen_from else animal.shown
		animal.gone = animal.shown <= 0.0 or (sense.hidden(animal.at, 3.0) and Weather.current.precipitation > 0.4)
	_place(animal, delta)
	# When a wall of rock comes up faster than it can climb.
	animal.at.y = maxf(animal.at.y, sense.shape.height_at(animal.at.x, animal.at.z) + 2.0)
	animal.yaw = _heading(animal)
	var wave: float = sin(animal.clock * 0.8 + animal.luck * 20.0) * 0.5 + 0.5
	animal.limb = animal.ease_to(animal.limb, 0.5 if wave < flapping else 0.03, 4.0, delta)
	# Leaning into the circle, correcting now and then.
	animal.roll = animal.goal.z * -clampf(pace * pace / (animal.goal.x * 9.8) * 1.7, 0.15, 0.75) + 0.07 * sin(animal.clock * 0.9)
	animal.turn = 0.3 * sin(animal.clock * 0.6)
	animal.nod = 0.35
