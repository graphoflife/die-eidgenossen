class_name Hoverers
extends LifeKind
## The kestrel: stands in the air against the wind with quick wings and an open
## tail, looks down, slides on, and drops now and then into the grass.

enum {HOVER, SLIDE, DROP}

@export var pace: float = 7.5
@export var high_min: float = 9.0
@export var high_max: float = 18.0
@export var hover_time := Vector2(5.0, 14.0)
@export var slide := Vector2(14.0, 38.0)
@export var drops: float = 0.2
@export var least_clearance: float = 5.0


func find_place() -> Vector3:
	var place: Vector3 = somewhere()
	return place if _is_open_land(place) else NOWHERE


func _is_open_land(place: Vector3) -> bool:
	return sense.is_inside_land(place.x, place.z) and sense.shape.forest_at(place.x, place.z, place.y) < 0.15 and sense.shape.building_distance(place.x, place.z) > 12.0 and sense.water_depth(place.x, place.z) <= 0.0


func settle(animal: Animal, _number: int) -> void:
	animal.at = animal.home + Vector3.UP * randf_range(high_min, high_max)
	animal.goal = animal.at
	animal.fold = 0.0
	animal.state = HOVER
	animal.left = randf_range(hover_time.x, hover_time.y)


## It never comes from the ground: when its place in the air can be seen, not now.
func may_begin_here(_animal: Animal) -> bool:
	return false


func act(animal: Animal, delta: float) -> void:
	animal.left -= delta
	if animal.leaving and animal.state == HOVER:
		animal.left = 0.0
	var against_wind := Vector3(-Weather.wind.x, 0, -Weather.wind.y)
	match animal.state:
		HOVER:
			animal.velocity = animal.velocity.lerp(Vector3.ZERO, 1.0 - exp(-2.5 * delta))
			animal.at += animal.velocity * delta + Vector3(sin(animal.clock * 1.7), 0.6 * sin(animal.clock * 2.3), cos(animal.clock * 1.3)) * 0.12 * delta
			animal.at.y = maxf(animal.at.y, sense.shape.height_at(animal.at.x, animal.at.z) + 0.8)
			animal.face(against_wind, 2.5, delta)
			animal.limb = animal.ease_to(animal.limb, 0.55, 6.0, delta)
			animal.lean = animal.ease_to(animal.lean, 0.45, 4.0, delta)
			animal.nod = animal.ease_to(animal.nod, 0.9, 3.0, delta)
			animal.pitch = animal.ease_to(animal.pitch, 0.0, 4.0, delta)
			animal.roll = animal.ease_to(animal.roll, 0.06 * sin(animal.clock * 1.9), 4.0, delta)
			if animal.left <= 0.0:
				_go_on(animal)
		SLIDE:
			_glide(animal, pace, delta)
			if animal.at.distance_to(animal.goal) < 1.5 or animal.left <= 0.0:
				animal.state = HOVER
				animal.left = randf_range(hover_time.x, hover_time.y)
		DROP:
			# Down to the tips of the grass, and up again.
			_glide(animal, pace * 1.3, delta)
			if animal.at.distance_to(animal.goal) < 1.2 or animal.left <= 0.0:
				_go_on(animal)
	animal.gone = animal.gone or (animal.leaving and (sense.hidden(animal.at, 1.0) or animal.at.distance_to(sense.eye) > unseen_from))


func _go_on(animal: Animal) -> void:
	animal.state = SLIDE
	animal.left = 9.0
	var here: Vector3 = sense.on_ground(animal.at.x, animal.at.z)
	if not animal.leaving and animal.at.y - here.y > high_min * 0.7 and randf() < drops and _is_open_land(here):
		animal.goal = here + animal.ahead() * 4.0
		animal.goal.y = sense.shape.height_at(animal.goal.x, animal.goal.z) + 1.3
		animal.state = DROP
		animal.left = 5.0
		return
	for i: int in 8:
		var next: Vector3 = sense.around(animal.at, slide.x, slide.y)
		if animal.leaving or (_is_open_land(next) and next.distance_to(sense.eye) < furthest * 1.5 and fits_height(next)):
			next.y += randf_range(high_min, high_max)
			if sense.is_open(animal.at, next):
				animal.goal = next
				return
	animal.goal = animal.at + Vector3.UP * 3.0


func _glide(animal: Animal, speed: float, delta: float) -> void:
	var there: Vector3 = animal.goal - animal.at
	animal.velocity = animal.velocity.lerp(there.normalized() * speed * clampf(there.length() / 5.0, 0.35, 1.0), 1.0 - exp(-2.2 * delta))
	var next: Vector3 = animal.at + animal.velocity * delta
	var least: float = 1.0 if animal.state == DROP or animal.velocity.y > 0.0 else least_clearance
	next.y = maxf(next.y, minf(sense.shape.height_at(next.x, next.z) + least, animal.at.y + 5.0 * delta))
	# On a steep slope the ground comes up faster than that.
	next.y = maxf(next.y, sense.shape.height_at(next.x, next.z) + 0.8)
	if sense.is_open(animal.at + Vector3.UP * 0.2, next + animal.velocity.normalized() * 0.6 + Vector3.UP * 0.2):
		animal.at = next
	else:
		animal.velocity = Vector3.UP * 2.0
		animal.goal = animal.at + Vector3.UP * 4.0
	var before: float = animal.yaw
	animal.face(animal.velocity, 3.5, delta)
	animal.roll = animal.ease_to(animal.roll, clampf(angle_difference(before, animal.yaw) / maxf(delta, 0.001) * 0.4, -0.7, 0.7), 5.0, delta)
	animal.pitch = animal.ease_to(animal.pitch, clampf(animal.velocity.y / speed, -1.0, 0.6) * 0.9, 5.0, delta)
	animal.lean = animal.ease_to(animal.lean, 0.0, 5.0, delta)
	animal.nod = animal.ease_to(animal.nod, 0.2, 5.0, delta)
	animal.limb = animal.ease_to(animal.limb, 0.5 if animal.velocity.y > 0.4 else 0.06, 5.0, delta)
