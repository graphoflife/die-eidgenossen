class_name WaterBirds
extends LifeKind
## Ducks and coots: they swim, rest, dabble for food and dive. Pairs and
## families stay together; frightened ones swim off or fly over the water.

enum {SWIM, REST, DABBLE, DIVE, FLY}

@export var pace: float = 0.42
@export var shyness: float = 6.5
## Depth of the body in the water, metres.
@export var draught: float = 0.05
## Coots dive, ducks only tip over.
@export var dives: bool = false
## The first of a group leads; the others follow in a row.
@export var family: bool = false
## Two that belong together: the first look, then the second.
@export var couple: bool = false
@export var flight_pace: float = 9.5
## Half the width that must be free on its way, metres.
@export var half_width: float = 0.17
## So far ahead it sees posts and boats, metres.
@export var sees_posts: float = 0.75
@export var voice: StringName = &"duck"
@export var voices: int = 3

var _next_call: float = randf() * 6.0


func live(delta: float) -> void:
	super(delta)
	_next_call -= delta
	if _next_call <= 0.0 and not animals.is_empty():
		_next_call = randf_range(9.0, 26.0)
		say(voice, voices, animals.pick_random().at, -13.0)


func find_place() -> Vector3:
	var place: Vector3 = somewhere()
	return _surface(place) if _swimmable(place, 0.35) and _is_free_around(place) else NOWHERE


func _swimmable(place: Vector3, depth: float) -> bool:
	return sense.is_inside_land(place.x, place.z) and sense.still_water(place.x, place.z) and sense.water_depth(place.x, place.z) > depth


## No post, boat or wall between two spots, for the whole width of the bird.
func _is_water_open(from: Vector3, to: Vector3) -> bool:
	var level: float = sense.water_level(from.x, from.z)
	var start := Vector3(from.x, level, from.z)
	var end := Vector3(to.x, level, to.z)
	# The middle too: a thin post fits between the two sides.
	return sense.is_open(start + Vector3.UP * 0.12, end + Vector3.UP * 0.12) and sense.is_way_open(start, end, half_width, 0.06, 0.22)


## Nothing above it and nothing beside it: not under a jetty or in the side of a boat.
func _is_free_around(place: Vector3) -> bool:
	var spot: Vector3 = _surface(place)
	if not sense.is_open(spot + Vector3.UP * 3.0, spot - Vector3.UP * 0.1):
		return false
	for i: int in 4:
		if not _is_water_open(spot, spot + Vector3(cos(i * PI / 2.0), 0, sin(i * PI / 2.0)) * 0.45):
			return false
	return true


func _surface(place: Vector3) -> Vector3:
	return Vector3(place.x, sense.water_level(place.x, place.z), place.z)


func settle(animal: Animal, number: int) -> void:
	if family or couple:
		animal.skin = mini(number, _models.size() - 1)
	if number > 0:
		var beside: Vector3 = sense.around(animal.home, 0.3, 0.9)
		animal.at = _surface(beside if _swimmable(beside, 0.15) and _is_water_open(animal.home, beside) and _is_free_around(beside) else animal.home)
	animal.home = animal.at
	# All water near the traveller lies at one level.
	_materials[animal.skin].set_shader_parameter(&"waterline", animal.at.y)
	animal.goal = animal.at
	animal.state = REST
	animal.left = randf_range(0.0, 3.0)
	if family and number > 0:
		animal.size *= 0.9
	_float(animal, 1.0)


## The group drifts from place to place.
func lead(group: LifeGroup, delta: float) -> void:
	group.left -= delta
	if group.left > 0.0:
		return
	group.left = randf_range(7.0, 18.0)
	for i: int in 8:
		var next: Vector3 = sense.around(group.goal, 3.0, 11.0)
		if next.distance_to(group.home) < 24.0 and _swimmable(next, 0.35) and _is_water_open(group.goal, next) and _swimmable((next + group.goal) * 0.5, 0.3):
			group.goal = _surface(next)
			return


func act(animal: Animal, delta: float) -> void:
	if animal.state != FLY:
		_watch_out(animal, delta)
	match animal.state:
		SWIM, REST: _swim(animal, delta)
		DABBLE: _dabble(animal, delta)
		DIVE: _dive(animal, delta)
		FLY: _fly(animal, delta)
	animal.turn = animal.ease_to(animal.turn, animal.look, 7.0, delta)


func _watch_out(animal: Animal, delta: float) -> void:
	var group: LifeGroup = animal.group
	if sense.danger(animal.at, shyness) and group.calm > 1.5:
		group.calm = 0.0
		say(voice, voices, animal.at, -7.0)
		var away: Vector3 = animal.at - sense.threat(animal.at)
		away.y = 0.0
		# Parents never leave their young.
		if not family and sense.person_speed > 3.0 and sense.danger(animal.at, shyness * 0.7):
			for other: Animal in group.members:
				other.fright = randf_range(0.05, 0.5)
			group.goal = _landing(animal.at, away)
			return
		for i: int in 24:
			# In a narrow bay also aside and not so far.
			var next: Vector3 = animal.at + away.normalized().rotated(Vector3.UP, randf_range(-1.0, 1.0) * (1.0 + i * 0.08)) * (randf_range(5.0, 10.0) if i < 10 else randf_range(2.5, 6.0))
			if _swimmable(next, 0.4) and _is_water_open(animal.at, next):
				group.goal = _surface(next)
				group.home = group.goal
				# Not back to that place soon.
				group.left = randf_range(16.0, 24.0)
				break
	if animal.leaving and animal.fright < 0.0 and not family:
		animal.fright = randf_range(0.0, 4.0)
	if animal.fright >= 0.0:
		animal.fright -= delta
		if animal.fright < 0.0:
			_take_off(animal)
	elif animal.leaving:
		# Too dark or too stormy: out of sight, or gone when nobody looks.
		animal.gone = sense.hidden(animal.at, 1.0)


func _landing(from: Vector3, away: Vector3) -> Vector3:
	for i: int in 14:
		var spot: Vector3 = from + away.normalized().rotated(Vector3.UP, randf_range(-1.3, 1.3)) * randf_range(22.0, 60.0)
		if _swimmable(spot, 0.5) and _is_free_around(spot):
			return _surface(spot)
	return NOWHERE


func _take_off(animal: Animal) -> void:
	animal.path = null
	var target: Vector3 = animal.group.goal if not animal.leaving else NOWHERE
	if target != NOWHERE and target.distance_to(animal.at) > 12.0:
		var spot: Vector3 = target + Vector3(randf_range(-1.5, 1.5), 0, randf_range(-1.5, 1.5))
		if _swimmable(spot, 0.3) and _is_free_around(spot):
			animal.path = FlightPath.find(sense, animal.at, _surface(spot), 3.5)
	if animal.path == null:
		animal.path = FlightPath.into_the_sky(sense, animal.at, animal.at - sense.threat(animal.at))
		if animal.path == null:
			animal.fright = randf_range(0.6, 1.4)
			return
		animal.leaving = true
	animal.state = FLY
	animal.velocity = animal.ahead() * 2.0
	marks.ring(animal.at, 0.9, 0.9)
	sounds.say(&"flutter", 3, animal.at, -5.0)


func _fly(animal: Animal, delta: float) -> void:
	var path: FlightPath = animal.path
	var to_go: float = (1.0 - path.done) * path.length
	var speed: float = move_toward(animal.velocity.length(), flight_pace if animal.leaving else minf(flight_pace, 2.2 + to_go * 0.9), 9.0 * delta)
	if not path.is_next_open(sense, speed * delta * 2.0 + 0.1):
		var other: FlightPath = FlightPath.into_the_sky(sense, animal.at, -path.direction()) if randf() < delta * 6.0 else null
		if other != null:
			animal.path = other
			animal.leaving = true
		return
	animal.at = path.advance(speed * delta)
	var direction: Vector3 = path.direction()
	animal.velocity = direction * speed
	animal.face(direction, 5.0, delta)
	var landing: float = smoothstep(4.0, 0.3, to_go) if not animal.leaving else 0.0
	animal.pitch = animal.ease_to(animal.pitch, asin(clampf(direction.y, -1.0, 1.0)) * 0.6 + landing * 0.55, 7.0, delta)
	animal.pitch -= landing * 0.55 * (1.0 - exp(-7.0 * delta))
	animal.lean = animal.ease_to(animal.lean, landing * 0.75, 7.0, delta)
	animal.fold = animal.ease_to(animal.fold, 0.30 * smoothstep(1.0, 0.2, to_go) * float(not animal.leaving), 12.0, delta)
	animal.limb = animal.ease_to(animal.limb, 0.62 + 0.3 * landing, 9.0, delta)
	animal.nod = animal.ease_to(animal.nod, 0.55, 6.0, delta)
	animal.going = 0.0
	animal.sink = animal.ease_to(animal.sink, 0.0, 6.0, delta)
	animal.look = 0.0
	if path.done >= 1.0:
		if animal.leaving:
			animal.gone = true
			return
		animal.path = null
		animal.state = REST
		animal.goal = animal.at
		animal.home = animal.at
		animal.group.home = animal.at
		animal.group.goal = animal.at
		marks.ring(animal.at, 1.3, 1.0)
		sounds.say(&"plop", 3, animal.at, -8.0)


## Where this one wants to be: beside its group, or behind its mother.
func _own_goal(animal: Animal) -> Vector3:
	var number: int = animal.group.members.find(animal)
	if number <= 0:
		return animal.group.goal
	if family:
		var before: Animal = animal.group.members[number - 1]
		var gap: float = 0.42 if number == 1 else 0.24
		return before.at - before.ahead() * gap + before.ahead().cross(Vector3.UP) * sin(animal.clock * 0.7 + number) * 0.08
	return animal.group.goal + Vector3(sin(animal.luck * TAU), 0, cos(animal.luck * TAU)) * 0.9


## The way to its goal, or the nearest one past what stands before it.
func _round_posts(animal: Animal, way: Vector3) -> Vector3:
	var there: Vector3 = way.normalized()
	for turn: float in [0.0, 0.6, -0.6, 1.2, -1.2, 1.9, -1.9]:
		var other: Vector3 = there.rotated(Vector3.UP, turn if animal.luck > 0.5 else -turn)
		if _is_water_open(animal.at, animal.at + other * sees_posts) and sense.water_depth(animal.at.x + other.x * sees_posts, animal.at.z + other.z * sees_posts) > 0.10:
			return other
	return way


func _swim(animal: Animal, delta: float) -> void:
	var goal: Vector3 = _own_goal(animal)
	var way := Vector3(goal.x - animal.at.x, 0, goal.z - animal.at.z)
	var hurry: float = 2.4 if animal.group.calm < 6.0 else 1.0
	# A duckling keeps right behind the one before it, and paddles harder to catch up.
	var follows: bool = family and animal.group.members.find(animal) > 0
	var close: float = 0.10 if follows else 0.7
	var slows_at: float = 0.30 if follows else 0.9
	var most: float = pace * hurry * (1.0 + 0.6 * smoothstep(0.3, 1.2, way.length()) if follows else 1.0)
	var speed: float = animal.velocity.length()
	speed = move_toward(speed, most * clampf(way.length() / slows_at, 0.0, 1.0) * float(way.length() > close), 0.7 * delta * hurry)
	if speed > 0.02:
		animal.face(_round_posts(animal, way), 1.7 * hurry, delta)
	animal.velocity = animal.ahead() * speed
	var next: Vector3 = animal.at + animal.velocity * delta
	if sense.water_depth(next.x, next.z) > 0.10 and (speed < 0.01 or (_is_water_open(animal.at, next + animal.ahead() * 0.3) and sense.is_open(animal.at + Vector3.UP * 0.2, next + Vector3.UP * 0.2 + animal.ahead() * 0.1))):
		animal.at = next
	else:
		# Shallow, or a post, a boat, a wall: stay on this side.
		animal.velocity = Vector3.ZERO
		# It turns on the spot; when no way is free, all stay here.
		var free: Vector3 = _round_posts(animal, way)
		animal.face(free, 1.7, delta)
		if free == way:
			animal.group.goal = _surface(animal.at)
			animal.group.home = animal.group.goal
	_float(animal, delta)
	_leave_wake(animal, speed, delta)
	# A little forward thrust with every stroke.
	animal.nod = animal.ease_to(animal.nod, 0.07 * sin(animal.clock * 6.0) * float(speed > 0.1), 8.0, delta)
	animal.thrust = 0.012 * sin(animal.clock * 6.0) * smoothstep(0.05, 0.3, speed)
	# Paddling feet; they show in clear water.
	animal.going = move_toward(animal.going, float(speed > 0.03), delta * 3.0)
	animal.stride(speed * delta, measure(animal, &"stride_walk", 0.24))
	animal.left -= delta
	if animal.left <= 0.0:
		animal.left = randf_range(1.2, 5.0)
		animal.look = randf_range(-1.0, 1.0) if randf() < 0.6 else 0.0
		var deep: bool = sense.water_depth(animal.at.x, animal.at.z) > 0.7
		if animal.group.calm > 8.0 and speed < pace * 0.6 and randf() < 0.45 and (animal.size > 0.5) and (not follows or way.length() < 0.4):
			animal.state = DIVE if dives and deep else DABBLE
			animal.left = randf_range(5.0, 9.0) if dives else randf_range(2.5, 5.5)
			animal.look = 0.0
			marks.ring(animal.at, 0.55, 0.6)


## From its feet up to the waterline.
func _depth(animal: Animal) -> float:
	# Down is light: ducklings float higher than their mother.
	var deep: float = draught * (0.6 if family and animal.skin > 0 else 1.0)
	return ((measure(animal, &"belly", 0.06) as float) + deep) * animal.size


## In the water the legs are drawn up; so much higher are the feet.
func _tuck(animal: Animal) -> float:
	return (measure(animal, &"belly", 0.06) as float) * 0.7 * animal.size


func _float(animal: Animal, delta: float) -> void:
	animal.at.y = animal.home.y - _depth(animal) + _tuck(animal) + 0.008 * sin(animal.clock * 1.9)
	animal.sink = _tuck(animal)
	animal.fold = animal.ease_to(animal.fold, 1.0, 5.0, delta)
	animal.limb = animal.ease_to(animal.limb, 0.0, 5.0, delta)
	animal.lean = animal.ease_to(animal.lean, 0.0, 5.0, delta)
	animal.pitch = animal.ease_to(animal.pitch, 0.02 * sin(animal.clock * 1.3), 6.0, delta)
	animal.roll = animal.ease_to(animal.roll, 0.03 * sin(animal.clock * 1.1), 6.0, delta)


func _leave_wake(animal: Animal, speed: float, delta: float) -> void:
	animal.from.x += speed * delta
	if animal.from.x > 0.30 * animal.size and speed > 0.12 and animal.at.distance_to(sense.eye) < 35.0:
		animal.from.x = 0.0
		var wide: float = 0.24 if family and animal.skin > 0 else 0.62
		marks.wake(Vector3(animal.at.x, animal.home.y, animal.at.z) - animal.ahead() * 0.12, animal.yaw, wide, clampf(speed * 1.1, 0.25, 0.8))


## Head down, tail to the sky.
func _dabble(animal: Animal, delta: float) -> void:
	animal.left -= delta
	var under: bool = animal.left > 0.6
	animal.pitch = animal.ease_to(animal.pitch, -1.15 + 0.07 * sin(animal.clock * 7.0) if under else 0.0, 4.5, delta)
	animal.nod = animal.ease_to(animal.nod, 0.5 if under else 0.0, 5.0, delta)
	animal.at.y = animal.home.y - _depth(animal) + _tuck(animal) * (1.0 + 0.6 * smoothstep(0.0, 1.0, -animal.pitch))
	if under and randf() < delta * 0.8:
		marks.ring(Vector3(animal.at.x, animal.home.y, animal.at.z), 0.5, 0.45)
	if animal.left <= 0.0:
		animal.state = SWIM
		animal.left = randf_range(3.0, 8.0)


func _dive(animal: Animal, delta: float) -> void:
	animal.left -= delta
	var under: bool = animal.left > 1.2
	var bed: float = sense.shape.height_at(animal.at.x, animal.at.z) + 0.12
	animal.pitch = animal.ease_to(animal.pitch, -0.9 if under else 0.5, 5.0, delta)
	var deep: float = maxf(animal.ease_to(animal.at.y, animal.home.y - (0.75 if under else _depth(animal) - _tuck(animal)), 2.4, delta), bed)
	# Not into steps or posts under water.
	if deep > animal.at.y or sense.is_open(animal.at + Vector3.UP * 0.2, Vector3(animal.at.x, deep - 0.1, animal.at.z)):
		animal.at.y = deep
	var next: Vector3 = animal.at + animal.ahead() * 0.45 * delta
	var surface := Vector3(animal.at.x, animal.home.y + 0.1, animal.at.z)
	if sense.water_depth(next.x, next.z) > 0.6 and _is_water_open(surface, surface + animal.ahead() * 0.5) and sense.is_open(animal.at, animal.at + animal.ahead() * 0.5):
		animal.at = Vector3(next.x, animal.at.y, next.z)
	if animal.left <= 0.0:
		animal.state = SWIM
		animal.left = randf_range(4.0, 9.0)
		marks.ring(Vector3(animal.at.x, animal.home.y, animal.at.z), 0.8, 0.8)
