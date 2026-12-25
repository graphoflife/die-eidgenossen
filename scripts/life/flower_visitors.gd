class_name FlowerVisitors
extends LifeKind
## Butterflies and bumblebees: from flower to flower, a rest, and on again.

enum {FLY, SIT, FLEE}

@export_group("Flight")
@export var pace: float = 1.5
## How restless the way is: up and down, left and right.
@export var flutter: float = 1.0
@export var beat: float = 1.0
@export var sit_min: float = 3.0
@export var sit_max: float = 11.0
## 0 = does not care about people.
@export var shyness: float = 1.7
## Butterflies open and close their wings while they sit.
@export var opens_wings: bool = true
@export var humming: bool = false

var flowers: FlowerSpots


## One hears only the nearest bee, and only close by.
func live(delta: float) -> void:
	super(delta)
	if not humming:
		return
	var best: Animal = null
	for animal: Animal in animals:
		if animal.state != SIT and (best == null or animal.at.distance_squared_to(sense.eye) < best.at.distance_squared_to(sense.eye)):
			best = animal
	if best != null and best.at.distance_to(sense.eye) < sounds.hum_reach:
		sounds.hum(best.at, 1.0)


func find_place() -> Vector3:
	var place: Vector3 = _next_goal(somewhere(), 3.5)
	return place if place != NOWHERE and place.distance_to(sense.eye) > nearest else NOWHERE


func settle(animal: Animal, _number: int) -> void:
	animal.goal = animal.at
	animal.state = SIT
	animal.left = randf_range(0.5, sit_max)
	animal.fold = 0.8


## A flower if there is one, else a spot in the meadow.
func _next_goal(from: Vector3, reach: float) -> Vector3:
	var head: Vector3 = flowers.near(from, reach)
	if head != Vector3.INF and sense.shape.building_distance(head.x, head.z) > 1.0:
		return head
	var spot: Vector3 = sense.around(from, 2.0, minf(reach, 14.0))
	if sense.shape.building_distance(spot.x, spot.z) < 2.5 or sense.shape.is_wet(spot.x, spot.z, 0.3) \
			or sense.shape.trodden_distance(spot.x, spot.z) < 0.7 or sense.shape.forest_at(spot.x, spot.z, spot.y) > 0.4:
		return NOWHERE
	return spot + Vector3.UP * randf_range(0.20, 0.32)


func act(animal: Animal, delta: float) -> void:
	if shyness > 0.0 and animal.state != FLEE and sense.danger(animal.at, shyness):
		_flee(animal)
	if animal.leaving and animal.state == SIT:
		animal.left = minf(animal.left, 1.0)
	if animal.state == SIT:
		_sit(animal, delta)
	else:
		_fly(animal, delta)


func _flee(animal: Animal) -> void:
	animal.state = FLEE
	animal.left = randf_range(1.2, 2.2)
	var away: Vector3 = animal.at - sense.threat(animal.at)
	away.y = 0.0
	animal.goal = animal.at + away.normalized().rotated(Vector3.UP, randf_range(-0.7, 0.7)) * 6.0
	animal.goal.y = sense.shape.height_at(animal.goal.x, animal.goal.z) + randf_range(1.4, 2.4)


func _sit(animal: Animal, delta: float) -> void:
	animal.left -= delta
	animal.limb = animal.ease_to(animal.limb, 0.0, 12.0, delta)
	if opens_wings:
		# Slow, with a rest at both ends.
		var wish: float = 0.5 + 0.5 * clampf(1.9 * sin(animal.clock * (0.9 + animal.luck)), -1.0, 1.0)
		animal.fold = animal.ease_to(animal.fold, lerpf(0.06, 0.96, wish), 6.0, delta)
	else:
		# The bee creeps around on the flower.
		animal.fold = 0.7
		animal.yaw += sin(animal.clock * 1.7) * 1.4 * delta
	animal.pitch = animal.ease_to(animal.pitch, 0.12, 6.0, delta)
	if animal.left <= 0.0:
		if animal.leaving:
			_leave(animal)
			return
		var next: Vector3 = _next_goal(animal.at, 9.0)
		if next == NOWHERE or not sense.is_open(animal.at + Vector3.UP * 0.2, next + Vector3.UP * 0.2):
			animal.left = 0.4
			return
		animal.goal = next
		animal.state = FLY
		animal.velocity = Vector3.UP * 0.8


## Down into the grass, where nobody sees it any more.
func _leave(animal: Animal) -> void:
	animal.size = move_toward(animal.size, 0.0, 0.02)
	animal.left = 0.02
	animal.at.y = maxf(animal.at.y - 0.004, sense.shape.height_at(animal.at.x, animal.at.z) + 0.02)
	animal.gone = animal.size <= 0.0


func _fly(animal: Animal, delta: float) -> void:
	var way: Vector3 = animal.goal - animal.at
	var flat: float = Vector2(way.x, way.z).length()
	var t: float = animal.clock
	var speed: float = pace * (1.7 if animal.state == FLEE else 1.0) * clampf(flat * 1.6, 0.25, 1.0)
	var free: float = smoothstep(0.1, 1.0, flat) * flutter
	var wish: Vector3 = Vector3(way.x, 0, way.z).normalized() * speed
	# Restless zigzag; the beat throws the light body up and down.
	wish += wish.cross(Vector3.UP) * free * 0.9 * (sin(t * 3.1 + animal.luck * 9.0) + 0.6 * sin(t * 7.3))
	var height: float = animal.goal.y + (minf(flat * 0.55, 0.75) + 0.12) * free
	wish.y = clampf((height - animal.at.y) * 3.0, -1.3, 1.6) + free * (0.55 * sin(t * 5.3 + animal.luck * 20.0) + 0.45 * sin(t * 9.1))
	wish += Vector3(Weather.wind.x, 0.0, Weather.wind.y) * 0.05 * free
	animal.velocity = animal.velocity.lerp(wish, 1.0 - exp(-7.0 * delta))
	var step: Vector3 = animal.velocity * delta
	if sense.is_open(animal.at + Vector3.UP * 0.2, animal.at + step + animal.velocity.normalized() * 0.15 + Vector3.UP * 0.2):
		animal.at += step
	else:
		# A wall: it turns back and looks for another flower.
		animal.velocity = -animal.velocity
		animal.goal = animal.at + animal.velocity.normalized() * 1.5
		animal.state = FLEE
		animal.left = 0.8
	animal.at.y = maxf(animal.at.y, sense.shape.height_at(animal.at.x, animal.at.z) + 0.10)
	animal.face(animal.velocity, 7.0, delta)
	animal.pitch = animal.ease_to(animal.pitch, 0.35, 5.0, delta)
	animal.limb = animal.ease_to(animal.limb, beat, 12.0, delta)
	animal.fold = animal.ease_to(animal.fold, 0.0, 14.0, delta)
	if animal.state == FLEE:
		animal.left -= delta
		if animal.left <= 0.0:
			var next: Vector3 = _next_goal(animal.at, 16.0)
			if next != NOWHERE and next.distance_to(sense.person) > shyness * 1.5:
				animal.goal = next
				animal.state = FLY
			else:
				animal.left = 0.3
				animal.goal.y = sense.shape.height_at(animal.goal.x, animal.goal.z) + 1.8
	elif way.length() < 0.06:
		animal.at = animal.goal
		animal.state = SIT
		animal.left = randf_range(sit_min, sit_max)
