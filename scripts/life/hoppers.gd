class_name Hoppers
extends LifeKind
## Grasshoppers beside the path in summer: they chirp, and jump off to the left
## and right of whoever walks there.

enum {SIT, JUMP}

@export var shyness: float = 1.3
@export var voice: StringName = &"grasshopper"

var _next_call: float = randf() * 3.0


func live(delta: float) -> void:
	super(delta)
	_next_call -= delta
	if _next_call <= 0.0 and not animals.is_empty():
		_next_call = randf_range(1.2, 4.0)
		var singer: Animal = animals.pick_random()
		if not sense.danger(singer.at, 2.0):
			say(voice, 3, singer.at, -14.0)


## Low, thin grass along the trodden ground, where one can see them.
func _suits(at: Vector3) -> bool:
	var away: float = sense.shape.trodden_distance(at.x, at.z)
	return away > -0.2 and away < 0.9 and sense.shape.building_distance(at.x, at.z) > 1.5 and not sense.shape.is_wet(at.x, at.z, 0.4) and sense.is_inside_land(at.x, at.z)


func find_place() -> Vector3:
	var place: Vector3 = somewhere()
	return place if _suits(place) and sense.is_outside(place) else NOWHERE


func settle(animal: Animal, _number: int) -> void:
	animal.left = randf_range(4.0, 25.0)
	stand_on_ground(animal, 1.0)


func act(animal: Animal, delta: float) -> void:
	if animal.state == JUMP:
		_fly(animal, delta)
		return
	animal.left -= delta
	animal.gone = animal.leaving and sense.hidden(animal.at)
	if sense.danger(animal.at, shyness) or animal.left <= 0.0:
		animal.left = randf_range(6.0, 30.0)
		var away: Vector3 = animal.at - sense.threat(animal.at)
		away.y = 0.0
		for i: int in 6:
			var goal: Vector3 = animal.at + away.normalized().rotated(Vector3.UP, randf_range(-1.2, 1.2)) * randf_range(0.5, 1.3)
			goal = sense.on_ground(goal.x, goal.z)
			if sense.shape.trodden_distance(goal.x, goal.z) < 1.6 and not sense.shape.is_wet(goal.x, goal.z, 0.2) and sense.is_open(animal.at + Vector3.UP * 0.25, goal + Vector3.UP * 0.25):
				animal.from = animal.at
				animal.goal = goal
				animal.velocity.x = 0.0
				animal.state = JUMP
				var way: Vector3 = goal - animal.at
				animal.yaw = atan2(-way.x, -way.z)
				return


func _fly(animal: Animal, delta: float) -> void:
	var long: float = animal.from.distance_to(animal.goal)
	animal.velocity.x += delta / (0.22 + 0.16 * long)
	var share: float = minf(animal.velocity.x, 1.0)
	animal.at = animal.from.lerp(animal.goal, share) + Vector3.UP * sin(share * PI) * (0.10 + 0.25 * long)
	animal.pitch = cos(share * PI) * 0.7
	animal.roll = 0.0
	if share >= 1.0:
		animal.state = SIT
		stand_on_ground(animal, 1.0)
