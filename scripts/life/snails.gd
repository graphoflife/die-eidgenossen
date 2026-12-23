class_name Snails
extends LifeKind
## Roman snails that come out when the ground is wet.

@export var pace: float = 0.004
@export var least_wetness: float = 0.35


func is_awake() -> bool:
	return super() and Weather.wetness > least_wetness


func find_place() -> Vector3:
	var place: Vector3 = somewhere()
	var away: float = sense.shape.trodden_distance(place.x, place.z)
	return place if away > 0.5 and away < 2.4 and sense.shape.building_distance(place.x, place.z) > 0.6 \
			and not sense.shape.is_wet(place.x, place.z, 0.2) and sense.is_outside(place) else NOWHERE


func act(animal: Animal, delta: float) -> void:
	# It pulls in its horns when a foot comes close.
	var hides: bool = sense.danger(animal.at, 0.9)
	animal.nod = animal.ease_to(animal.nod, 0.9 if hides else 0.12 * sin(animal.clock * 0.7), 2.5, delta)
	animal.look = 0.4 * sin(animal.clock * 0.4)
	animal.turn = animal.look
	if not hides:
		animal.yaw += 0.05 * sin(animal.clock * 0.13 + animal.luck * 9.0) * delta
		animal.at += animal.ahead() * pace * (1.0 + 0.6 * sin(animal.clock * 1.4)) * delta
	animal.at.y = sense.shape.height_at(animal.at.x, animal.at.z)
	var up: Vector3 = sense.shape.normal_at(animal.at.x, animal.at.z)
	animal.pitch = -asin(clampf(up.dot(animal.ahead()), -1.0, 1.0))
	animal.gone = animal.leaving and sense.hidden(animal.at)
