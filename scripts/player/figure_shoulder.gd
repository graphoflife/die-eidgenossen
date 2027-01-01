class_name FigureShoulder
extends RefCounted
## Collarbone and shoulder blade go along with a lifted arm, as in every person: the
## shoulder rises next to the neck, and a far reach brings it forward.

## From this lift on the shoulder rises, up to the second one; 0 = the arm hangs, PI = straight up.
const FROM: float = 0.75
const TO: float = 2.70
## Radians it turns then: up, and forward for an arm stretched out in front.
const RISE: float = 0.62
const AHEAD: float = 0.16
## A hand held close before the chest leaves the shoulder at rest: from this distance on,
## share of the arm's length, or this high above the shoulder, metres, it goes along.
const REACHING := Vector2(0.55, 0.92)
const ABOVE := Vector2(0.02, 0.30)
const ARM_LONG: float = 0.537


## Turn of the collarbone. way: from the shoulder to the hand or elbow, in the space of
## the chest, any length. side: -1 left, 1 right.
static func follow(way: Vector3, side: float) -> Quaternion:
	var lift: float = way.angle_to(Vector3.DOWN)
	var ahead: float = AHEAD * smoothstep(0.3, 1.0, -way.normalized().z) * smoothstep(0.4, 1.2, lift)
	return Quaternion(Vector3.UP, side * ahead) * Quaternion(Vector3.BACK, side * RISE * smoothstep(FROM, TO, lift))


## The same for an arm that reaches for a place. way: from the shoulder to the wrist, metres.
static func reach(way: Vector3, side: float) -> Quaternion:
	var much: float = maxf(smoothstep(REACHING.x, REACHING.y, way.length() / ARM_LONG), smoothstep(ABOVE.x, ABOVE.y, way.y))
	return Quaternion.IDENTITY.slerp(follow(way, side), much)
