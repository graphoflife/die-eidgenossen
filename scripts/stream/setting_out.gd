class_name SettingOut
extends RefCounted
## When the next place is due for somebody who nears the end of the one they are in, on foot or on wheels: so early
## that it stands before they are there. WorldEdge and WorldStream ask.

## The next place is begun so far before the end, metres at least and at most.
const EARLY := Vector2(70.0, 700.0)
## So near the end the land beyond it gets its finest form, trees and ground to stand on, metres.
const SURROUND: float = 320.0
## Slower than this towards the end nobody wants to go there, m/s.
const WANTS_FROM: float = 0.6
## Outside already, or so near the end: then it is time in any case, metres.
const AT_THE_END: float = 6.0
## Between two open places one goes over so far before the end: the grass of the old one does not reach beyond it,
## metres, or so many seconds for whoever is quick.
const CHANGES_WITHIN: float = 110.0
const CHANGES_SECONDS: float = 6.0


## Metres from a spot to the nearest end of a place, below 0 outside.
static func to_end(at: Vector3, half: float) -> float:
	return half - maxf(absf(at.x), absf(at.z))


## How fast one nears the end, m/s.
static func towards_end(at: Vector3, velocity: Vector3) -> float:
	return velocity.x * signf(at.x) if absf(at.x) > absf(at.z) else velocity.z * signf(at.z)


## takes: seconds until a place stands.
static func is_due(at: Vector3, velocity: Vector3, half: float, takes: float) -> bool:
	var left: float = to_end(at, half)
	var quick: float = towards_end(at, velocity)
	return left < AT_THE_END or quick > WANTS_FROM and left < clampf(quick * takes, EARLY.x, EARLY.y)


## Has one looked around long enough after arriving? Whoever would be at the next end before the next place stands
## has no time for that.
static func has_rested(arrived_for: float, rests: float, at: Vector3, velocity: Vector3, half: float, takes: float) -> bool:
	return arrived_for >= rests or towards_end(at, velocity) * (takes + rests) > to_end(at, half)


## Is it time to go over from one open place into the next, though one is still inside?
static func may_change(at: Vector3, velocity: Vector3, half: float) -> bool:
	var quick: float = towards_end(at, velocity)
	return quick > WANTS_FROM and to_end(at, half) < maxf(CHANGES_WITHIN, quick * CHANGES_SECONDS)
