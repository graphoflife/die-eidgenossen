class_name FigureLunge
extends RefCounted
## The whole body in a blow: weight back while the arms are lifted, then a deep
## step forward with bent knees, trunk leaning in, the foot behind dragging on
## its toes. FigureMotion lays it over standing and walking.

## Metres from the hips: foot in front, foot behind, and how deep the hips go.
const AHEAD: float = 0.40
const BEHIND: float = 0.42
const DEEP: float = 0.15
## A planted foot lets the body go so far, then it is dragged along.
const LETS: float = 0.20
const WIDE: float = 0.115
const HEEL_UP: float = 0.62
## A usual blow is so much of all this; the last of a row, a strong and a heavy one all.
const LIGHT: float = 0.55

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

var _step: float = 0.0
var _depth_goal: float = 1.0
var _from: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _spots: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _shown: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _last: float = -1.0
var _turn_before: float = 0.0


## Takes everything from the weapon: a new blow is a new step, the next foot first.
func follow_blow(play: SwordPlay) -> void:
	var strikes: bool = play != null and play.striking()
	coil = play.wound() if strikes else 0.0
	into = play.into_it() if strikes else 0.0
	if strikes and (_last < 0.0 or play.time < _last):
		side = [0.0, 1.0, -1.0, 0.0][play.side]
		lead = -1.0 if play.side == SwordPlay.Cut.LEFT else 1.0
		_step = 0.0
		_from = _shown.duplicate()
		_spots = _shown.duplicate()
	if strikes:
		_depth_goal = 1.0 if play.is_heavy or play.force > 1.0 or play.goes_round else LIGHT
		rounds_back = 0.4 if play.weapon.bashes else 1.0
	round_share = play.gone_round() if strikes else 0.0
	round_side = 1.0 if side >= 0.0 else -1.0
	_last = play.time if strikes else -1.0


func advance(delta: float) -> void:
	if into > 0.0 or coil > 0.0:
		share = lerpf(share, 1.0, 1.0 - exp(-24.0 * delta))
	else:
		share = move_toward(share, 0.0, delta * 3.6)
	_step = maxf(_step, into)
	depth = lerpf(depth, _depth_goal, 1.0 - exp(-14.0 * delta))
	if round_share <= 0.0:
		_turn_before = 0.0


## Radians for the trunk: forward (negative) and over to the left.
func bend() -> float:
	return (0.13 * coil - 0.32 * into) * depth * share


func bank() -> float:
	return 0.12 * side * (into - 0.5 * coil) * share


## Further for the back alone.
func curl() -> float:
	return 0.34 * into * depth * rounds_back * share


func sink() -> float:
	return (DEEP * into + 0.05 * coil) * depth * share


## Metres ahead of the feet.
func shift() -> float:
	return (0.10 * into - 0.05 * coil) * depth * share


## The hands go along with the trunk: down and ahead.
func carries() -> Vector3:
	return Vector3(0.0, -0.15, -0.20) * into * lerpf(0.5, 1.0, inverse_lerp(LIGHT, 1.0, depth)) * share


## Lays the step over a foot: ankle, tilt and toes change.
func leg(i: int, foot: FigureFeet.Foot, feet: FigureFeet) -> void:
	if share <= 0.0:
		_shown[i] = feet.place * (foot.ankle - Vector3.UP * FigureFeet.ANKLE)
		return
	var own: float = -1.0 if i == 0 else 1.0
	if round_share > 0.0 and round_share < 1.0:
		_leg_in_turn(i, own, foot, feet)
		return
	var front: bool = own == lead
	var goal := Vector3(own * WIDE, 0.0, (-AHEAD if front else BEHIND) * lerpf(0.72, 1.0, inverse_lerp(LIGHT, 1.0, depth)))
	var at: Vector3
	var up: float = 0.0
	if front and _step < 0.98:
		var gone: float = smoothstep(0.0, 1.0, _step)
		at = (feet.inside * _from[i]).lerp(goal, gone)
		up = 0.10 * sin(PI * gone)
		_spots[i] = feet.place * at
	else:
		# It stands; the body may go on a little, then the foot comes along.
		at = feet.inside * _spots[i]
		var off: Vector3 = (at - goal) * Vector3(1, 0, 1)
		var lets: float = lerpf(0.60, LETS, into)
		if off.length() > lets:
			at = goal + off.normalized() * lets
			_spots[i] = feet.place * at
	at.y = feet.floor_at(at)
	_shown[i] = feet.place * at
	var tilt: float = 0.0 if front else -HEEL_UP * maxf(into, 0.4 * _step)
	if front:
		tilt = 0.30 * up / 0.10 * (1.0 - _step)
	var turned := Basis(Vector3.RIGHT, tilt)
	var pivot: Vector3 = FigureFeet.HEEL if tilt > 0.0 else FigureFeet.BALL
	var ankle: Vector3 = at + Vector3.UP * (FigureFeet.ANKLE + up) + pivot - turned * pivot
	foot.ankle = foot.ankle.lerp(ankle, share)
	foot.tilt = lerpf(foot.tilt, tilt, share)
	foot.yaw = lerpf(foot.yaw, -own * (0.08 if front else 0.45), share)
	foot.toes = lerpf(foot.toes, maxf(-tilt, 0.0), share)


## Once round in two wide steps: on the ball of the front foot the other one comes round
## for the first half, then they change. A standing foot stays where it is and only turns.
func _leg_in_turn(i: int, own: float, foot: FigureFeet.Foot, feet: FigureFeet) -> void:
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
	foot.tilt = lerpf(foot.tilt, tilt, share)
	foot.yaw = lerpf(foot.yaw, -own * 0.15, share)
	foot.toes = lerpf(foot.toes, -tilt, share)
