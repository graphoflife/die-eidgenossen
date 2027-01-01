class_name Cats
extends LifeKind
## Cats of the house: they sit on a doorstep or lie on a wall in the sun, wash,
## look at whoever comes, and stroll on when they have had enough.

enum {SIT, WASH, STROLL, LIE, JUMP}

@export var shyness: float = 1.9
@export var walk_pace: float = 0.55
@export var run_pace: float = 3.4
## Chance to begin on a wall, a bench or a stack of wood.
@export var climbs: float = 0.6
## Sitting: breast up, and hips lowered as a share of the height of the belly.
@export var sit_lean: float = 0.78
@export var sit_sink: float = 0.62


## Beside a wall, but not in the way: next to the front of a house.
func find_place() -> Vector3:
	var spots: Array[Vector3] = _doorsteps(sense.eye, furthest)
	if spots.is_empty():
		return NOWHERE
	var spot: Vector3 = spots.pick_random()
	return spot if spot.distance_to(sense.eye) > nearest and _is_free(spot) else NOWHERE


## The eaves may reach over a doorstep, but nothing may stand on it.
func _is_free(spot: Vector3) -> bool:
	return sense.is_open(spot + Vector3.UP * 1.4, spot + Vector3.UP * 0.12)


func _doorsteps(at: Vector3, reach: float) -> Array[Vector3]:
	var result: Array[Vector3] = []
	var town: bool = sense.shape.is_town()
	var hamlet: HamletPlan = sense.shape.hamlet
	var houses: Array = sense.shape.houses() if town else (hamlet.sites.values() if hamlet != null else [])
	for house: Dictionary in houses:
		var middle: Vector2 = house.at
		if Vector2(at.x, at.z).distance_to(middle) > reach:
			continue
		var facing: float = house.facing if town else deg_to_rad(house.facing)
		var size: Vector2 = house.size
		var out := Vector2(sin(facing), cos(facing))
		var spot: Vector2 = middle + out * (size.y * 0.5 + 0.75) + Vector2(out.y, -out.x) * size.x * 0.30
		if sense.shape.trodden_distance(spot.x, spot.y) < 1.0:
			result.append(sense.on_ground(spot.x, spot.y))
	return result


func settle(animal: Animal, _number: int) -> void:
	animal.fold = 1.0
	animal.left = randf_range(10.0, 40.0)
	if randf() < climbs:
		for i: int in 40:
			var ledge: Array = sense.ledge_near(animal.home, 7.0, 0.26, 0.3, 1.15)
			if not ledge.is_empty() and _way_down(ledge[0]) != NOWHERE:
				animal.at = ledge[0]
				animal.yaw = ledge[1]
				animal.state = LIE if randf() < 0.6 else SIT
				_pose(animal, 1.0)
				return
	# Its back to the wall.
	var nearest_wall: float = INF
	for i: int in 12:
		var angle: float = TAU * i / 12.0
		var probe: float = 0.0
		while probe < 3.0 and sense.is_open(animal.at + Vector3.UP * 0.3, animal.at + Vector3(sin(angle) * probe, 0.3, cos(angle) * probe)):
			probe += 0.4
		if probe < nearest_wall:
			nearest_wall = probe
			animal.yaw = angle
	_pose(animal, 1.0)


func _belly(animal: Animal) -> float:
	return (measure(animal, &"belly", 0.14) as float) * animal.size


func _is_up(animal: Animal) -> bool:
	return animal.at.y > sense.shape.height_at(animal.at.x, animal.at.z) + 0.2


## Eases into the pose of its state.
func _pose(animal: Animal, share: float) -> void:
	var sits: bool = animal.state == SIT or animal.state == WASH
	animal.lean = lerpf(animal.lean, sit_lean if sits else 0.0, share)
	animal.sink = lerpf(animal.sink, _belly(animal) * (sit_sink if sits else (1.0 if animal.state == LIE else 0.0)), share)
	if _is_up(animal):
		animal.pitch = lerpf(animal.pitch, 0.0, share)
		animal.roll = lerpf(animal.roll, 0.0, share)
	elif animal.state != JUMP:
		stand_on_ground(animal, share)


func act(animal: Animal, delta: float) -> void:
	animal.left -= delta
	var close: bool = sense.danger(animal.at, 7.0)
	if (animal.state != STROLL or animal.going < 1.0) and animal.state != JUMP and (sense.danger(animal.at, shyness) or (close and sense.person_speed > 3.6)):
		_go(animal)
	var bang: Vector3 = Surroundings.bang_near(animal.at)
	if animal.state == STROLL and bang != Vector3.INF and (animal.goal - animal.at).dot(bang - animal.at) > 0.0:
		# On its way there already: turn round.
		_bolt(animal, bang)
	_pose(animal, 1.0 - exp(-4.5 * delta))
	if animal.state != STROLL and animal.state != WASH:
		animal.going = move_toward(animal.going, 0.0, delta * 3.0)
	match animal.state:
		SIT, LIE:
			animal.nod = animal.ease_to(animal.nod, 0.30 if animal.state == LIE and not close and sin(animal.clock * 0.2) > 0.0 else 0.0, 2.0, delta)
			var there: Vector3 = sense.person - animal.at
			if close:
				animal.look = clampf(angle_difference(animal.yaw, atan2(-there.x, -there.z)), -1.3, 1.3)
			elif randf() < delta * 0.35:
				animal.look = randf_range(-1.0, 1.0)
			if animal.left <= 0.0:
				if randf() < 0.6 and not animal.leaving:
					animal.state = WASH if animal.state == SIT else (SIT if randf() < 0.4 else LIE)
					animal.left = randf_range(5.0, 11.0) if animal.state == WASH else randf_range(15.0, 40.0)
				else:
					_go(animal)
		WASH:
			# Licks the lifted paw, then wipes it over ear and cheek.
			var wipes: bool = sin(animal.clock * 1.1) > 0.35
			animal.going = move_toward(animal.going, -1.0, delta * 2.2)
			animal.look = 0.22 if wipes else 0.10
			animal.nod = animal.ease_to(animal.nod, 0.62 + (0.16 * sin(animal.clock * 6.0) if wipes else 0.07 * sin(animal.clock * 15.0)), 9.0, delta)
			if animal.left <= 0.0 or close:
				animal.state = SIT
				animal.left = randf_range(6.0, 25.0)
		STROLL:
			_stroll(animal, delta)
		JUMP:
			_jump(animal, delta)
	animal.turn = animal.ease_to(animal.turn, animal.look, 4.0, delta)


## Free ground beside a wall it lies on.
func _way_down(from: Vector3) -> Vector3:
	for i: int in 8:
		var spot: Vector3 = from + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 8.0 + 0.3) * 1.0
		spot = sense.on_ground(spot.x, spot.z)
		var above := Vector3(spot.x, from.y, spot.z)
		if sense.is_open(from + Vector3.UP * 0.25, above + Vector3.UP * 0.25) and sense.is_open(above + Vector3.UP * 0.25, spot + Vector3.UP * 0.1) and not sense.shape.is_wet(spot.x, spot.z, 0.2):
			return spot
	return NOWHERE


## Away from a bang: to a doorstep behind its back, else simply where the way is free.
func _bolt(animal: Animal, bang: Vector3) -> void:
	var away: Vector3 = ((animal.at - bang) * Vector3(1, 0, 1)).normalized()
	var spots: Array[Vector3] = _doorsteps(animal.at, 26.0).filter(func(spot: Vector3) -> bool: return (spot - animal.at).normalized().dot(away) > 0.2)
	for i: int in 16:
		var way: Vector3 = away.rotated(Vector3.UP, ceilf(i * 0.5) * 0.2 * (1.0 if i % 2 == 0 else -1.0)) * (7.0 if i < 8 else 3.5)
		spots.append(sense.on_ground(animal.at.x + way.x, animal.at.z + way.z))
	for spot: Vector3 in spots:
		if spot.distance_to(animal.at) > 3.0 and sense.is_inside_land(spot.x, spot.z) and sense.water_depth(spot.x, spot.z) <= 0.0 and sense.is_way_open(animal.at, spot, 0.12, 0.10, 0.28):
			animal.goal = spot
			animal.state = STROLL
			animal.left = 60.0
			animal.going = maxf(animal.going, 1.0)
			return


## Down from the wall, or to another doorstep with a free way.
func _go(animal: Animal) -> void:
	animal.look = 0.0
	if _is_up(animal):
		var below: Vector3 = _way_down(animal.at)
		if below != NOWHERE:
			animal.from = animal.at
			animal.goal = below
			animal.velocity = Vector3.ZERO
			animal.state = JUMP
		else:
			animal.left = 5.0
		return
	animal.left = randf_range(6.0, 15.0)
	var bang: Vector3 = Surroundings.bang_near(animal.at)
	if bang != Vector3.INF:
		_bolt(animal, bang)
		return
	var spots: Array[Vector3] = _doorsteps(animal.at, 26.0)
	spots.shuffle()
	for spot: Vector3 in spots:
		if spot.distance_to(animal.at) > 3.0 and sense.is_way_open(animal.at, spot, 0.12, 0.10, 0.28) and not sense.danger(spot, 3.0):
			animal.goal = spot
			animal.state = STROLL
			animal.left = 60.0
			return


## Out and down in a bow; front paws first.
func _jump(animal: Animal, delta: float) -> void:
	var way: Vector3 = animal.goal - animal.from
	animal.face(way, 9.0, delta)
	if animal.ahead().dot(Vector3(way.x, 0, way.z).normalized()) < 0.7 and animal.velocity.x <= 0.0:
		return
	animal.velocity.x = minf(animal.velocity.x + delta / 0.42, 1.0)
	var share: float = animal.velocity.x
	var level: float = smoothstep(0.0, 0.55, share)
	animal.at = Vector3(lerpf(animal.from.x, animal.goal.x, level), lerpf(animal.from.y, animal.goal.y, share * share) + 0.10 * sin(PI * minf(share * 1.6, 1.0)), lerpf(animal.from.z, animal.goal.z, level))
	animal.pitch = -0.55 * sin(PI * share)
	if share >= 1.0:
		animal.state = SIT
		animal.sink = _belly(animal) * 0.5
		animal.left = 0.2
		if sense.danger(animal.at, 5.0):
			_go(animal)


func _stroll(animal: Animal, delta: float) -> void:
	var way: Vector3 = animal.goal - animal.at
	way.y = 0.0
	animal.nod = animal.ease_to(animal.nod, 0.10, 5.0, delta)
	animal.face(way, 2.8, delta)
	if way.length() < 0.1 or animal.left <= 0.0:
		animal.state = SIT
		animal.left = randf_range(15.0, 50.0)
		return
	var hurried: bool = sense.danger(animal.at, 5.0)
	animal.going = move_toward(animal.going, 2.0 if hurried else 1.0, delta * 2.5)
	var up: float = 1.0 - clampf(animal.sink / maxf(_belly(animal) * 0.5, 0.01), 0.0, 1.0)
	var speed: float = lerpf(walk_pace * minf(animal.going, 1.0), run_pace, clampf(animal.going - 1.0, 0.0, 1.0)) * up * maxf(animal.ahead().dot(way.normalized()), 0.0)
	var metres: float = minf(speed * delta, way.length())
	animal.at += way.normalized() * metres
	animal.stride(metres, lerpf(measure(animal, &"stride_walk", 0.36), measure(animal, &"stride_run", 0.85), clampf(animal.going - 1.0, 0.0, 1.0)))
	# Low and supple: the back swings over the shoulders.
	animal.sink = maxf(animal.sink, _belly(animal) * 0.05 * (1.0 + cos(animal.phase * TAU * 2.0)))
	animal.roll += 0.03 * sin(animal.phase * TAU)
