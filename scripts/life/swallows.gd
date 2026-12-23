class_name Swallows
extends LifeKind
## Swallows hunting insects low over water and meadow: fast, always turning,
## a few quick beats and a short glide.

@export var pace: float = 8.5
@export var turn_speed: float = 2.6
@export var hunting_radius: float = 32.0
## Share of the way close over grass or water; the rest is higher up.
@export var low_share: float = 0.55
@export var highest: float = 7.0
## 0 = sails between the beats, 1 = beats all the time, like bats.
@export var restless: float = 0.0
## Hunts between houses and trees, too.
@export var near_houses: bool = false
## Distance kept to posts, trail marks and wayside crosses, metres. A step cuts
## its corners by less than this.
@export var clearance: float = 0.3
@export var voice: StringName = &"swallow"

var _next_call: float = randf() * 5.0


func live(delta: float) -> void:
	super(delta)
	_next_call -= delta
	if _next_call <= 0.0 and not animals.is_empty():
		_next_call = randf_range(3.5, 11.0)
		say(voice, 3, animals.pick_random().at, -11.0)


## Over open water or a wide meadow.
func find_place() -> Vector3:
	var place: Vector3 = somewhere()
	if not _is_open_country(place):
		return NOWHERE
	var over_water: bool = sense.water_depth(place.x, place.z) > 0.2
	return place + Vector3.UP * randf_range(3.0, 7.0) if over_water or near_houses or randf() < 0.12 else NOWHERE


func _is_open_country(place: Vector3) -> bool:
	if near_houses:
		return sense.is_inside_land(place.x, place.z) and sense.shape.building_distance(place.x, place.z) > 3.0
	return sense.is_inside_land(place.x, place.z) and sense.shape.building_distance(place.x, place.z) > 9.0 and sense.shape.forest_at(place.x, place.z, place.y) < 0.15


func settle(animal: Animal, _number: int) -> void:
	animal.at += Vector3(randf_range(-4, 4), randf_range(0, 3), randf_range(-4, 4))
	animal.at.y = maxf(animal.at.y, _floor_at(animal.at) + 1.5)
	animal.before = animal.at
	animal.fold = 0.0
	animal.velocity = animal.ahead() * pace
	_choose(animal)


func _floor_at(at: Vector3) -> float:
	return maxf(sense.shape.height_at(at.x, at.z), sense.water_level(at.x, at.z))


func _choose(animal: Animal) -> void:
	animal.left = randf_range(1.2, 3.2) * lerpf(1.0, 0.35, restless)
	for i: int in 6:
		var goal: Vector3 = sense.around(animal.home, 4.0, hunting_radius)
		if _is_open_country(goal):
			goal.y = _floor_at(goal) + (randf_range(0.35, 0.8) if randf() < low_share else randf_range(2.0, highest))
			animal.goal = goal
			return
	animal.goal = animal.home


func act(animal: Animal, delta: float) -> void:
	animal.left -= delta
	if animal.leaving:
		animal.goal = animal.at + animal.ahead() * 40.0 + Vector3.UP * 14.0
	elif animal.left <= 0.0 or animal.at.distance_to(animal.goal) < 2.5:
		_choose(animal)
	var here: Vector3 = animal.velocity.normalized()
	# Look ahead for bridges, trunks and walls.
	animal.from.x -= delta
	if animal.from.x <= 0.0:
		animal.from.x = 0.12
		if not _is_free(animal.at, animal.at + here * 7.0):
			animal.goal = animal.at + here.rotated(Vector3.UP, 1.9 if animal.luck > 0.5 else -1.9) * 9.0 + Vector3.UP * 7.0
			animal.left = 0.9
	var wish: Vector3 = (animal.goal - animal.at).normalized()
	var angle: float = here.angle_to(wish)
	if angle > 0.001:
		here = here.slerp(wish, minf(turn_speed * delta / angle, 1.0)).normalized() if angle < 3.0 else here.rotated(Vector3.UP, turn_speed * delta)
	var free: Vector3 = _free_way(animal.at, here, delta)
	# Hemmed in on all sides: only the single ray counts now, straight up or not at all.
	if free == Vector3.ZERO:
		free = Vector3.UP if sense.is_open(animal.at, animal.at + Vector3.UP * (pace * delta + 0.7)) else here * 0.001
	here = free
	animal.velocity = here * pace * (1.0 - 0.25 * here.y)
	var next: Vector3 = animal.at + animal.velocity * delta
	var lowest: float = maxf(_floor_at(next), _floor_at(next + here * 1.5)) + 0.22
	if next.y < lowest:
		next.y = lerpf(next.y, lowest, 1.0 - exp(-14.0 * delta))
		next.y = maxf(next.y, maxf(lowest - 0.12, _floor_at(next) + 0.12))
		# Now and then it takes a sip in flight.
		if animal.luck > 0.6 and sense.water_depth(next.x, next.z) > 0.3 and randf() < delta * 1.5:
			marks.ring(Vector3(next.x, sense.water_level(next.x, next.z), next.z), 0.4, 0.7, 1.6)
	# The last word: lifted over the ground, or cutting the corner of its last
	# two steps, it may still meet something.
	var up: Vector3 = Vector3.UP * 0.2
	if not sense.is_open(animal.at + up, next + up) or not sense.is_open(animal.before + up, next + up):
		next = animal.at
		animal.velocity = -animal.velocity
	animal.before = animal.at
	animal.at = next
	var before: float = animal.yaw
	animal.yaw = atan2(-here.x, -here.z)
	animal.roll = animal.ease_to(animal.roll, clampf(angle_difference(before, animal.yaw) / maxf(delta, 0.001) * 0.42, -1.15, 1.15), 8.0, delta)
	animal.pitch = asin(clampf(here.y, -1.0, 1.0)) * 0.8
	var beats: bool = here.y > 0.12 or sin(animal.clock * 2.7 + animal.luck * 9.0) > 0.1 or restless > 0.5
	animal.limb = animal.ease_to(animal.limb, 0.75 if beats else 0.03, 12.0, delta)
	animal.fold = animal.ease_to(animal.fold, 0.0 if beats else 0.22, 9.0, delta)


## Last moment: swerves when something is right in front of it.
func _free_way(at: Vector3, here: Vector3, delta: float) -> Vector3:
	var reach: float = pace * delta * 1.3 + 0.7
	for way: Vector3 in [here, (here + Vector3.UP * 1.5).normalized(), here.rotated(Vector3.UP, 1.3), here.rotated(Vector3.UP, -1.3), -here]:
		if _is_free(at, at + way * reach):
			return way
	return Vector3.ZERO


## Room for the body, and beside it for thin things a single ray would miss.
func _is_free(at: Vector3, next: Vector3) -> bool:
	return sense.is_open(at + Vector3.UP * 0.2, next + Vector3.UP * 0.2) and sense.is_way_open(at, next, clearance, 0.2, 0.2)
