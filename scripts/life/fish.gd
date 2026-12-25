class_name Fish
extends LifeKind
## Fish in clear shallows: trout that hold their place in the current or
## stand in the lake, and shoals of minnows. They dart away from wading legs,
## rise for insects, and now and then a trout leaps.

enum {HOLD, DART, RISE, LEAP}

@export var shoal: bool = false
@export var pace: float = 0.25
@export var shyness: float = 3.2
@export var depth_min: float = 0.35
@export var depth_max: float = 1.3
## Seconds between two rises of one fish.
@export var rise_pause: float = 16.0
@export var leap_chance: float = 0.12


func find_place() -> Vector3:
	var place: Vector3 = somewhere()
	var depth: float = sense.water_depth(place.x, place.z)
	if not sense.is_inside_land(place.x, place.z) or depth < depth_min or depth > depth_max:
		return NOWHERE
	return Vector3(place.x, _swim_height(place, 0.45), place.z)


## share: 0 = on the bed, 1 = at the surface.
func _swim_height(at: Vector3, share: float) -> float:
	var bed: float = sense.shape.height_at(at.x, at.z)
	var surface: float = sense.water_level(at.x, at.z)
	return lerpf(bed + 0.05, maxf(surface - 0.07, bed + 0.05), share)


func settle(animal: Animal, _number: int) -> void:
	animal.goal = animal.at
	animal.from = Vector3(randf_range(-0.5, 0.5), randf_range(-0.2, 0.25), randf_range(-0.5, 0.5)) * (1.0 if shoal else 1.6)
	animal.at = _in_water(animal.at + animal.from, animal.at)
	animal.at.y = maxf(animal.at.y, _swim_height(animal.at, 0.0))
	animal.left = randf_range(2.0, rise_pause)
	animal.fold = 1.0
	animal.yaw = _upstream(animal.at)


func _in_water(wish: Vector3, otherwise: Vector3) -> Vector3:
	return wish if sense.water_depth(wish.x, wish.z) > 0.16 else otherwise


## Fish look into the current. Lake fish look anywhere.
func _upstream(at: Vector3) -> float:
	if sense.still_water(at.x, at.z):
		return randf() * TAU
	var current: Vector2 = sense.shape.current_at(at.x, at.z)
	return atan2(current.x, current.y)


func lead(group: LifeGroup, delta: float) -> void:
	group.left -= delta
	if group.left > 0.0:
		return
	group.left = randf_range(3.0, 9.0) if shoal else randf_range(6.0, 16.0)
	for i: int in 6:
		var next: Vector3 = sense.around(group.goal, 0.6, 3.0)
		var depth: float = sense.water_depth(next.x, next.z)
		if next.distance_to(group.home) < 9.0 and depth > depth_min * 0.8 and depth < depth_max * 1.4:
			group.goal = Vector3(next.x, _swim_height(next, randf_range(0.3, 0.7)), next.z)
			return


func act(animal: Animal, delta: float) -> void:
	var group: LifeGroup = animal.group
	if animal.leaving:
		# Down to the bed and out of sight.
		animal.gone = sense.hidden(animal.at) or animal.shown <= 0.0
		animal.shown -= delta * 0.9
	if animal.state == LEAP:
		_leap(animal, delta)
		return
	if group.calm > 1.2 and sense.danger(animal.at, shyness):
		_scatter(animal)
	var goal: Vector3 = group.goal + animal.from + Vector3(sin(animal.clock * 0.6), 0.0, cos(animal.clock * 0.47)) * 0.12
	var hurry: float = exp(-group.calm * 1.6)
	animal.left -= delta
	if animal.left < 0.0 and not shoal and group.calm > 8.0:
		_rise(animal, goal)
	if animal.state == RISE:
		goal = animal.goal
	var way: Vector3 = goal - animal.at
	var flat := Vector3(way.x, 0, way.z)
	var speed: float = clampf(flat.length() * 1.2, 0.0, 1.0) * pace * (1.0 + hurry * 11.0)
	animal.velocity = animal.velocity.lerp(flat.normalized() * speed, 1.0 - exp(-(3.0 + hurry * 9.0) * delta))
	animal.velocity.y = 0.0
	animal.limb = animal.ease_to(animal.limb, clampf(animal.velocity.length() / pace * 0.4, 0.0, 1.0), 6.0, delta)
	if animal.velocity.length() > 0.05:
		animal.face(animal.velocity, 3.0 + hurry * 14.0, delta)
	elif not sense.still_water(animal.at.x, animal.at.z):
		animal.yaw = rotate_toward(animal.yaw, _upstream(animal.at) + 0.12 * sin(animal.clock * 1.1), 1.2 * delta)
	animal.at = _in_water(animal.at + animal.velocity * delta, animal.at)
	var share: float = 0.98 if animal.state == RISE else 0.38 + 0.3 * animal.from.y - hurry * 0.25
	animal.at.y = animal.ease_to(animal.at.y, _swim_height(animal.at, share), 2.2, delta)
	animal.at.y = maxf(animal.at.y, _swim_height(animal.at, 0.0))
	animal.pitch = animal.ease_to(animal.pitch, 0.45 if animal.state == RISE else 0.0, 4.0, delta)
	if animal.state == RISE and animal.at.y > _swim_height(animal.at, 0.9):
		_break_surface(animal)


func _scatter(animal: Animal) -> void:
	var group: LifeGroup = animal.group
	group.calm = 0.0
	group.left = 5.0
	var away: Vector3 = animal.at - sense.threat(animal.at)
	away.y = 0.0
	for i: int in 10:
		var next: Vector3 = animal.at + away.normalized().rotated(Vector3.UP, randf_range(-1.4, 1.4)) * randf_range(2.5, 5.5)
		if sense.water_depth(next.x, next.z) > depth_min:
			group.goal = Vector3(next.x, _swim_height(next, 0.3), next.z)
			group.home = group.goal
			return


func _rise(animal: Animal, goal: Vector3) -> void:
	animal.left = rise_pause * randf_range(0.6, 1.6)
	animal.state = RISE
	animal.goal = goal


func _break_surface(animal: Animal) -> void:
	var surface := Vector3(animal.at.x, sense.water_level(animal.at.x, animal.at.z), animal.at.z)
	animal.state = HOLD
	if sense.water_depth(animal.at.x, animal.at.z) > 0.55 and randf() < leap_chance:
		animal.state = LEAP
		animal.from.y = 0.0
		animal.velocity = animal.ahead() * 1.1 + Vector3.UP * randf_range(2.6, 3.4)
		animal.goal = surface
		sounds.say(&"plop", 3, surface, -4.0)
		marks.ring(surface, 1.0, 1.0)
		return
	marks.ring(surface, randf_range(0.55, 0.9), 0.85)
	sounds.say(&"plop", 3, surface, -13.0)


## Out of the water and back in a short bow.
func _leap(animal: Animal, delta: float) -> void:
	animal.velocity.y -= 9.8 * delta
	var next: Vector3 = animal.at + animal.velocity * delta
	if sense.water_depth(next.x, next.z) < 0.3:
		next = Vector3(animal.at.x, next.y, animal.at.z)
	animal.at = next
	animal.pitch = atan2(animal.velocity.y, 1.6)
	animal.roll = 0.5 * sin(animal.clock * 9.0)
	if animal.velocity.y < 0.0 and animal.at.y < animal.goal.y - 0.05:
		animal.roll = 0.0
		animal.state = HOLD
		animal.group.goal = Vector3(animal.at.x, _swim_height(animal.at, 0.3), animal.at.z)
		var surface := Vector3(animal.at.x, animal.goal.y, animal.at.z)
		marks.ring(surface, 1.4, 1.0)
		sounds.say(&"plop", 3, surface, -2.0)
