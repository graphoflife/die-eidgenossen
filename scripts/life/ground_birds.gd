class_name GroundBirds
extends LifeKind
## Birds that look for food on the ground: they hop or walk, peck, look up,
## and fly off together when somebody comes too close. One kind may sing from
## a roof, another wades.

enum {LOOK, PECK, HOP, WALK, FLY, PERCH, RUN, BATHE}

## Shares of one hop: crouching, in the air, landing.
const CROUCH: float = 0.30
const LANDING: float = 0.82
## Seats lie up to this far from the marked spot of a ridge, metres.
const RIDGE_REACH: float = 1.8
## Two that stand too close part at least this fast, metres per second.
const LEAST_WAY: float = 0.30
## Its flock has taken fright within this time, seconds: only then one hears the wings.
const FRIGHTENED: float = 2.0

@export_group("On the ground")
## Distance kept to the next bird, in body lengths.
@export var elbow_room: float = 0.95
@export var hops: bool = true
@export var step_length: float = 0.13
@export var walk_pace: float = 0.35
@export var roam: float = 4.0
@export var spread: float = 2.2
@export var shyness: float = 6.0
@export var peck_chance: float = 0.55
@export var look_time: float = 0.8
## The head stays still in space while the body moves on, then jumps ahead.
@export var nods: bool = false
## Share of each step in which the head stays still.
@export var head_rests: float = 0.6
## Seconds for one hop.
@export var hop_time: float = 0.17
## Chance to take a bath in the dust instead of looking up.
@export var bathes: float = 0.0
@export_group("In the air")
## Seconds until a flock looks for another place.
@export var moves_on: float = 40.0
@export var flies: bool = true
@export var flight_pace: float = 8.0
@export var flight_high: float = 4.0
@export var flap: float = 0.85
## Small birds beat their wings in bursts and dip in between.
@export var bounding: bool = false
@export_group("Voice")
## How its wings sound when it flies up, see LifeSounds.wings.
@export var wings: StringName = &"small"
@export var voice: StringName = &""
@export var voices: int = 1
@export var voice_db: float = -8.0
@export var call_pause: float = 9.0
@export var sings: bool = false
## Share that starts on a roof; 1 = lives nowhere else.
@export var on_roofs: float = 0.0

## (x, z, height) -> bool: may it live here?
var habitat: Callable
var perches: Perches
var _next_call: float = randf() * 8.0


func live(delta: float) -> void:
	super(delta)
	_next_call -= delta
	if _next_call <= 0.0 and voice != &"" and not animals.is_empty():
		_next_call = call_pause * randf_range(0.5, 1.6)
		var caller: Animal = animals.pick_random()
		if not sings or caller.state == PERCH:
			say(voice, voices, caller.at, voice_db)


func find_place() -> Vector3:
	var place: Vector3 = somewhere()
	return place if _suits(place) else NOWHERE


func _suits(place: Vector3) -> bool:
	return sense.is_inside_land(place.x, place.z) and fits_height(place) and habitat.call(place.x, place.z, place.y) and sense.is_outside(place)


func settle(animal: Animal, _number: int) -> void:
	for i: int in 14:
		var spot: Vector3 = sense.around(animal.home, 0.0, spread)
		if habitat.call(spot.x, spot.z, spot.y) and sense.is_outside(spot) and _has_room(animal, spot):
			animal.at = spot
			break
	animal.state = LOOK
	animal.left = randf()
	animal.group.left = moves_on * randf_range(0.2, 1.2)
	if perches != null and randf() < maxf(on_roofs, 0.75 if sings else 0.0):
		var perch: Vector3 = perches.near(animal.at, 45.0)
		var seat: Vector3 = _free_seat(animal, perch) if perch != Vector3.INF else Vector3.INF
		if seat != Vector3.INF:
			animal.at = seat
			animal.state = PERCH
			animal.left = randf_range(20.0, 60.0)
	if on_roofs >= 1.0 and animal.state != PERCH:
		animal.gone = true


## Nobody stands, walks, runs or lands where another one is or is going to.
func _has_room(animal: Animal, spot: Vector3) -> bool:
	var room: float = length_of(animal) * elbow_room
	for other: Animal in animals:
		if other == animal:
			continue
		if other.state != FLY and other.at.distance_squared_to(spot) < room * room:
			return false
		var goes: bool = other.state == WALK or other.state == HOP or other.state == RUN
		if (goes and other.goal.distance_squared_to(spot) < room * room) or (other.state == FLY and other.home.distance_squared_to(spot) < room * room):
			return false
	return true


## Those who meet on one spot take small steps apart until there is room.
func _make_way(animal: Animal, delta: float) -> void:
	var room: float = length_of(animal) * 0.55
	var away := Vector3.ZERO
	for other: Animal in animals:
		if other == animal or other.state == FLY:
			continue
		var there: Vector3 = (animal.at - other.at) * Vector3(1, 0, 1)
		var far: float = there.length()
		if far < room and absf(animal.at.y - other.at.y) < 1.0:
			away += (there / far if far > 0.01 else Vector3.RIGHT.rotated(Vector3.UP, animal.luck * TAU)) * (1.1 - far / room)
	if away == Vector3.ZERO:
		return
	if away.length() < 0.05:
		# Just between two others: out to one side.
		away = away.rotated(Vector3.UP, PI * 0.5) + Vector3.RIGHT.rotated(Vector3.UP, animal.luck * TAU)
	var metres: float = maxf(walk_pace, LEAST_WAY) * delta
	# Something in the way? Then round it.
	for turn: float in [0.0, 0.8, -0.8, 1.6, -1.6]:
		var next: Vector3 = animal.at + away.normalized().rotated(Vector3.UP, turn) * metres
		next.y = sense.shape.height_at(next.x, next.z)
		if _is_step_open(animal, next):
			animal.at = next
			animal.going = move_toward(animal.going, 0.7, delta * 14.0)
			animal.stride(metres, measure(animal, &"stride_walk", 0.15))
			return


## Somebody close by, and in front?
func _is_blocked(animal: Animal, way: Vector3) -> bool:
	var room: float = length_of(animal) * elbow_room
	for other: Animal in animals:
		if other != animal and other.state != FLY:
			var there: Vector3 = other.at - animal.at
			# Whoever already stands inside another may always leave.
			if there.length_squared() < room * room and there.length_squared() > room * room * 0.25 and there.dot(way) > 0.0:
				return true
	return false


## A cow or a goat may have come into the way since it was chosen.
func _is_step_open(animal: Animal, to: Vector3) -> bool:
	var further: Vector3 = to + (to - animal.at).normalized() * 0.15
	return sense.is_open(animal.at + Vector3.UP * 0.2, further + Vector3.UP * 0.2)


## Now and then a flock moves on by itself.
func lead(group: LifeGroup, delta: float) -> void:
	group.left -= delta
	if group.left > 0.0 or not flies:
		return
	group.left = moves_on * randf_range(0.5, 1.6)
	if group.members.any(func(a: Animal) -> bool: return a.state == FLY or a.state == PERCH or a.leaving):
		return
	for i: int in 6:
		var next: Vector3 = sense.around(group.home, 12.0, 45.0)
		if next.distance_to(sense.eye) < furthest * 1.3 and _suits(next) and not sense.danger(next, shyness * 1.5):
			group.goal = next
			for animal: Animal in group.members:
				animal.fright = randf_range(0.0, 0.9)
			return


func act(animal: Animal, delta: float) -> void:
	if animal.state != FLY and animal.state != RUN:
		_watch_out(animal, delta)
	match animal.state:
		LOOK: _look(animal, delta)
		PECK: _peck(animal, delta)
		HOP: _hop(animal, delta)
		WALK, RUN: _walk(animal, delta)
		FLY: _fly(animal, delta)
		PERCH: _perch(animal, delta)
		BATHE: _bathe(animal, delta)
	if animal.state in [LOOK, PECK, WALK, BATHE]:
		_make_way(animal, delta)
	animal.turn = animal.ease_to(animal.turn, animal.look, 16.0, delta)


## One frightened bird takes the whole flock with it.
func _watch_out(animal: Animal, delta: float) -> void:
	var group: LifeGroup = animal.group
	var threatened: bool = sense.danger(animal.at, shyness * (0.6 if animal.state == PERCH else 1.0))
	if threatened and animal.fright < 0.0:
		if group.calm > 1.0:
			group.goal = _refuge(animal)
			if not flies and voice != &"":
				say(voice, voices, animal.at, voice_db + 3.0)
		group.calm = 0.0
		for other: Animal in group.members:
			if other.fright < 0.0 and other.state != FLY and other.at.distance_to(animal.at) < shyness * 1.5:
				other.fright = randf_range(0.0, 0.35)
		animal.fright = 0.01
	if animal.leaving and flies and animal.fright < 0.0:
		animal.fright = randf_range(0.0, 3.0)
	if animal.fright >= 0.0:
		animal.fright -= delta
		# It ducks before it jumps off.
		if flies and animal.fright < 0.12 and animal.state != PERCH:
			animal.sink = animal.ease_to(animal.sink, _leg(animal) * 0.35, 30.0, delta)
		if animal.fright < 0.0:
			_escape(animal)


## Where the flock goes: another good place away from the traveller.
func _refuge(animal: Animal) -> Vector3:
	var away: Vector3 = animal.at - sense.threat(animal.at)
	away.y = 0.0
	away = away.normalized()
	if not flies:
		for i: int in 8:
			var near: Vector3 = animal.at + away.rotated(Vector3.UP, randf_range(-1.3, 1.3)) * randf_range(3.5, 7.0)
			near.y = sense.shape.height_at(near.x, near.z)
			if habitat.call(near.x, near.z, near.y) and sense.is_open(animal.at + Vector3.UP * 0.3, near + Vector3.UP * 0.3):
				return near
		# None of its own places is near: any dry way out, so nobody stays in danger.
		for i: int in 24:
			var out: Vector3 = animal.at + away.rotated(Vector3.UP, randf_range(-0.14, 0.14) * i) * randf_range(3.5, 8.0) * (1.0 if i < 16 else 0.6)
			out.y = sense.shape.height_at(out.x, out.z)
			if _is_dry(out) and sense.is_open(animal.at + Vector3.UP * 0.3, out + Vector3.UP * 0.3):
				return out
		return NOWHERE
	if perches != null and randf() < 0.4:
		var perch: Vector3 = perches.near(animal.at + away * 25.0, 30.0)
		if perch != Vector3.INF:
			return perch
	for i: int in 10:
		var far: Vector3 = animal.at + away.rotated(Vector3.UP, randf_range(-1.1, 1.1)) * randf_range(3.0, 7.0) * minf(shyness, 9.0)
		far.y = sense.shape.height_at(far.x, far.z)
		if _suits(far):
			return far
	return NOWHERE


## Ground to run over in need, whether it likes to live there or not.
func _is_dry(at: Vector3) -> bool:
	return sense.is_inside_land(at.x, at.z) and sense.water_depth(at.x, at.z) <= 0.0 and sense.is_outside(at)


func _escape(animal: Animal) -> void:
	animal.look = 0.0
	if not flies:
		if animal.group.goal != NOWHERE:
			# Each one to a place of its own; a big flock needs more ground.
			var wide: float = length_of(animal) * (1.0 + sqrt(animal.group.members.size()))
			animal.goal = animal.group.goal
			for i: int in 12:
				var beside: Vector3 = sense.around(animal.group.goal, 0.0, wide)
				if _is_dry(beside) and _has_room(animal, beside):
					animal.goal = beside
					break
			animal.state = RUN
			animal.left = 4.0
			animal.velocity = Vector3.ZERO
		return
	take_off(animal, animal.group.goal if not animal.leaving else NOWHERE)
	if animal.state == FLY and animal.group.calm < FRIGHTENED:
		sounds.wings(wings, animal)


func take_off(animal: Animal, target: Vector3) -> void:
	animal.path = null
	if target != NOWHERE:
		var on_roof: bool = target.y > sense.shape.height_at(target.x, target.z) + 1.0
		var spot: Vector3 = target + Vector3(randf_range(-0.5, 0.5), 0, randf_range(-0.5, 0.5)) * (0.0 if on_roof else spread)
		if on_roof:
			spot = _free_seat(animal, target)
			if spot == Vector3.INF:
				# The ridge is full: down to the ground beside the house.
				on_roof = false
				spot = target
		if not on_roof:
			for i: int in 6:
				if _has_landing(animal, spot):
					break
				spot = target + Vector3(randf_range(-0.5, 0.5), 0, randf_range(-0.5, 0.5)) * spread
			spot.y = sense.shape.height_at(spot.x, spot.z)
		if on_roof or habitat.call(spot.x, spot.z, spot.y):
			animal.path = FlightPath.find(sense, animal.at, spot, flight_high * randf_range(0.8, 1.3))
			animal.home = spot
	if animal.path == null:
		var away: Vector3 = animal.at - sense.threat(animal.at) + Vector3(randf(), 0, randf())
		animal.path = FlightPath.into_the_sky(sense, animal.at, away)
		if animal.path == null:
			# Walls all around: it stays and tries again.
			animal.fright = randf_range(0.6, 1.4) if animal.leaving else -1.0
			return
		animal.leaving = true
	animal.state = FLY
	animal.velocity = Vector3.ZERO


## Nobody sits there or is on the way there.
func _has_landing(animal: Animal, spot: Vector3) -> bool:
	var room: float = length_of(animal) * elbow_room
	return animals.all(func(other: Animal) -> bool:
		var there: Vector3 = other.home if other.state == FLY else other.at
		return other == animal or Vector2(there.x - spot.x, there.z - spot.z).length() > room)


## The nearest place along the ridge that is not taken; INF = the ridge is full.
func _free_seat(animal: Animal, ridge: Vector3) -> Vector3:
	var step: float = length_of(animal) * elbow_room * 1.05
	var first: float = randf_range(-0.6, 0.6)
	for i: int in 2 * int(RIDGE_REACH / step) + 1:
		var aside: float = first + step * ceilf(i * 0.5) * (1.0 if i % 2 == 0 else -1.0)
		var seat: Vector3 = ridge + perches.along(ridge) * aside
		if absf(aside) <= RIDGE_REACH and _has_landing(animal, seat):
			return seat
	return Vector3.INF


func _fly(animal: Animal, delta: float) -> void:
	var path: FlightPath = animal.path
	var to_go: float = (1.0 - path.done) * path.length
	var speed: float = animal.velocity.length()
	# Slow start, and a slower last stretch before it lands.
	var wish: float = flight_pace if animal.leaving else minf(flight_pace, 1.3 + to_go * 1.5)
	speed = move_toward(speed, wish, flight_pace * 1.6 * delta)
	if not path.is_next_open(sense, speed * delta * 2.0 + 0.1):
		_turn_off(animal, delta)
		return
	animal.at = path.advance(speed * delta)
	var direction: Vector3 = path.direction()
	animal.velocity = direction * maxf(speed, 0.4)
	var before: float = animal.yaw
	animal.face(direction, 9.0, delta)
	animal.roll = animal.ease_to(animal.roll, clampf(angle_difference(before, animal.yaw) / maxf(delta, 0.001) * 0.25, -0.8, 0.8), 6.0, delta)
	var landing: float = smoothstep(1.8, 0.2, to_go) if not animal.leaving else 0.0
	# Off the ground: body steep, full beats, tail open; the same when it brakes.
	var gone_by: float = path.done * path.length
	var start: float = smoothstep(1.4, 0.0, gone_by)
	animal.pitch = animal.ease_to(animal.pitch, asin(clampf(direction.y, -1.0, 1.0)) * 0.7, 8.0, delta)
	animal.lean = animal.ease_to(animal.lean, maxf(landing * 0.95, start * 0.5), 12.0, delta)
	animal.sink = animal.ease_to(animal.sink, 0.0, 20.0, delta)
	animal.going = 0.0
	animal.thrust = 0.0
	var resting: bool = bounding and landing < 0.1 and start <= 0.0 and sin(animal.clock * 7.0) < -0.25
	# In the last moment the feet reach for the ground.
	var folded: float = 0.75 if resting else 0.30 * smoothstep(0.5, 0.1, to_go) * float(not animal.leaving)
	animal.fold = animal.ease_to(animal.fold, folded, 16.0, delta)
	var glides: bool = not bounding and direction.y < -0.02 and landing < 0.1
	var beat: float = 0.0 if resting else (flap * 0.12 if glides and sin(animal.clock * 1.9) < 0.4 else flap * (1.0 + 0.25 * maxf(landing, start)))
	animal.limb = animal.ease_to(animal.limb, beat, 11.0, delta)
	animal.nod = animal.ease_to(animal.nod, 0.0, 9.0, delta)
	animal.look = 0.0
	if path.done >= 1.0:
		if animal.leaving:
			animal.gone = true
			return
		var on_roof: bool = animal.at.y > sense.shape.height_at(animal.at.x, animal.at.z) + 1.0
		animal.state = PERCH if on_roof else LOOK
		animal.left = randf_range(18.0, 50.0) if on_roof else randf_range(0.6, 1.6)
		animal.path = null
		if not on_roof:
			animal.group.home = animal.home


## A wall that was not there at take-off: it beats on the spot and finds another way.
func _turn_off(animal: Animal, delta: float) -> void:
	animal.velocity = Vector3.ZERO
	animal.limb = animal.ease_to(animal.limb, flap, 11.0, delta)
	if randf() > delta * 6.0:
		return
	var other: FlightPath = FlightPath.into_the_sky(sense, animal.at, -animal.path.direction())
	if other != null:
		animal.path = other
		animal.leaving = true


func _leg(animal: Animal) -> float:
	return (measure(animal, &"hip_pivot", Vector2(0.05, 0.0)) as Vector2).x * animal.size


## Back to a quiet stand. lean: breast up, sink: legs bent, metres.
func _calm_down(animal: Animal, delta: float, lean: float = 0.0, sink: float = 0.0) -> void:
	animal.fold = animal.ease_to(animal.fold, 1.0, 14.0, delta)
	animal.limb = animal.ease_to(animal.limb, 0.0, 14.0, delta)
	if animal.state != WALK and animal.state != RUN:
		animal.going = animal.ease_to(animal.going, 0.0, 14.0, delta)
		animal.thrust = animal.ease_to(animal.thrust, 0.0, 10.0, delta)
	if animal.state == PERCH:
		animal.pitch = animal.ease_to(animal.pitch, 0.0, 9.0, delta)
		animal.roll = animal.ease_to(animal.roll, 0.0, 9.0, delta)
	elif animal.state != HOP:
		stand_on_ground(animal, 1.0 - exp(-9.0 * delta))
	animal.lean = animal.ease_to(animal.lean, lean - animal.pitch * 0.8, 11.0, delta)
	animal.sink = animal.ease_to(animal.sink, sink, 14.0, delta)


## The head moves in jerks, as birds do.
func _glance(animal: Animal) -> void:
	if fmod(animal.clock, 1.0) < 0.05 or randf() < 0.012:
		animal.look = randf_range(-1.1, 1.1)
	if sense.danger(animal.at, shyness * 1.9):
		var there: Vector3 = sense.person - animal.at
		animal.look = clampf(angle_difference(animal.yaw, atan2(-there.x, -there.z)), -1.4, 1.4)


func _look(animal: Animal, delta: float) -> void:
	_calm_down(animal, delta)
	_glance(animal)
	animal.nod = animal.ease_to(animal.nod, -0.08, 12.0, delta)
	animal.left -= delta
	if animal.left > 0.0:
		return
	if randf() < bathes:
		# The others often join in.
		for other: Animal in animal.group.members:
			if other == animal or (other.state == LOOK and randf() < 0.4 and other.at.distance_to(animal.at) < 2.0):
				other.state = BATHE
				other.left = randf_range(3.0, 7.0)
		return
	if randf() < peck_chance:
		animal.state = PECK
		animal.left = randf_range(0.7, 2.2)
		animal.look = 0.0
		return
	for i: int in 4:
		var next: Vector3 = sense.around(animal.at, step_length, roam * 0.5)
		if next.distance_to(animal.home) < roam and _has_room(animal, next) and habitat.call(next.x, next.z, next.y) and sense.is_open(animal.at + Vector3.UP * 0.12, next + Vector3.UP * 0.12) \
				and sense.is_open(animal.at + Vector3.UP * 0.22, next + Vector3.UP * 0.22):
			animal.goal = next
			animal.state = HOP if hops else WALK
			animal.left = 7.0
			animal.from = animal.at
			animal.steps = 0
			animal.look = 0.0
			animal.limb = 0.0
			animal.velocity = Vector3.ZERO
			return
	animal.left = look_time * randf()


## Down to the ground in a wink, two or three quick picks, up again.
func _peck(animal: Animal, delta: float) -> void:
	var reach: Vector3 = measure(animal, &"reach_down", Vector3(1.0, -0.6, 0.0))
	var pick: float = maxf(sin(animal.clock * 9.0 + animal.luck * 6.0), 0.0)
	_calm_down(animal, delta, reach.y * (0.86 + 0.14 * pick), minf(reach.z * animal.size, _leg(animal) * 0.45))
	animal.left -= delta
	animal.nod = animal.ease_to(animal.nod, reach.x * (0.72 + 0.28 * pick), 24.0, delta)
	if animal.left <= 0.0:
		animal.state = LOOK
		animal.left = look_time * randf_range(0.5, 1.8)


## Dust bath: down on the belly, wings whirring, a roll to either side.
func _bathe(animal: Animal, delta: float) -> void:
	var burst: float = smoothstep(-0.2, 0.3, sin(animal.clock * 3.4 + animal.luck * 6.0))
	_calm_down(animal, delta, -0.10, _leg(animal) * 0.62)
	animal.fold = 0.88 - 0.12 * burst * sin(animal.clock * 57.0)
	animal.roll += burst * 0.22 * sin(animal.clock * 21.0)
	animal.nod = 0.35 * burst * sin(animal.clock * 11.0)
	animal.look = 0.5 * sin(animal.clock * 4.3)
	animal.left -= delta
	if animal.left <= 0.0:
		animal.look = 0.0
		animal.state = LOOK
		animal.left = look_time


## A row of small jumps with short stops: crouch, push off, land softly.
func _hop(animal: Animal, delta: float) -> void:
	animal.nod = animal.ease_to(animal.nod, 0.0, 12.0, delta)
	var way: Vector3 = animal.goal - animal.from
	way.y = 0.0
	animal.velocity.x += delta / hop_time
	var share: float = clampf(animal.velocity.x, 0.0, 1.0)
	var flight: float = clampf((share - CROUCH) / (LANDING - CROUCH), 0.0, 1.0)
	if flight > 0.0:
		animal.face(way, 22.0, delta)
	var next: Vector3 = animal.from + way.normalized() * minf(step_length, way.length())
	if not _is_step_open(animal, next):
		animal.at = sense.on_ground(animal.at.x, animal.at.z)
		animal.state = LOOK
		animal.left = look_time * randf()
		return
	var spot: Vector3 = animal.from.lerp(next, flight)
	animal.at = sense.on_ground(spot.x, spot.z) + Vector3.UP * sin(flight * PI) * step_length * 0.30
	animal.phase = flight
	animal.going = 1.0 if flight > 0.0 and flight < 1.0 else 0.0
	var bend: float = sin(PI * minf(share / CROUCH, 1.0)) if share < CROUCH else sin(PI * clampf((share - LANDING) / (1.0 - LANDING), 0.0, 1.0)) * 0.8
	animal.fold = animal.ease_to(animal.fold, 1.0, 14.0, delta)
	animal.lean = animal.ease_to(animal.lean, 0.10 * cos(flight * PI) - animal.pitch * 0.8, 18.0, delta)
	animal.sink = _leg(animal) * 0.24 * bend
	if animal.velocity.x > 1.0 + animal.luck * 1.2 * float(animal.steps % 3 == 2):
		animal.velocity.x = 0.0
		animal.steps += 1
		animal.from = next
		if way.length() <= step_length * 1.05 or animal.steps > 14 or _is_blocked(animal, way):
			animal.state = LOOK
			animal.left = look_time * randf_range(0.4, 2.0)


func _walk(animal: Animal, delta: float) -> void:
	var running: bool = animal.state == RUN
	_calm_down(animal, delta, -0.12 if running else 0.0)
	var speed: float = walk_pace * ((8.0 if Surroundings.bang_near(animal.at) != Vector3.INF else 5.0) if running else 1.0)
	var way: Vector3 = animal.goal - animal.at
	way.y = 0.0
	animal.face(way, 9.0 if running else 4.0, delta)
	var facing: float = maxf(animal.ahead().dot(way.normalized()), 0.0)
	animal.going = move_toward(animal.going, 2.0 if running else 1.0, delta * 7.0)
	var metres: float = minf(speed * facing * minf(animal.going, 1.0) * delta, way.length())
	# Two on the same way: one lets the other go first.
	if not running and animals.any(func(other: Animal) -> bool: return other.state == WALK and other.luck > animal.luck and other.going > 0.2 and other.at.distance_to(animal.at) < length_of(animal) * 0.6):
		animal.state = PECK
		animal.left = 0.7
		return
	var next: Vector3 = animal.at + way.normalized() * metres
	next.y = sense.shape.height_at(next.x, next.z)
	if metres > 0.001 and not _is_step_open(animal, next):
		var other: Vector3 = _refuge(animal) if running and animal.left > 0.0 else NOWHERE
		if other != NOWHERE:
			# A cart, a fence: round it, not back to pecking.
			animal.goal = other
			return
		animal.state = LOOK
		animal.left = look_time * randf()
		return
	animal.at = next
	var stride_length: float = measure(animal, &"stride_run" if running else &"stride_walk", 0.15)
	animal.stride(metres, stride_length)
	if nods and not running:
		_keep_head_still(animal, stride_length * animal.size * 0.5, delta)
	else:
		animal.nod = animal.ease_to(animal.nod, 0.05, 6.0, delta)
		animal.thrust = 0.010 * animal.size * sin(animal.phase * TAU * 2.0)
	# The body rocks a little over the standing foot.
	animal.roll += 0.035 * sin(animal.phase * TAU) * animal.going
	if running:
		# Wings half open, as hens do.
		animal.fold = 0.80 + 0.12 * sin(animal.clock * 31.0)
	animal.left -= delta
	if way.length() < 0.04 or animal.left <= 0.0 or ((not running or way.length() < 1.2) and _is_blocked(animal, way)):
		animal.home = animal.at if running else animal.home
		animal.state = LOOK
		animal.left = look_time * randf_range(0.5, 2.0)
	elif not running and randf() < delta * 0.25:
		animal.state = LOOK
		animal.left = look_time


## Two steps per stride. The head rests from the moment a foot has left the
## ground and jumps ahead shortly before that foot comes down.
func _keep_head_still(animal: Animal, step: float, delta: float) -> void:
	var share: float = fposmod(animal.phase * 2.0 + 0.3, 1.0)
	var way: float = head_rests * step
	var at: float = way * 0.5 - share * step if share < head_rests else lerpf(-0.5, 0.5, smoothstep(0.0, 1.0, (share - head_rests) / (1.0 - head_rests))) * way
	animal.thrust = at * animal.going
	animal.nod = animal.ease_to(animal.nod, 0.06, 8.0, delta)


func _perch(animal: Animal, delta: float) -> void:
	_calm_down(animal, delta, 0.22 if sings else 0.08)
	_glance(animal)
	animal.nod = animal.ease_to(animal.nod, -0.28 if sings else 0.0, 8.0, delta)
	animal.left -= delta
	if animal.left <= 0.0:
		animal.left = 20.0
		var below: Vector3 = sense.around(animal.at, 5.0, 24.0)
		if _suits(below) and _has_landing(animal, below) and not sense.danger(below, shyness * 1.6):
			take_off_to_ground(animal, below)


func take_off_to_ground(animal: Animal, spot: Vector3) -> void:
	animal.path = FlightPath.find(sense, animal.at, spot, 1.5)
	if animal.path != null:
		animal.home = spot
		animal.state = FLY
		animal.velocity = Vector3.ZERO
