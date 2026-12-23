class_name SnowSlope
extends RefCounted
## A ski hill for the test world: a flat top, a steep start, a bench with a
## natural kicker, the long face and a wide run-out. It looks south.

const TOP := Vector2(70.0, -372.0)
const HEIGHT: float = 78.0
## Metres down the hill from the top, height left there (share of HEIGHT).
const LINE: Array[Vector2] = [Vector2(-140, 0.80), Vector2(-40, 0.97), Vector2(0, 1.0), Vector2(16, 0.985), Vector2(40, 0.88), Vector2(84, 0.63), Vector2(112, 0.555),
	Vector2(132, 0.49), Vector2(200, 0.09), Vector2(232, 0.012), Vector2(262, 0.0), Vector2(400, 0.0)]
## Half width of the open snow, and of the whole ridge.
const OPEN: float = 34.0
const RIDGE: float = 205.0
## The kicker: metres down, aside, half width, metres high.
const KICKER := Vector4(112.0, 11.0, 5.0, 1.25)


static func height(x: float, z: float) -> float:
	var aside: float = x - TOP.x
	var down: float = z - TOP.y
	if down > 262.0 or absf(aside) > RIDGE or down < -400.0:
		return 0.0
	var i: int = 0
	while i < LINE.size() - 2 and down > LINE[i + 1].x:
		i += 1
	var a: Vector2 = LINE[i]
	var b: Vector2 = LINE[i + 1]
	var before: Vector2 = LINE[maxi(i - 1, 0)]
	var after: Vector2 = LINE[mini(i + 2, LINE.size() - 1)]
	var share: float = cubic_interpolate_in_time(a.y, b.y, before.y, after.y, clampf((down - a.x) / (b.x - a.x), 0.0, 1.0), 1.0,
			(before.x - a.x) / (b.x - a.x), (after.x - a.x) / (b.x - a.x))
	var high: float = maxf(share, 0.0) * HEIGHT * smoothstep(RIDGE, 34.0, absf(aside))
	# Soft waves, so no two runs are alike.
	high += 0.55 * sin(down * 0.115 + aside * 0.05) * sin(aside * 0.12 + 1.0) * smoothstep(0.02, 0.2, share) * smoothstep(6.0, 40.0, down)
	var up_to_edge: float = down - KICKER.x
	high += KICKER.w * smoothstep(-9.0, 0.0, up_to_edge) * smoothstep(2.6, 0.0, up_to_edge) * smoothstep(KICKER.z + 2.5, KICKER.z, absf(aside - KICKER.y))
	return high


## 0 on the piste, 1 where the woods may stand.
static func woods(x: float, z: float) -> float:
	if z > TOP.y + 330.0 or z < TOP.y - 40.0:
		return 1.0
	return smoothstep(OPEN, OPEN + 16.0, absf(x - TOP.x))
