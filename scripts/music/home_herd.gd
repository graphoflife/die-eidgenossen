class_name HomeHerd
extends Herd
## A herd that belongs to one place: it begins there and is not searched for all
## around the player, who would wait long for a dog that has only one spot.

var middle := Vector2.ZERO
var radius: float = 10.0


func _init(at: Vector2, how_far: float) -> void:
	middle = at
	radius = how_far


func find_place() -> Vector3:
	var spot: Vector2 = middle + Vector2.from_angle(randf() * TAU) * radius * sqrt(randf())
	var place: Vector3 = sense.shape.on_ground(spot)
	var far: float = place.distance_to(sense.eye)
	return place if far > nearest and far < furthest and _fits(place) and sense.is_outside(place) else NOWHERE
