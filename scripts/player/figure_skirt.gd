class_name FigureSkirt
extends RefCounted
## A long skirt that hangs. Four strips of cloth, front and back of each leg, each in two
## lengths: waist to knee and knee to hem. They hang down like pendulums; a knee, a shin or
## a heel pushes its own strip out of the way, and when the leg is gone the strip swings back
## late. Angles are measured from straight down, radians, positive = ahead.

## Swings per second and how soon they die away: the upper length, the hem.
const UPPER := Vector2(1.35, 0.34)
const LOWER := Vector2(1.15, 0.26)
## Air pushes the cloth back, radians for every m/s.
const DRAG: float = 0.022
## How much of its own push a leg gives to the strip beside it, in front and behind.
const SHARED := Vector2(0.30, 0.88)
## Cloth over knee, shin and heel, metres.
const KNEE: float = 0.062
const SHIN: float = 0.050
const HEEL: float = 0.045
## Half width of the cloth at the hips and how much it grows per metre down; a leg beside it, metres thick.
const WIDE := Vector2(0.140, 0.150)
const LEG_ASIDE: float = 0.065
## The strips are drawn slanting: this much of an angle they already have.
const DRAWN_UPPER := Vector2(0.150, 0.190)
const DRAWN_LOWER := Vector2(0.200, 0.180)
const LONGEST_STEP: float = 1.0 / 90.0
## Far away the cloth comes to rest without a swing, so many times a second.
const CALMS: float = 7.0
## A heel far behind also draws the upper length along, this share of the way.
const DRAWN_ALONG: float = 0.50
## From the bend to the hem: what sticks out below needs no cloth, metres.
const LONG: float = 0.36
## The hem behind bends away from the upper length by this much at most, radians: no corner sticks out.
const BEND_MOST: float = 0.26
## Skirts that end at the knee. Both thighs raised this far: somebody sits, radians.
const SITS := Vector2(0.75, 1.20)
## How much of its drawn slant the cloth loses on the lap, radians.
const LAP: float = 0.05
## How far the hem falls over the knee and is drawn under the thighs, radians.
const OVER_KNEE: float = 1.50
const UNDER_THIGH: float = 1.20
## Astride the cloth in front rises over the bow of the saddle, radians.
const OVER_SADDLE: float = 0.26
## Where it bends, as a share of the way from the waist to the bend of a long skirt.
const SHORT_BEND: float = 0.74
## Never further than this.
const MOST: float = 1.9

var _angle: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
var _speed: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]


## knees, ankles: in the space of the hips. pull: angle at which the cloth hangs there.
func advance(delta: float, m: FigureMotion, knees: Array[Vector3], ankles: Array[Vector3], pull: float) -> void:
	var needs: Array[float] = []
	for k: int in 4:
		needs.append(_upper_need(k, knees[k % 2], ankles[k % 2]))
	var at_once: bool = delta > 0.12 or m.act != &"" or m.sitting
	for k: int in 4:
		var front: bool = k < 2
		var way: float = 1.0 if front else -1.0
		var own: float = needs[k] * way
		var beside: float = needs[k + 1 if k % 2 == 0 else k - 1] * way
		var least: float = maxf(own, lerpf(own, beside, SHARED.x if front else SHARED.y))
		var rest: float = pull - m.feet.speed * DRAG
		var left: float = delta
		var a: Vector2 = _angle[k]
		var v: Vector2 = _speed[k]
		if m.simple and not at_once:
			a = a.lerp(Vector2(rest, rest * 1.3), 1.0 - exp(-CALMS * delta))
			v = Vector2.ZERO
			left = 0.0
		while left > 0.0:
			var step: float = minf(left, LONGEST_STEP)
			left -= step
			v.x += ((rest - a.x) * (TAU * UPPER.x) * (TAU * UPPER.x) - v.x * 2.0 * UPPER.y * TAU * UPPER.x) * step
			v.y += ((rest * 1.3 + 0.30 * (a.x - rest) - a.y) * (TAU * LOWER.x) * (TAU * LOWER.x) - v.y * 2.0 * LOWER.y * TAU * LOWER.x) * step
			a += v * step
		if at_once:
			a = Vector2(rest, rest)
			v = Vector2.ZERO
		# The leg pushes; the cloth takes its speed and flies on a little.
		if a.x * way < least:
			v.x = clampf((least * way - _angle[k].x) / maxf(delta, 0.004), -4.0, 4.0) * 0.6
			a.x = least * way
		var low: float = _hem_need(k, a.x, knees, ankles) * way
		if not front and low - a.x * way > BEND_MOST:
			# The upper length goes along until the bend is soft.
			for i: int in 3:
				a.x = (low - BEND_MOST) * way
				low = _hem_need(k, a.x, knees, ankles) * way
		if a.y * way < low:
			v.y = clampf((low * way - _angle[k].y) / maxf(delta, 0.004), -4.0, 4.0) * 0.5
			a.y = low * way
		a = a.clamp(Vector2(-MOST, -MOST), Vector2(MOST, MOST))
		_angle[k] = a
		_speed[k] = v


func upper(k: int) -> float:
	return _angle[k].x


func lower(k: int) -> float:
	return _angle[k].y


## How far the strips of one leg move outwards, radians: only astride does a leg reach beyond them.
static func aside(side: float, knee: Vector3, ankle: Vector3) -> float:
	var most: float = 0.0
	for p: Vector3 in [knee, knee.lerp(ankle, 0.5), ankle]:
		var down: float = maxf(-p.y, 0.15)
		most = maxf(most, atan2(p.x * side + LEG_ASIDE - WIDE.x - WIDE.y * down, down))
	return most * side


## The same for a skirt that ends at the knee: only the thigh pushes it outwards.
static func aside_to_knee(side: float, hip: Vector3, knee: Vector3) -> float:
	var most: float = 0.0
	for share: float in [0.4, 0.7, 1.0]:
		var p: Vector3 = hip.lerp(knee, share)
		var down: float = maxf(-p.y, 0.15)
		most = maxf(most, atan2(p.x * side + LEG_ASIDE - WIDE.x - WIDE.y * down, down))
	return most * side


## Angle that clears the knee and the upper half of the shin.
func _upper_need(k: int, knee: Vector3, ankle: Vector3) -> float:
	var hinge: Vector3 = FigureRig.offset(FigureRig.SKIRT_FL + k)
	var front: bool = k < 2
	var way: float = 1.0 if front else -1.0
	var most: float = -INF
	var drawn: float = DRAWN_UPPER.x if front else DRAWN_UPPER.y
	most = maxf(most, _clears(knee - hinge, KNEE, way, 0.08, 0.2) - drawn)
	most = maxf(most, _clears(knee.lerp(ankle, 0.35) - hinge, SHIN, way, 0.08, 0.2) - drawn)
	if not front:
		var heel: Vector3 = ankle - hinge
		most = maxf(most, atan2(heel.z, maxf(-heel.y, 0.08)) * DRAWN_ALONG)
	return most * way


## The hem of one strip, drawn along by the leg beside it.
func _hem_need(k: int, upper_angle: float, knees: Array[Vector3], ankles: Array[Vector3]) -> float:
	var own: float = _lower_need(k, upper_angle, knees[k % 2], ankles[k % 2])
	if k < 2:
		return own
	var beside: float = _lower_need(k, upper_angle, knees[1 - k % 2], ankles[1 - k % 2])
	return minf(own, lerpf(own, beside, SHARED.y))


## Angle of the hem that clears shin and heel below the place where the cloth bends.
func _lower_need(k: int, upper_angle: float, knee: Vector3, ankle: Vector3) -> float:
	var front: bool = k < 2
	var way: float = 1.0 if front else -1.0
	var hem: int = (FigureRig.HEM_L if front else FigureRig.HEM_BL) + k % 2
	var bend: Vector3 = FigureRig.offset(FigureRig.SKIRT_FL + k) + Quaternion(Vector3.RIGHT, upper_angle) * FigureRig.offset(hem)
	var most: float = -INF
	var shin: Vector3 = (ankle - knee).normalized()
	var heel: Vector3 = ankle + shin * FigureMotion.HEEL.y + shin.cross(Vector3.RIGHT) * FigureMotion.HEEL.x
	most = maxf(most, _clears((knee.lerp(ankle, 0.55) - bend).limit_length(LONG), SHIN, way, 0.05, 0.16))
	most = maxf(most, _clears((knee.lerp(ankle, 0.85) - bend).limit_length(LONG), HEEL, way, 0.05, 0.16))
	most = maxf(most, _clears((ankle - bend).limit_length(LONG), HEEL * 1.2, way, 0.05, 0.16))
	if not front:
		most = maxf(most, _clears((heel - bend).limit_length(LONG), HEEL * 0.6, way, 0.05, 0.16))
	return clampf(most - (DRAWN_LOWER.x if front else DRAWN_LOWER.y), -1.2, 1.5) * way


## Angle at which cloth hanging from the hinge lies on something so thick. d: from the hinge
## to its middle; lowest, nearest: metres, or things beside the hinge would count too much.
static func _clears(d: Vector3, thick: float, way: float, lowest: float, nearest: float) -> float:
	var down: float = maxf(-d.y, lowest)
	return atan2(-d.z * way, down) + thick / maxf(sqrt(down * down + d.z * d.z), nearest)
