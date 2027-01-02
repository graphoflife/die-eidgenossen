class_name LastHeights
extends RefCounted
## The country and its neighbours end somewhere: whoever flies there gets slower and stays.

## Before the end of all heights a flier gets slower within so many metres, and stops.
const SOFT: float = 4000.0
const HARD: float = 1200.0

## Just now somebody is being held back: that is no wish to land.
var holds: bool = false


## The flight, without what would go over the end. here: Swiss coordinates.
func hold_back(here: Vector2, flight: Vector3) -> Vector3:
	var all: Rect2 = AlpsLand.area()
	var slower: Vector3 = flight
	slower.x *= smoothstep(HARD, SOFT, here.x - all.position.x if flight.x < 0.0 else all.end.x - here.x)
	# z counts southwards.
	slower.z *= smoothstep(HARD, SOFT, all.end.y - here.y if flight.z < 0.0 else here.y - all.position.y)
	holds = slower.distance_to(flight) > 0.05
	return slower
