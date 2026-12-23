class_name Frogs
extends LifeKind
## Common frogs on the edge of still water. They sit, call softly, and jump
## in when somebody comes near.

enum {SIT, JUMP, DIVE}

@export var shyness: float = 3.0
@export var call_pause: float = 12.0

var _next_call: float = randf() * 6.0


func live(delta: float) -> void:
	super(delta)
	_next_call -= delta
	if _next_call <= 0.0 and not animals.is_empty():
		_next_call = call_pause * randf_range(0.4, 1.7)
		sounds.say(&"frog", 3, animals.pick_random().at, -12.0)


## Damp ground right beside the water.
func find_place() -> Vector3:
	var place: Vector3 = somewhere()
	return place if _is_edge(place) else NOWHERE


func _is_edge(place: Vector3) -> bool:
	return sense.still_water(place.x, place.z) and sense.water_depth(place.x, place.z) < 0.02 \
			and sense.shape.building_distance(place.x, place.z) > 1.0 and _to_water(place) != NOWHERE and sense.is_outside(place)


## Nearest spot deep enough to vanish in.
func _to_water(from: Vector3) -> Vector3:
	for ring: int in range(1, 4):
		for i: int in 8:
			var angle: float = TAU * i / 8.0
			var spot: Vector3 = sense.on_ground(from.x + cos(angle) * ring * 0.5, from.z + sin(angle) * ring * 0.5)
			if sense.water_depth(spot.x, spot.z) > 0.07:
				return spot
	return NOWHERE


func settle(animal: Animal, _number: int) -> void:
	for i: int in 12:
		var beside: Vector3 = sense.around(animal.home, 0.0, 2.2)
		if _is_edge(beside):
			animal.at = beside
			break
	animal.goal = _to_water(animal.at)
	var out: Vector3 = animal.goal - animal.at
	animal.yaw = atan2(-out.x, -out.z) + randf_range(-0.8, 0.8)
	animal.left = randf_range(6.0, 25.0)


func act(animal: Animal, delta: float) -> void:
	match animal.state:
		SIT:
			# Breathing throat: the whole small body swells a little.
			animal.fold = animal.ease_to(animal.fold, 1.0, 14.0, delta)
			stand_on_ground(animal, 1.0 - exp(-8.0 * delta))
			animal.left -= delta
			if sense.danger(animal.at, shyness) or (animal.left <= 0.0 and animal.leaving):
				_jump(animal, animal.goal, 0.0)
			elif animal.left <= 0.0:
				# A small hop along the shore.
				animal.left = randf_range(8.0, 30.0)
				var beside: Vector3 = sense.around(animal.at, 0.15, 0.4)
				if _is_edge(beside):
					_jump(animal, beside, 1.0)
		JUMP:
			_fly(animal, delta)
		DIVE:
			var next: Vector3 = animal.at + animal.velocity * delta
			animal.velocity *= exp(-1.2 * delta)
			animal.at = Vector3(next.x, maxf(next.y, sense.shape.height_at(next.x, next.z) + 0.02), next.z)
			# Kicks away under water.
			animal.fold = 0.5 + 0.5 * sin(animal.left * 11.0)
			animal.left -= delta
			animal.shown -= delta * 1.1
			animal.gone = animal.shown <= 0.0 or animal.left <= 0.0


## velocity.x is the share of the jump that is done, y says if it is a small hop.
func _jump(animal: Animal, target: Vector3, small: float) -> void:
	animal.from = animal.at
	animal.goal = target
	animal.velocity = Vector3(0, small, 0)
	animal.state = JUMP
	var way: Vector3 = target - animal.at
	animal.yaw = atan2(-way.x, -way.z)


func _fly(animal: Animal, delta: float) -> void:
	var way: Vector3 = animal.goal - animal.from
	var long: float = Vector2(way.x, way.z).length()
	animal.velocity.x += delta / (0.20 + 0.18 * long)
	var share: float = minf(animal.velocity.x, 1.0)
	var end: Vector3 = animal.goal
	var in_water: bool = animal.velocity.y < 0.5
	if in_water:
		end.y = sense.water_level(end.x, end.z)
	animal.at = animal.from.lerp(end, share) + Vector3.UP * sin(share * PI) * (0.08 + 0.22 * long)
	animal.at.y = maxf(animal.at.y, sense.shape.height_at(animal.at.x, animal.at.z))
	animal.pitch = cos(share * PI) * 0.8
	animal.roll = 0.0
	# The hind legs stretch, then come forwards again for the landing.
	animal.fold = clampf(maxf(1.0 - share * 7.0, (share - 0.6) * 2.5 if not in_water else 0.0), 0.0, 1.0)
	if share < 1.0:
		return
	if in_water:
		marks.ring(end, 0.6, 0.9, 2.2)
		sounds.say(&"plop", 3, end, -9.0)
		animal.state = DIVE
		animal.left = 1.2
		animal.pitch = -0.5
		animal.velocity = way.normalized() * 0.8 + Vector3.DOWN * 0.35
	else:
		animal.state = SIT
		animal.goal = _to_water(animal.at)
		if animal.goal == NOWHERE:
			animal.goal = animal.from
