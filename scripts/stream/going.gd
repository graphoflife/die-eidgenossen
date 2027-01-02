class_name Going
extends RefCounted
## How somebody moves just now: one set of answers for everybody who has to know, also for who walks, swims by their
## own arms or is on nothing at all. What is ridden or steered answers itself, see OtherWay.
## Exactly one of is_flying, is_falling and is_down is true.

## Room that is looked for around a walker, metres.
const ON_FOOT: float = 0.45


## In the air and steering. A craft that only rolls is on the ground.
static func is_flying(who: Player) -> bool:
	return who.other_way != null and who.other_way.is_flying()


## Falls, hangs on a parachute or glides: will soon touch the ground, whatever they do.
static func is_falling(who: Player) -> bool:
	return who.other_way != null and who.other_way.is_falling()


## On foot, on wheels, on skis, in the water.
static func is_down(who: Player) -> bool:
	return not is_flying(who) and not is_falling(who)


## Flies, but is on the way down to get off here.
static func is_landing(who: Player) -> bool:
	return who.other_way != null and who.other_way.is_landing()


## Goes by the surface of the water, not by its bed.
static func floats(who: Player) -> bool:
	return who.other_way != null and who.other_way.floats()


## Lies so deep in the water that the simple bed of the open land is not enough.
static func lies_deep(who: Player) -> bool:
	return who.other_way != null and who.other_way.lies_deep()


## Half the width that has to be free around them, metres.
static func room_needed(who: Player) -> float:
	return who.other_way.room_needed() if who.other_way != null else ON_FOOT


## Where they will be in so many seconds; who falls: where they will touch down.
static func soon_at(who: Player, seconds: float) -> Vector3:
	return who.other_way.soon_at(seconds) if who.other_way != null else who.global_position + who.velocity * seconds


## The craft they sit in, also on the ground; null = none.
static func craft(who: Player) -> Aircraft:
	return who.other_way.craft_around() if who.other_way != null else null


## Metres per second over the map, east and north.
static func over_the_map(who: Player) -> Vector2:
	return Vector2(who.velocity.x, -who.velocity.z)


## May one go over into the next place now? In the middle of a jump, a blow or a ride on a rope it waits.
static func can_change(who: Player) -> bool:
	if who.other_way != null:
		return who.other_way.is_steady() and who.other_way.goes_far()
	return who.is_physics_processing() and who.is_on_floor() and not who.moves.busy()
