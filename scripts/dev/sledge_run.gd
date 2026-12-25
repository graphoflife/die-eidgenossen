class_name SledgeRun
extends RefCounted
## A trodden sledge way down the west side of the ski hill: bends that a load
## of hay does not like, and four small edges to jump.

## Metres aside of the top of the hill; how far the bends swing, and how long they are.
const ASIDE: float = -22.0
const SWING: float = 7.5
const BEND: float = 66.0
const FROM: float = 6.0
const TO: float = 238.0
## The end swings so far east, clear of the archers' targets, metres.
const END_EAST: float = 9.0
const HALF_WIDE: float = 1.3
## Metres down the hill, metres high.
const EDGES: Array[Vector2] = [Vector2(58, 0.50), Vector2(108, 0.65), Vector2(164, 0.45), Vector2(206, 0.65)]


## Middle of the way, so many metres down the hill.
static func at(down: float) -> Vector2:
	return SnowSlope.TOP + Vector2(ASIDE + SWING * sin((down - FROM) * TAU / BEND) * smoothstep(FROM, 40.0, down) * smoothstep(TO, 205.0, down) + END_EAST * smoothstep(196.0, TO - 6.0, down), down)


## Added to the ground.
static func height(x: float, z: float) -> float:
	var down: float = z - SnowSlope.TOP.y
	if down < FROM or down > TO:
		return 0.0
	var aside: float = absf(x - at(down).x)
	if aside > 5.0:
		return 0.0
	var high: float = 0.0
	for edge: Vector2 in EDGES:
		var on: float = down - edge.x
		high += edge.y * smoothstep(-6.0, 0.0, on) * smoothstep(2.0, 0.0, on)
	return high * smoothstep(5.0, 2.6, aside)


static func line() -> PackedVector2Array:
	var points := PackedVector2Array()
	for i: int in int((TO - FROM) / 4.0) + 1:
		points.append(at(FROM + i * 4.0))
	return points
