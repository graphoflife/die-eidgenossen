class_name Dragonflies
extends LifeKind
## Dragonflies on patrol along the shore: they stand in the air, dart on, turn
## on the spot, and stand again.

@export var pace: float = 4.5
@export var shyness: float = 1.6


func find_place() -> Vector3:
	var place: Vector3 = somewhere()
	return _over(place) if _suits(place) else NOWHERE


func _suits(at: Vector3) -> bool:
	return sense.is_inside_land(at.x, at.z) and sense.shape.is_wet(at.x, at.z, 0.5) and sense.water_depth(at.x, at.z) < 1.2 and sense.shape.building_distance(at.x, at.z) > 1.0


func _over(at: Vector3) -> Vector3:
	return Vector3(at.x, maxf(sense.shape.height_at(at.x, at.z), sense.water_level(at.x, at.z)) + randf_range(0.45, 1.1), at.z)


func settle(animal: Animal, _number: int) -> void:
	animal.fold = 0.0
	animal.limb = 0.42
	animal.goal = animal.at
	animal.left = randf_range(0.3, 2.0)


func act(animal: Animal, delta: float) -> void:
	animal.left -= delta
	animal.gone = animal.leaving and sense.hidden(animal.at)
	if animal.left <= 0.0 or sense.danger(animal.goal, shyness):
		animal.left = randf_range(0.7, 2.8)
		for i: int in 6:
			var next: Vector3 = sense.around(animal.home, 0.5, 6.0)
			if _suits(next) and not sense.danger(next, shyness):
				next = _over(next)
				if sense.is_open(animal.at + Vector3.UP * 0.2, next + Vector3.UP * 0.2) and sense.is_open(animal.at, next):
					animal.goal = next
					break
	var way: Vector3 = animal.goal - animal.at
	var wish: Vector3 = way.normalized() * minf(pace, way.length() * 5.0)
	animal.velocity = animal.velocity.lerp(wish, 1.0 - exp(-9.0 * delta))
	animal.at += animal.velocity * delta
	# Trembles a little on the spot.
	animal.at.y += 0.012 * sin(animal.clock * 5.0) * delta * 5.0
	if way.length() > 0.3:
		animal.face(way, 14.0, delta)
	animal.pitch = animal.ease_to(animal.pitch, -0.25 * clampf(animal.velocity.length() / pace, 0.0, 1.0) + 0.06, 9.0, delta)
