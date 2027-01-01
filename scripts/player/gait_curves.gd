class_name GaitCurves
extends RefCounted
## Joint angles of walking and running people over one stride, typed in from
## textbook gait analysis (rounded normal values, side view). A stride starts
## when the heel touches down. Degrees: hip and knee bend positive, ankle
## positive = toes up.

const STEPS: int = 20
## Every 5 % of the stride, 0 to 100.
const WALK_HIP: Array[float] = [29, 27, 23, 18, 13, 8, 4, 0, -4, -8, -10, -9, -3, 7, 17, 25, 31, 34, 34, 32, 29]
const WALK_KNEE: Array[float] = [4, 11, 17, 18, 15, 11, 8, 6, 6, 8, 13, 24, 39, 54, 61, 59, 48, 32, 15, 3, 4]
const WALK_ANKLE: Array[float] = [1, -5, -4, 0, 3, 6, 8, 9, 10, 10, 6, -5, -17, -15, -7, -1, 2, 3, 3, 1, 1]
## Our runner lands with a bent knee nearly under the hips: before that the thigh comes back
## earlier and the shin never swings out straight, unlike in the textbook.
const RUN_HIP: Array[float] = [29, 28, 25, 20, 12, 4, -4, -9, -8, -2, 7, 18, 30, 41, 50, 55, 55, 50, 43, 35, 29]
const RUN_KNEE: Array[float] = [34, 39, 42, 41, 34, 25, 18, 18, 29, 47, 68, 87, 99, 102, 96, 85, 71, 57, 45, 37, 34]
const RUN_ANKLE: Array[float] = [6, 13, 22, 25, 20, 8, -8, -21, -22, -15, -8, -2, 2, 4, 5, 6, 6, 5, 4, 4, 6]
## Share of the stride with the foot on the ground in these curves.
const WALK_STANCE: float = 0.61
const RUN_STANCE: float = 0.36


## Hip, knee and ankle in radians. share: 0-1 of the stride of which `standing`
## is on the ground; run: 0 = walking, 1 = running.
static func legs(share: float, standing: float, run: float) -> Vector3:
	var walking: Vector3 = _read(WALK_HIP, WALK_KNEE, WALK_ANKLE, _place(share, standing, WALK_STANCE)) if run < 1.0 else Vector3.ZERO
	if run <= 0.0:
		return walking
	return walking.lerp(_read(RUN_HIP, RUN_KNEE, RUN_ANKLE, _place(share, standing, RUN_STANCE)), run)


static func _place(share: float, standing: float, own: float) -> float:
	return share / standing * own if share < standing else own + (share - standing) / (1.0 - standing) * (1.0 - own)


static func _read(hip: Array[float], knee: Array[float], ankle: Array[float], share: float) -> Vector3:
	var at: float = clampf(share, 0.0, 0.99999) * STEPS
	var i: int = int(at)
	var t: float = at - i
	var before: int = i - 1 if i > 0 else STEPS - 1
	var after: int = i + 2 if i < STEPS - 1 else 1
	return Vector3(cubic_interpolate(hip[i], hip[i + 1], hip[before], hip[after], t),
		cubic_interpolate(knee[i], knee[i + 1], knee[before], knee[after], t),
		cubic_interpolate(ankle[i], ankle[i + 1], ankle[before], ankle[after], t)) * (PI / 180.0)


## Metres between two steps at this speed, for a person of 1.80 m.
static func step_length(speed: float) -> float:
	return lerpf(0.42 + 0.232 * speed, 0.42 + 0.245 * speed, smoothstep(2.6, 4.0, speed))


## Share of the stride a foot stays on the ground.
static func stance(speed: float, run: float) -> float:
	return lerpf(lerpf(0.64, 0.54, smoothstep(0.6, 2.4, speed)), lerpf(0.34, 0.243, smoothstep(3.0, 5.6, speed)), run)
