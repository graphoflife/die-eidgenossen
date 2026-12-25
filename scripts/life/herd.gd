class_name Herd
extends LifeKind
## Animals that belong to people: cows and goats that graze, lie and chew the
## cud, lick their flanks and get up hind legs first; the dog that sits in the
## yard. They know people and only step aside.

enum {GRAZE, LOOK, STEP, LIE, SIT, LICK, BOLT}

## Running away after a blow: metres per second, seconds.
@export var bolt_pace: float = 5.2
@export var bolt_seconds := Vector2(2.2, 3.6)

@export var walk_pace: float = 0.55
@export var spread: float = 7.0
@export var roam: float = 10.0
## Closer than this they go out of the way.
@export var steps_aside: float = 1.7
## They look up when somebody is this near.
@export var notices: float = 9.0
@export var lies: float = 0.25
@export var sits: float = 0.0
## Sitting: breast up and hips lowered, share of the height of the belly.
@export var sit_lean: float = 0.62
@export var sit_sink: float = 0.55
@export var chews: bool = true
## Chewing strokes per second, and how long until the next mouthful comes up.
@export var chew_beat: float = 1.05
@export var cud_pause: float = 38.0
## Share of the decisions that end in licking its own flank.
@export var licks: float = 0.0
## Look of the first animal of each group; -1 = like all others.
@export var leader_skin: int = -1
## The looks from this number on are young ones; they stay near the others.
@export var young_from: int = -1
@export var young_share: float = 0.35
@export var bell: StringName = &""
@export var bell_db: float = -8.0
## Half length and radius of the solid body, metres; 0 = one can walk through.
@export var solid := Vector2.ZERO
@export var voice: StringName = &""
@export var voices: int = 1
@export var voice_db: float = -6.0
@export var call_pause: float = 40.0

## (x, z, height) -> bool: may it live here?
var habitat: Callable

## Quiet sounds of those that stand close.
@export var chew_sound: StringName = &""
@export var breath_sound: StringName = &""
@export var murmur_reach: float = 6.0
@export var murmur_pause := Vector2(1.6, 4.5)
@export var murmur_db: float = -12.0

var _next_murmur: float = 1.0
var _bodies: Dictionary[Animal, AnimatableBody3D] = {}
var _next_call: float = randf_range(3.0, 20.0)


func live(delta: float) -> void:
	super(delta)
	if chew_sound != &"":
		_murmur(delta)
	_next_call -= delta
	if _next_call <= 0.0 and not animals.is_empty():
		_next_call = call_pause * randf_range(0.5, 1.6)
		say(voice, voices, animals.pick_random().at + Vector3.UP * 0.6, voice_db)


func _fits(at: Vector3) -> bool:
	return sense.is_inside_land(at.x, at.z) and habitat.call(at.x, at.z, at.y)


func find_place() -> Vector3:
	var place: Vector3 = somewhere()
	return place if _fits(place) and sense.is_outside(place) else NOWHERE


## The first is grown and may wear the bell; the young come last.
func _choose_look(animal: Animal, number: int) -> void:
	if leader_skin >= 0 and number == 0:
		animal.skin = leader_skin
	elif young_from >= 0:
		var young: bool = number > 0 and randf() < young_share
		animal.skin = randi_range(young_from, _models.size() - 1) if young else randi_range(leader_skin + 1, young_from - 1)


func settle(animal: Animal, number: int) -> void:
	_choose_look(animal, number)
	for i: int in 30:
		var spot: Vector3 = sense.around(animal.home, 0.0, spread * (1.0 + i * 0.04))
		if _fits(spot) and sense.is_outside(spot) and _has_room(spot, animal):
			animal.at = spot
			break
	# No room left on this pasture: then there is one less.
	animal.gone = not _has_room(animal.at, animal)
	# Most of a herd look roughly the same way, with the wind behind them.
	animal.yaw = animal.group.members[0].yaw + randf_range(-0.9, 0.9)
	animal.state = [GRAZE, GRAZE, LOOK, LIE if randf() < lies * 2.0 else GRAZE].pick_random()
	animal.left = randf_range(3.0, 14.0)
	_hold(animal, 1.0)
	animal.nod = _reach(animal).x if animal.state == GRAZE else 0.0
	animal.from.x = randf() * cud_pause
	if solid != Vector2.ZERO:
		_make_solid(animal)


func may_begin_here(animal: Animal) -> bool:
	return _has_room(animal.at, animal)


## Distance kept from middle to middle.
func _gap(animal: Animal) -> float:
	return maxf(length_of(animal) * 0.65, 0.9)


func _has_room(spot: Vector3, animal: Animal) -> bool:
	var gap: float = _gap(animal)
	return animals.all(func(other: Animal) -> bool:
		return other == animal or (other.at.distance_to(spot) > gap and (other.state != STEP or other.goal.distance_to(spot) > gap)))


func _is_too_close(animal: Animal) -> bool:
	var gap: float = _gap(animal) * 0.6
	return animals.any(func(other: Animal) -> bool: return other != animal and other.at.distance_squared_to(animal.at) < gap * gap)


## Somebody stands close by in this direction.
## Out of a crowd it may go, but never through a neighbour.
func _is_blocked(animal: Animal, way: Vector3) -> bool:
	var gap: float = _gap(animal)
	return animals.any(func(other: Animal) -> bool:
		var there: Vector3 = other.at - animal.at
		return other != animal and there.length() < gap and there.normalized().dot(way.normalized()) > (0.25 if there.length() > gap * 0.6 else 0.0))


func _make_solid(animal: Animal) -> void:
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	# The young are smaller than the measures of their kind.
	var share: float = length_of(animal) / _models[0].far.get_aabb().size.z
	capsule.radius = solid.y * share
	capsule.height = (solid.x + solid.y) * 2.0 * share
	shape.shape = capsule
	shape.rotation.x = PI * 0.5
	shape.position.y = _belly(animal) + capsule.radius
	body.add_child(shape)
	add_child(body)
	_bodies[animal] = body
	_move_body(animal)


## Whoever runs away stops nobody, and neither does one that has fallen: an aeroplane or a
## horse would spring off as from a wall.
func _move_body(animal: Animal) -> void:
	if _bodies.has(animal):
		_bodies[animal].process_mode = Node.PROCESS_MODE_DISABLED if animal.state == BOLT or animal.lies else Node.PROCESS_MODE_INHERIT
	var place := Transform3D(Basis(Vector3.UP, animal.yaw), animal.at - Vector3.UP * animal.sink)
	if _bodies.has(animal) and not (_bodies[animal].transform.origin.distance_squared_to(place.origin) < 0.0004 and absf(angle_difference(_bodies[animal].rotation.y, animal.yaw)) < 0.02):
		_bodies[animal].transform = place


func forgotten(animal: Animal) -> void:
	if _bodies.has(animal):
		_bodies[animal].queue_free()
		_bodies.erase(animal)


func _belly(animal: Animal) -> float:
	return (measure(animal, &"belly", 0.4) as float) * animal.size


func _reach(animal: Animal) -> Vector3:
	return measure(animal, &"reach_down", Vector3(1.2, -0.1, 0.0))


## Cattle and goats go down on their knees first and get up hind legs first:
## both times the breast is lower than the hips on the way.
func _kneel(animal: Animal) -> void:
	var down: float = clampf(animal.sink / _belly(animal), 0.0, 1.0)
	if down > 0.02 and animal.state != GRAZE:
		var ahead: float = 1.0 - pow(1.0 - down, 3.2)
		animal.lean = -atan((ahead - down) * _belly(animal) / (length_of(animal) * 0.42))


func _hold(animal: Animal, share: float) -> void:
	var soft: bool = measure(animal, &"soft_skin", false)
	var lean: float = 0.0
	var sink: float = 0.0
	match animal.state:
		GRAZE:
			lean = _reach(animal).y
			sink = minf(_reach(animal).z * animal.size, _belly(animal) * 0.2)
		LIE: sink = _belly(animal) * 0.98
		LICK: lean = 0.0
		SIT:
			lean = sit_lean
			sink = _belly(animal) * sit_sink
	animal.lean = lerpf(animal.lean, lean, share)
	animal.sink = lerpf(animal.sink, sink, share)
	if soft:
		_kneel(animal)
	stand_on_ground(animal, minf(share * 2.0, 1.0))


## It jumps up and runs, and the others look round.
func be_struck(animal: Animal, hit: Hit) -> void:
	animal.state = BOLT
	animal.left = randf_range(bolt_seconds.x, bolt_seconds.y)
	animal.goal = (hit.way * Vector3(1, 0, 1)).normalized()
	animal.look = 0.0
	_move_body(animal)
	say(voice, voices, animal.at + Vector3.UP * 0.6, voice_db + 6.0)
	for other: Animal in animals:
		if other != animal and other.at.distance_to(animal.at) < 7.0 and other.state != BOLT:
			other.state = LOOK
			other.left = randf_range(3.0, 6.0)


## A bang: the whole herd runs, each a little differently.
func _run_from(animal: Animal, bang: Vector3) -> void:
	animal.state = BOLT
	animal.left = randf_range(bolt_seconds.x, bolt_seconds.y) + 0.8
	var away: Vector3 = (animal.at - bang) * Vector3(1, 0, 1)
	animal.goal = (away.normalized() if away.length() > 0.1 else Vector3.RIGHT).rotated(Vector3.UP, randf_range(-0.5, 0.5))
	animal.look = 0.0
	if randf() < 0.3:
		say(voice, voices, animal.at + Vector3.UP * 0.6, voice_db + 6.0)


func _lie(animal: Animal, delta: float) -> void:
	super(animal, delta)
	_move_body(animal)


## goal is the direction here, not a place.
func _bolt(animal: Animal, delta: float) -> void:
	animal.lean = animal.ease_to(animal.lean, 0.0, 8.0, delta)
	animal.sink = animal.ease_to(animal.sink, 0.0, 8.0, delta)
	animal.nod = animal.ease_to(animal.nod, 0.0, 6.0, delta)
	animal.going = move_toward(animal.going, 2.0, delta * 5.0)
	var pace: float = bolt_pace * smoothstep(0.0, 1.6, animal.going) * smoothstep(0.0, 0.6, animal.left)
	var there: Vector3 = animal.at + animal.goal * maxf(length_of(animal), 0.8)
	there = sense.on_ground(there.x, there.z)
	if not sense.is_inside_land(there.x, there.z) or sense.water_depth(there.x, there.z) > 0.3 \
			or not sense.is_way_open(animal.at + animal.goal * (solid.x + solid.y), there + animal.goal * solid.x, maxf(solid.y, 0.08), 0.3 + solid.y, 0.3 + solid.y * 2.0):
		# Something in the way: along it.
		animal.goal = animal.goal.rotated(Vector3.UP, (1.0 if animal.luck > 0.5 else -1.0) * 6.0 * delta)
		pace *= 0.35
	animal.face(animal.goal, 7.0, delta)
	animal.at += animal.goal * pace * delta
	animal.stride(pace * delta, measure(animal, &"stride_run", 1.4))
	stand_on_ground(animal, 1.0 - exp(-10.0 * delta))
	if animal.left <= 0.0:
		animal.state = LOOK
		animal.left = randf_range(4.0, 8.0)
		animal.home = animal.at
	_move_body(animal)


func act(animal: Animal, delta: float) -> void:
	if animal.state == BOLT:
		animal.left -= delta
		_bolt(animal, delta)
		return
	var bang: Vector3 = Surroundings.bang_near(animal.at)
	if bang != Vector3.INF:
		_run_from(animal, bang)
		return
	animal.left -= delta
	var near: bool = animal.at.distance_to(sense.person) < notices
	# In the evening they are led into the stable, when nobody looks.
	if animal.leaving and sense.hidden(animal.at, 2.0):
		animal.gone = true
	if animal.state != STEP and animal.at.distance_to(sense.person) < steps_aside * (0.6 if animal.state == LIE else 1.0) and sense.person_speed > 0.5:
		_step_aside(animal)
	_hold(animal, 1.0 - exp(-(1.5 if animal.state == LIE or animal.sink > _belly(animal) * 0.3 else 4.0) * delta))
	_chew(animal, delta)
	if animal.state != STEP:
		animal.going = move_toward(animal.going, 0.0, delta * 2.5)
	match animal.state:
		GRAZE:
			# Tears off grass with small jerks, and swings its head to the next tuft.
			animal.nod = animal.ease_to(animal.nod, _reach(animal).x * (1.0 - 0.06 * maxf(sin(animal.clock * 5.3), 0.0)), 2.6, delta)
			animal.look = 0.38 * sin(animal.clock * 0.33 + animal.luck * 6.0)
		LICK:
			# Head far round to the flank, with short strokes of the tongue.
			animal.nod = animal.ease_to(animal.nod, _reach(animal).x * (0.49 + 0.11 * sin(animal.clock * 5.0)), 3.0, delta)
			animal.look = (1.0 if animal.luck > 0.5 else -1.0) * (1.75 + 0.06 * sin(animal.clock * 5.0))
		LOOK, LIE, SIT:
			animal.nod = animal.ease_to(animal.nod, _reach(animal).x * 0.12, 2.2, delta)
			if near:
				var there: Vector3 = sense.person - animal.at
				animal.look = clampf(angle_difference(animal.yaw, atan2(-there.x, -there.z)), -1.25, 1.25)
			elif randf() < delta * 0.25:
				animal.look = randf_range(-0.9, 0.9)
		STEP: _step(animal, delta)
	if animal.state != STEP and animal.state != LIE and _is_too_close(animal):
		animal.left = 0.0
	if animal.left <= 0.0 and animal.state != STEP:
		_choose(animal, near)
	animal.turn = animal.ease_to(animal.turn, animal.look, 2.4, delta)
	_move_body(animal)


## Who stands close hears them chew and breathe.
func _murmur(delta: float) -> void:
	_next_murmur -= delta
	if _next_murmur > 0.0:
		return
	_next_murmur = randf_range(murmur_pause.x, murmur_pause.y)
	for animal: Animal in animals:
		if animal.at.distance_to(sense.eye) < murmur_reach and animal.state != STEP:
			var breathes: bool = breath_sound != &"" and randf() < 0.3
			sounds.ring(breath_sound if breathes else chew_sound, animal.at + Vector3.UP * 0.5, murmur_db)
			return


## fold above 1 opens the jaw, see animal.gdshader. Lying and standing at rest
## they chew the cud: forty strokes, a pause, and the next mouthful comes up.
func _chew(animal: Animal, delta: float) -> void:
	if not chews:
		return
	var open: float = 0.0
	animal.from.x = fposmod(animal.from.x + delta, cud_pause)
	match animal.state:
		LIE, LOOK:
			if animal.from.x < cud_pause * 0.86:
				open = 0.5 - 0.5 * cos(animal.clock * TAU * chew_beat)
			elif animal.from.x > cud_pause * 0.95:
				animal.nod -= _reach(animal).x * 0.6 * delta
		GRAZE: open = 0.5 - 0.5 * cos(animal.clock * TAU * chew_beat * 1.35)
		LICK: open = 0.4
	animal.fold = animal.ease_to(animal.fold, 1.0 + open, 12.0, delta)


func _choose(animal: Animal, near: bool) -> void:
	if not _has_room(animal.at, animal):
		_walk_to(animal, 1.2, 4.5, 2.0)
	elif animal.state == LIE and randf() < 0.6:
		animal.left = randf_range(12.0, 40.0)
	elif randf() < sits:
		animal.state = SIT
		animal.left = randf_range(8.0, 25.0)
	elif randf() < licks:
		animal.state = LICK
		animal.left = randf_range(4.0, 9.0)
	elif randf() < lies * 0.4:
		animal.state = LIE
		animal.left = randf_range(30.0, 90.0)
	elif (near and randf() < 0.5) or randf() < 0.3:
		animal.state = LOOK
		animal.left = randf_range(2.5, 7.0)
	elif randf() < 0.6:
		_walk_to(animal, 1.2, 4.5, 0.9)
	else:
		animal.state = GRAZE
		animal.left = randf_range(6.0, 18.0)


func _step_aside(animal: Animal) -> void:
	var away: Vector3 = animal.at - sense.person
	animal.group.direction = Vector3(away.x, 0, away.z).normalized()
	for i: int in 8:
		var goal: Vector3 = animal.at + animal.group.direction.rotated(Vector3.UP, randf_range(-1.0, 1.0)) * 2.6
		if _go_there(animal, sense.on_ground(goal.x, goal.z)):
			return
	animal.left = 1.0


## arc: only roughly forwards, nobody turns on the spot to graze.
func _walk_to(animal: Animal, least: float, most: float, arc: float) -> void:
	for i: int in 8:
		var way: Vector3 = animal.ahead().rotated(Vector3.UP, randf_range(-arc, arc) * (1.0 + i * 0.3)) * randf_range(least, most)
		var goal: Vector3 = sense.on_ground(animal.at.x + way.x, animal.at.z + way.z)
		if goal.distance_to(animal.home) < roam and _go_there(animal, goal):
			return
	animal.state = GRAZE
	animal.left = randf_range(4.0, 9.0)


func _go_there(animal: Animal, goal: Vector3) -> bool:
	var out: Vector3 = (goal - animal.at).normalized() * (solid.x + solid.y)
	if not _fits(goal) or not _has_room(goal, animal) or not sense.is_way_open(animal.at, goal + out, maxf(solid.y, 0.08), 0.15 if solid.y > 0.0 else 0.06, 0.15 + solid.y * 2.0):
		return false
	animal.goal = goal
	animal.state = STEP
	animal.left = 14.0
	animal.look = 0.0
	return true


func _step(animal: Animal, delta: float) -> void:
	var way: Vector3 = animal.goal - animal.at
	way.y = 0.0
	animal.nod = animal.ease_to(animal.nod, _reach(animal).x * 0.25, 2.5, delta)
	if way.length() < 0.12 or animal.left <= 0.0 or _is_blocked(animal, way):
		animal.state = LOOK if animal.at.distance_to(sense.person) < notices else GRAZE
		animal.left = randf_range(4.0, 12.0)
		return
	# First it gets up.
	var up: float = 1.0 - smoothstep(0.1, 0.45, animal.sink / _belly(animal))
	animal.face(way, 1.1 * up, delta)
	animal.going = move_toward(animal.going, up, delta * 2.0)
	var metres: float = minf(walk_pace * animal.going * maxf(animal.ahead().dot(way.normalized()), 0.0) * delta, way.length())
	animal.at += way.normalized() * metres
	var before: float = animal.phase
	var stride_length: float = measure(animal, &"stride_walk", 0.8)
	# While it turns on the spot the legs step, too.
	animal.stride(maxf(metres, 0.25 * walk_pace * animal.going * delta), stride_length)
	# The weight goes from side to side, and the head swings with it.
	animal.roll += 0.018 * sin(animal.phase * TAU) * animal.going
	animal.nod += _reach(animal).x * 0.05 * sin(animal.phase * TAU * 2.0) * delta * 8.0
	if bell != &"" and animal.skin == leader_skin and int(before * 2.0) != int(animal.phase * 2.0) and randf() < 0.7:
		_ring(animal)


func _ring(animal: Animal) -> void:
	sounds.ring(bell, animal.at + Vector3.UP * 0.7, bell_db)
