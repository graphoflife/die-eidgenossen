class_name FigureLunge
extends RefCounted
## The whole body in a blow: weight back while the arms are lifted, then a deep
## step forward with bent knees, trunk leaning in, the foot behind dragging on
## its toes. FigureMotion lays it over standing and walking.

## Metres from the hips: foot in front, foot behind, and how deep the hips go.
const AHEAD: float = 0.40
const BEHIND: float = 0.42
const DEEP: float = 0.15
## A planted foot lets the body go so far, then it is dragged along: the one in front lets it pass
## over, the one behind is soon as far off as a leg reaches.
const LETS_AHEAD: float = 0.28
const LETS_BEHIND: float = 0.11
const WIDE: float = 0.115
const HEEL_UP: float = 0.50
## A usual blow is so much of all this; the last of a row, a strong and a heavy one all.
const LIGHT: float = 0.55
const WORK: float = 0.5
## At work the whole body strikes: weight on the foot behind while the tool goes up, on the one
## in front at the hit, metres; hips and trunk turn away and back, radians. The hips go first.
const WEIGHT_BACK: float = 0.13
const WEIGHT_AHEAD: float = 0.15
const HIPS_TURN := Vector2(-0.42, 0.34)
const WORK_SINKS: float = 0.045
const WORK_SINKS_OVER_HEAD: float = 0.075
## How much later than the arms the trunk comes down from over the head.
const LATER: float = 4.0
## The knees give a little when the iron meets, metres and seconds.
const KNEES_GIVE: float = 0.028
const GIVES_FOR: float = 0.26
const WORK_RATE: float = 32.0
## As soon as the body walks on while a blow is held back or over, the legs walk again: from this
## speed on, m/s, and the legs change over so quickly, per second.
const WALKS_FROM: float = 0.35
const CHANGES: float = 7.0
## A foot never steps quicker than this into its place, shares of the step per second.
const STEPS: float = 8.0
## A step is lifted so high, metres, a shorter one than this less; at work only a little.
const STEP_HIGH: float = 0.10
const STEP_HIGH_AT_WORK: float = 0.045
const FULL_STEP: float = 0.40
## After a blow at work the feet stay as they are for so long, seconds: the next one comes soon.
const STAYS: float = 1.3
## A foot that the body pulls along faster than this, m/s, is lifted so high, metres, instead of
## scraping over the ground; and it gets up onto a step so quickly, m/s.
const PULLED_FROM: float = 0.6
const FOLLOWS_HIGH: float = 0.07
## The one behind stays on its toes and only brushes the ground.
const DRAGS_HIGH: float = 0.015
const LIFTS_AT: float = 1.6
const UP_STEPS_AT: float = 4.0

## 0-1: weight back, ready; and how far the body has gone into the blow.
var coil: float = 0.0
var into: float = 0.0
## Where the blow goes: 1 = to the left, -1 = to the right, 0 = straight on.
var side: float = 0.0
## 1 = the right foot goes ahead.
var lead: float = 1.0
## How much of all this is seen.
var share: float = 0.0
## How deep this blow goes, LIGHT to 1, and how much the back is rounded for it.
var depth: float = 1.0
var rounds_back: float = 1.0
## 0-1 while a blow carries the body once round, and to which side: 1 = to the left.
var round_share: float = 0.0
var round_side: float = 1.0

## At work the left foot stands ahead, both wide, and the trunk bends only a little.
var works: bool = false
## The blow at work goes over the head, not round from the side.
var over_head: bool = false

## Of the hips alone: 0 = turned away, 1 = through; and how far the knees have given, 0-1.
var _hips: float = 0.0
var _give: float = 0.0
## The body at work: bend, how deep, how far ahead, turn of the hips. Always a soft way there.
var _body := Vector4.ZERO
var _step: float = 0.0
## The blow has the body now, from the fall of the weapon until a little after the hit.
var _bound: bool = false
## 0 = the legs do as the blow wants, 1 = they walk.
var _walks: float = 0.0
var _delta: float = 0.016
## Per foot: x = lifted because it is pulled along, y = lifted out of a step it came under, metres.
var _lifted: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
var _depth_goal: float = 1.0
var _from: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _spots: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _shown: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _last: float = -1.0
var _rested: float = 100.0
var _turn_before: float = 0.0


## Takes everything from the weapon: a new blow is a new step, the next foot first.
func follow_blow(play: SwordPlay) -> void:
	var strikes: bool = play != null and play.striking()
	coil = play.wound() if strikes else 0.0
	into = play.into_it() if strikes else 0.0
	if strikes and (_last < 0.0 or play.time < _last):
		side = [0.0, 1.0, -1.0, 0.0][play.side]
		lead = -1.0 if works or play.side == SwordPlay.Cut.LEFT else 1.0
		_step = 0.0
		_from = _shown.duplicate()
		_spots = _shown.duplicate()
	if strikes:
		_depth_goal = 1.0 if play.is_heavy or play.force > 1.0 or play.goes_round else LIGHT
		_depth_goal = WORK if works else _depth_goal
		rounds_back = 0.4 if play.weapon.bashes else 1.0
	_hips = smoothstep(-1.0, -0.45, play.swung()) if strikes else 0.0
	_give = sin(PI * clampf((play.time - play.seconds_to_hit()) / GIVES_FOR, 0.0, 1.0)) if strikes else 0.0
	_bound = strikes and not play.held_back and play.time > play.seconds_to_hit() - play.seconds_of_fall() and (play.time < play.seconds_to_hit() + 0.16 or play.goes_round and play.gone_round() < 0.97)
	round_share = play.gone_round() if strikes else 0.0
	round_side = 1.0 if side >= 0.0 else -1.0
	_last = play.time if strikes else -1.0


func advance(delta: float, speed: float) -> void:
	_delta = delta
	_walks = move_toward(_walks, 1.0 if not _bound and speed > WALKS_FROM else 0.0, CHANGES * (2.0 if _bound else 1.0) * delta)
	if into > 0.0 or coil > 0.0:
		share = lerpf(share, 1.0, 1.0 - exp(-24.0 * delta))
		_rested = 0.0
	elif works and _rested < STAYS and _walks <= 0.0:
		_rested += delta
	else:
		share = move_toward(share, 0.0, delta * 3.6)
	# At work the feet are planted wide while the tool goes up, and then stay.
	if _walks > 0.5:
		_step = 0.0
		_rested = STAYS
	_step = maxf(_step, minf(coil if works else into, _step + STEPS * delta))
	if works:
		_body = _body.lerp(_at_work(), 1.0 - exp(-WORK_RATE * delta))
	else:
		_body = _body.lerp(Vector4.ZERO, 1.0 - exp(-WORK_RATE * 0.3 * delta))
	depth = lerpf(depth, _depth_goal, 1.0 - exp(-14.0 * delta))
	if round_share <= 0.0:
		_turn_before = 0.0


func _at_work() -> Vector4:
	# Over the head the hands come down first and the trunk follows, or they would meet the face.
	var gone: float = pow(into, LATER) if over_head else into
	var bends: float = (0.16 if over_head else 0.05) * coil - (0.26 if over_head else 0.22) * gone
	var turns: float = 0.0 if over_head else lerpf(HIPS_TURN.x * coil, HIPS_TURN.y * into, _hips)
	return Vector4(bends, 0.02 * coil + (WORK_SINKS_OVER_HEAD if over_head else WORK_SINKS) * into + KNEES_GIVE * _give, WEIGHT_AHEAD * _hips * gone - WEIGHT_BACK * coil, turns)


## Radians for the trunk: forward (negative) and over to the left.
func bend() -> float:
	if works:
		return _body.x * share
	return (0.13 * coil - 0.32 * into) * depth * share


func bank() -> float:
	if works and over_head:
		return 0.0
	return 0.12 * side * (into - 0.5 * coil) * share


## Further for the back alone.
func curl() -> float:
	return 0.34 * into * depth * rounds_back * share


func sink() -> float:
	if works:
		return _body.y * share
	return (DEEP * into + 0.05 * coil) * depth * share


## Metres ahead of the feet.
func shift() -> float:
	if works:
		return _body.z * share
	return (0.10 * into - 0.05 * coil) * depth * share


## Radians that the hips turn by themselves, to the left positive; the chest comes later.
func turn() -> float:
	return _body.w * share


## The hands go along with the trunk: down and ahead.
func carries() -> Vector3:
	return Vector3(0.0, -0.15, -0.20) * into * lerpf(0.5, 1.0, inverse_lerp(LIGHT, 1.0, depth)) * share


## Lays the step over a foot: ankle, tilt and toes change.
func leg(i: int, foot: FigureFeet.Foot, feet: FigureFeet, hip: Vector3) -> void:
	var much: float = share * (1.0 - smoothstep(0.0, 1.0, _walks))
	if much <= 0.0:
		_lifted[i] = Vector2.ZERO
		_stands(i, foot.ankle, feet)
		return
	var own: float = -1.0 if i == 0 else 1.0
	if round_share > 0.0 and round_share < 1.0:
		_leg_in_turn(i, own, foot, feet, hip)
		return
	var front: bool = own == lead
	var goal := Vector3(own * WIDE * (1.7 if works else 1.0), 0.0, (-AHEAD if front else BEHIND) * lerpf(0.72, 1.0, inverse_lerp(LIGHT, 1.0, depth)))
	var at: Vector3
	var up: float = 0.0
	var pulled: float = 0.0
	if front and _step < 0.98:
		var gone: float = smoothstep(0.0, 1.0, _step)
		at = (feet.inside * _from[i]).lerp(goal, gone)
		up = (STEP_HIGH_AT_WORK if works else STEP_HIGH) * sin(PI * gone) * clampf(((goal - feet.inside * _from[i]) * Vector3(1, 0, 1)).length() / FULL_STEP, 0.0, 1.0)
		_spots[i] = feet.place * at
	else:
		# It stands; the body may go on a little, then the foot comes along.
		at = feet.inside * _spots[i]
		var off: Vector3 = (at - goal) * Vector3(1, 0, 1)
		var lets: float = lerpf(0.60, LETS_AHEAD if front else LETS_BEHIND, into)
		if off.length() > lets:
			pulled = (off.length() - lets) / maxf(_delta, 0.001)
			at = goal + off.normalized() * lets
			_spots[i] = feet.place * at
	at.y = feet.floor_at(at)
	_lifted[i].x = move_toward(_lifted[i].x, (FOLLOWS_HIGH if front else DRAGS_HIGH) if pulled > PULLED_FROM else 0.0, LIFTS_AT * _delta)
	var tilt: float = 0.0 if front else -HEEL_UP * (0.7 * into if works else maxf(into, 0.4 * _step))
	if front:
		tilt = 0.30 * up / STEP_HIGH * (1.0 - _step)
	var turned := Basis(Vector3.RIGHT, tilt)
	var pivot: Vector3 = FigureFeet.HEEL if tilt > 0.0 else FigureFeet.BALL
	var ankle: Vector3 = at + Vector3.UP * (FigureFeet.ANKLE + up + _lifted[i].x) + pivot - turned * pivot
	foot.ankle = _within(foot.ankle.lerp(ankle, much), hip)
	# Drawn in under the body it may have come below the next step.
	var under: float = maxf(feet.floor_at(foot.ankle) + FigureFeet.ANKLE - foot.ankle.y, 0.0)
	_lifted[i].y = move_toward(_lifted[i].y, under, UP_STEPS_AT * _delta)
	foot.ankle.y += _lifted[i].y
	foot.tilt = lerpf(foot.tilt, tilt, much)
	foot.yaw = lerpf(foot.yaw, -own * (0.08 if front else 0.45), much)
	foot.toes = lerpf(foot.toes, maxf(-tilt, 0.0), much)
	# Once the blow falls the step has begun: to begin it anew in each picture would hurl the foot ahead.
	if much < 1.0 and _walks > 0.0 and not _bound:
		_stands(i, foot.ankle, feet)
	else:
		_shown[i] = feet.place * at


## From here the next step begins.
func _stands(i: int, ankle: Vector3, feet: FigureFeet) -> void:
	_shown[i] = feet.place * (ankle - Vector3.UP * FigureFeet.ANKLE)
	_from[i] = _shown[i]
	_spots[i] = _shown[i]


## No leg is longer than its bones: the foot comes along over the ground, it is not left behind.
static func _within(ankle: Vector3, hip: Vector3) -> Vector3:
	var to: Vector3 = ankle - hip
	var down: float = clampf(to.y, -FigureFeet.REACH, FigureFeet.REACH)
	var flat: float = sqrt(maxf(FigureFeet.REACH * FigureFeet.REACH - down * down, 0.0))
	var level: Vector3 = (to * Vector3(1, 0, 1)).limit_length(flat)
	return hip + Vector3(level.x, down, level.z)


## Once round in two wide steps: on the ball of the front foot the other one comes round
## for the first half, then they change. A standing foot stays where it is and only turns.
func _leg_in_turn(i: int, own: float, foot: FigureFeet.Foot, feet: FigureFeet, hip: Vector3) -> void:
	var first: bool = own != lead
	var from: float = 0.0 if first else 0.5
	var gone: float = smoothstep(0.0, 1.0, clampf((round_share - from) / 0.5, 0.0, 1.0))
	if round_share <= from:
		_from[i] = _spots[i]
	elif first and _turn_before <= 0.0:
		_from[i] = _shown[i]
	var up: float = 0.0
	if gone > 0.0 and gone < 1.0:
		# Where it will stand when the body has come so far, seen from now.
		var left: float = TAU * (from + 0.5 - round_share) * round_side
		var goal: Vector3 = Vector3(own * WIDE * 1.2, 0.0, 0.0 if first else -AHEAD).rotated(Vector3.UP, left)
		up = 0.09 * sin(PI * gone)
		_spots[i] = _from[i].lerp(feet.place * goal, gone)
	if i == 1:
		_turn_before = round_share
	var at: Vector3 = feet.inside * _spots[i]
	at.y = feet.floor_at(at)
	_shown[i] = feet.place * at
	var tilt: float = -0.30 if up <= 0.0 else -0.20
	var turned := Basis(Vector3.RIGHT, tilt)
	foot.ankle = foot.ankle.lerp(at + Vector3.UP * (FigureFeet.ANKLE + up) + FigureFeet.BALL - turned * FigureFeet.BALL, share)
	foot.ankle = _within(foot.ankle, hip)
	foot.tilt = lerpf(foot.tilt, tilt, share)
	foot.yaw = lerpf(foot.yaw, -own * 0.15, share)
	foot.toes = lerpf(foot.toes, -tilt, share)
