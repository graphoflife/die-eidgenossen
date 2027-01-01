class_name FigureFeet
extends RefCounted
## Walks: plants the feet on the real ground, rolls them from heel to toes,
## swings them forward like people do, takes small steps while turning or
## stopping. Works in the space of the skeleton; planted feet stay where they
## are in the world. FigureMotion asks for the legs after moving the pelvis.

## A foot touches the ground. speed in m/s; landing: 0 = a step, up to 1 = after a high jump.
signal touched(left: bool, speed: float, landing: float)

enum Mode {PLANTED, SWING, SETTLE, AIR, SEATED, BRACE}

const THIGH: float = 0.415
const SHIN: float = 0.405
const REACH: float = (THIGH + SHIN) * 0.997
const ANKLE: float = 0.09
## From the ankle to the heel's edge and to the ball of the foot.
const HEEL := Vector3(0, -0.09, 0.052)
const BALL := Vector3(0, -0.064, -0.125)
## Slower than this counts as standing, m/s.
const STILL: float = 0.22
## Walking becomes running between these speeds, m/s.
const JOG := Vector2(2.65, 3.10)
## The legs change over from one to the other with this rate.
const INTO_RUN: float = 9.0
## More than this share of the way to the side is a side step.
const SIDEWAYS: float = 0.8
const SETTLE_SECONDS: float = 0.26
## Braking: so far before the body the front foot lands at full run, and so far behind it the
## other one, metres; a foot flies there at most this fast, m/s, for so long, seconds.
const BRACE_AHEAD: float = 0.27
const BRACE_BEHIND := Vector2(0.02, 0.17)
const BRACE_FAST: float = 11.0
const BRACE_SECONDS := Vector2(0.11, 0.17)
const FULL_RUN: float = 7.0
## Running: so far before the hips the ankle comes down, and how much further the foot reaches
## before it is drawn back, metres.
const RUN_LANDS: float = 0.17
const RUN_REACHES: float = 0.08
## So far a standing foot may point aside from the body, radians.
## So far around the landing foot the step it aimed at is looked for, metres.
const EDGE_NEAR: Array[float] = [0.0, -0.015, 0.015, -0.03, 0.03, -0.05, 0.05]
## Running downhill the ground behind the body is higher: a foot that stayed there as long as on
## the level would fold the leg under the hips. It stays shorter by this share for a slope of
## 45 degrees, and lands so much further ahead (below zero: closer to the body), metres.
const DOWN_STANCE: float = 0.60
const DOWN_LANDS: float = -0.12
## So much of that in a light jog, which is also how one hurries down stairs.
const DOWN_JOG: float = 0.4
## The slope counts up to this height below or above the body, metres.
const LONG_FALL: float = 2.5
## The ground may lie so much off the even slope, metres.
const SLOPE_ROOM: float = 0.15
## A foot in the air is lifted over a slope at most so far, metres, and so fast: up, back down.
const MOST_LIFT: float = 0.15
const LIFTS := Vector2(60.0, 20.0)
## What rises or falls more than this is a step, not a slope.
const STEEPEST: float = 1.1
## From this share of its length on a leg in the air stretches ever more slowly.
const SOFT_FROM: float = 0.86
## No heel rises faster than this, radians per second.
const HEEL_FAST: float = 15.0
## A foot that has just left the ground does not come down again so soon, seconds.
const STAYS_UP: float = 0.12
## Leaving the ground for a jump the legs start this softly, then follow with the second rate.
const HANG_RATE := Vector2(5.0, 16.0)
const HANG_SOFT: float = 0.18
const TWIST: float = 0.45
## Somebody put down in full walk has the feet this far apart from the middle, share of a step.
const AHEAD: float = 0.25
## A walk is a steady stride after so many seconds, see borrowing().
const STRIDE_AFTER: float = 2.4
## Metres between two steps in the library's walk and run.
const BORROWED_STEP := Vector2(0.86, 2.0)


class Foot:
	var side: float
	var mode: Mode = Mode.PLANTED
	## Where it stands in the world: the point under the ankle, and its direction.
	var spot := Vector3.ZERO
	var facing: float = 0.0
	## Rise of the ground from heel to toe there, radians.
	var ramp: float = 0.0
	## How far the toes pointed up when the heel touched down.
	var landed: float = 0.0
	## Or down, if it came down in the middle of a step; the heel sinks from there.
	var on_toes: float = 0.0
	## Share of the swing that was over when it left the ground.
	var lifted: float = 0.0
	## Height of that ground, seen from where the body will be by then.
	var meets: float = 0.0
	## Metres it is held above the usual path, so that it does not cut through a slope.
	var lifts: float = 0.0
	## Seconds or share of the current settling step.
	var way: float = 0.0
	## Where in that step it began: a foot already in the air starts later.
	var began: float = 0.0
	## Difference between where it left the ground and the usual path.
	var left_over := Vector3.ZERO
	var tilt_over: float = 0.0
	var yaw_over: float = 0.0
	## The same for its speed, so that it leaves without a jerk.
	var speed_over := Vector3.ZERO
	var turn_over: float = 0.0
	var since: float = 0.0
	var speed := Vector3.ZERO
	var turn_speed: float = 0.0
	## Ground under the swinging foot, between its last and its next place.
	var floor_height: float = 0.0
	## The ground where it will come down, without the jumps of steps and edges.
	var there: float = 0.0
	var ramp_there: float = 0.0
	## After a jump the ankle sinks the last bit to the ground.
	var drop: float = 0.0
	## Braking: where it goes in the world, its direction there, and how long it takes.
	var aim := Vector3.ZERO
	var aim_yaw: float = 0.0
	var takes: float = 0.1
	var flew := Vector3.ZERO
	## The body is so far away that the foot must leave the ground now.
	var torn: bool = false
	# The result, in skeleton space.
	var ankle := Vector3.ZERO
	var tilt: float = 0.0
	var yaw: float = 0.0
	var toes: float = 0.0
	## Small difference of this step: aside, height, length.
	var luck := Vector3.ZERO
	var share: float = 0.0
	## Where it was at the end of a whole movement.
	var lay := Vector3.ZERO
	## It stands where a whole movement left it.
	var kept: bool = false


## Transform of the skeleton in the world, and its inverse.
var place := Transform3D.IDENTITY
var inside := Transform3D.IDENTITY
## func(world point) -> height of the ground; invalid = the flat floor of the figure.
var ground := Callable()
## Velocity in skeleton space, m/s for a person of 1.80 m.
var velocity := Vector3.ZERO
var speed: float = 0.0
var run: float = 0.0
## 0 = left heel touches down, PI = right heel does.
var phase: float = 0.0
var stance: float = 0.62
var step: float = 0.75
## See FigureGait.run_stance.
var run_stance: float = 1.0
## Share of the library's legs, see FigureGait.take_legs.
var borrowed := Vector2.ZERO
## Own rhythm of this person and shorter steps on snow and slopes, 1 = usual.
var step_factor: float = 1.0
## Slope of the ground ahead, radians.
var grade: float = 0.0
## How steep it goes down while running: 0 = level, 0.58 = 30 degrees.
var drop: float = 0.0
var going: bool = false
var feet: Array[Foot] = [Foot.new(), Foot.new()]
## Height of the ground under each foot.
var floors := Vector2.ZERO
## Fully in motion = 1; standing = 0.
var moving: float = 0.0
## How far it is in a steady stride, 0-1.
var _in_stride: float = 0.0
var stand_wide: float = 0.105
## How far the hips are lower than usual, metres.
var low: float = 0.0
## 0-1: wide, uneven steps.
## Seen from afar: a walking foot need not stand to the millimetre.
var coarse: bool = false
var unsteady: float = 0.0
## Direction of walking seen from the body: 1 = ahead, -1 = backwards; and to the right.
var forward: float = 1.0
## The rhythm began anew: after a landing, at the first step. FigureMotion takes note and clears it.
var jumped: bool = false
var aside: float = 0.0

## Where the feet of this person stand.
var stance_of: FigureStance

## Seconds the feet still brake or turn the body instead of walking.
var braced: float = 0.0
## Side to which a body turns over its standing foot: 1 = to the left, 0 = no matter.
var turn_side: float = 0.0

## Which leg is in front in a jump: -1 = the left one.
var air_lead: float = -1.0

var _rng := RandomNumberGenerator.new()
var _first: bool = true
## No leg is so long: the body has been put somewhere else, metres.
const OUT_OF_REACH: float = 3.0
## The same up and down: a standing foot so far off the ground that lies below it now. Without this whoever was put
## a metre higher stayed in the ground up to the chest until the next step.
const OFF_THE_GROUND: float = 0.30
var _delta: float = 0.0
## Seconds in the air; both feet count half.
var _hangs: float = 0.0


func _init(random_seed: int) -> void:
	_rng.seed = random_seed
	stance_of = FigureStance.new(random_seed)
	feet[0].side = -1.0
	feet[1].side = 1.0


## First part of a picture: rhythm and length of the steps.
func advance(delta: float) -> void:
	_delta = delta
	speed = Vector2(velocity.x, velocity.z).length()
	# Nobody walks faster than this for long: above it is a light jog, never half of both.
	run = lerpf(smoothstep(JOG.x, JOG.y, speed), run, exp(-INTO_RUN * delta) if going else 0.0)
	braced = maxf(braced - delta, 0.0)
	if braced == 0.0:
		turn_side = 0.0
	drop = clampf(-tan(grade), 0.0, 0.7) * lerpf(DOWN_JOG, 1.0, smoothstep(3.6, 5.5, speed)) * run * clampf(forward, 0.0, 1.0)
	stance = GaitCurves.stance(speed, run) * lerpf(1.0, run_stance, run) * (1.0 - DOWN_STANCE * drop)
	var way: Vector3 = velocity / maxf(speed, 0.01)
	var soon: float = 1.0 - exp(-10.0 * delta) if going else 1.0
	forward = lerpf(forward, -way.z if speed > STILL else 1.0, soon)
	aside = lerpf(aside, way.x if speed > STILL else 0.0, soon)
	# Backwards in shorter steps; sideways one foot follows the other and they never cross.
	var side: float = aside * aside
	step = GaitCurves.step_length(speed) * step_factor * lerpf(0.80, 1.0, smoothstep(-0.6, 0.2, forward))
	step = lerpf(step, (0.22 + 0.09 * speed) * step_factor, side)
	stance = lerpf(stance, 0.68, side * (1.0 - run))
	stand_wide = 0.092 + 0.035 * low / 0.30 + 0.05 * unsteady
	var walks: bool = speed > STILL and braced == 0.0
	var starts: bool = walks and not going
	going = walks
	moving = move_toward(moving, smoothstep(0.1, 1.1, speed) if braced == 0.0 else 0.0, delta * 5.0)
	_in_stride = minf(move_toward(_in_stride, moving, delta / STRIDE_AFTER), moving)
	if starts:
		_start()
	if going:
		phase = fposmod(phase + TAU * speed / (2.0 * step) * delta, TAU)
	for i: int in 2:
		feet[i].share = fposmod(phase / TAU + _offset(i), 1.0)
	if _first or feet.any(func(foot: Foot) -> bool: return foot.mode == Mode.PLANTED and (foot.spot.distance_to(place.origin) > OUT_OF_REACH or _is_off_the_ground(foot))):
		_first = false
		stand_still()


## Asks for the ground only when the height alone is suspicious: that costs a ray.
func _is_off_the_ground(foot: Foot) -> bool:
	var at: Vector3 = inside * foot.spot
	return absf(at.y) > OFF_THE_GROUND and absf(at.y - floor_at(at)) > OFF_THE_GROUND


## When a foot steps, as a share of the stride. Sideways the leading foot goes
## first and the other one closes up soon after.
func _offset(i: int) -> float:
	return 0.25 * maxf(aside, 0.0) * absf(aside) if i == 0 else 0.5 + 0.25 * maxf(-aside, 0.0) * absf(aside)


## The foot that is further behind makes the first step; sideways the one on that side.
func _start() -> void:
	var way: Vector3 = velocity / maxf(speed, 0.01)
	var behind: int = 0 if feet[0].ankle.dot(way) < feet[1].ankle.dot(way) else 1
	if absf(aside) > SIDEWAYS:
		behind = 1 if aside > 0.0 else 0
	if feet[behind].mode == Mode.SETTLE:
		pass
	elif feet[1 - behind].mode == Mode.SETTLE or feet[1 - behind].mode == Mode.AIR:
		behind = 1 - behind
	phase = fposmod((stance + 0.02 - _offset(behind)) * TAU, TAU)
	jumped = true


## The body stops there or turns back: one foot lands before it, the other one beside it.
## stop: where the body comes to rest, way: where it goes now, both in the world.
func brace(stop: Vector3, way: Vector3, turns: bool) -> void:
	if feet.any(func(foot: Foot) -> bool: return foot.mode == Mode.AIR):
		return
	var share: float = clampf(speed / FULL_RUN, 0.3, 1.0)
	var local: Vector3 = inside.basis * way
	var front: int = 0 if feet[0].ankle.dot(local) > feet[1].ankle.dot(local) else 1
	for i: int in 2:  # whoever flies already lands first
		if feet[i].mode == Mode.SWING and feet[1 - i].mode == Mode.PLANTED:
			front = i
	var right: Vector3 = way.cross(Vector3.UP).normalized()
	var ahead: float = atan2(-way.x, -way.z)
	turn_side = feet[front].side if turns else 0.0
	var first: float = 0.0
	for k: int in 2:
		var foot: Foot = feet[front if k == 0 else 1 - front]
		foot.mode = Mode.BRACE
		foot.spot = place * foot.ankle
		foot.facing = place.basis.get_euler().y + foot.yaw
		foot.tilt_over = foot.tilt
		foot.flew = place.basis * (foot.speed + velocity)
		var far: float = BRACE_AHEAD * share if k == 0 else -(BRACE_BEHIND.y if turns else BRACE_BEHIND.x)
		foot.aim = stop + way * far + right * foot.side * (0.055 if turns else stand_wide)
		foot.aim_yaw = ahead + (turn_side * (0.9 if k == 0 else 1.5) if turns else -foot.side * 0.12)
		foot.takes = clampf(Vector2(foot.aim.x - foot.spot.x, foot.aim.z - foot.spot.z).length() / BRACE_FAST, BRACE_SECONDS.x, BRACE_SECONDS.y) * (1.0 if k == 0 else 1.25)
		foot.way = 0.0 if k == 0 else -first * 0.65 / foot.takes
		first = foot.takes
	braced = first * 2.4 + 0.10


## On with walking; a foot that still flies finds its place in the next step.
func unbrace() -> void:
	if braced == 0.0:
		return
	braced = 0.0
	turn_side = 0.0
	for foot: Foot in feet:
		if foot.mode == Mode.BRACE:
			_to_stand(foot)


## Both feet to their places at once.
func stand_still() -> void:
	moving = smoothstep(0.1, 1.1, speed)
	_in_stride = moving
	for foot: Foot in feet:
		# Put down in full walk: one foot ahead, the other behind.
		var at: Vector3 = _stand(foot) - velocity / maxf(speed, 0.01) * foot.side * step * AHEAD * moving
		_plant(foot, at, stance_of.toes(foot.side))
		foot.ankle = at + Vector3.UP * ANKLE
		foot.tilt = 0.0
	going = false


## Back from a whole movement: a foot that is on the ground stays there.
func resume() -> void:
	for foot: Foot in feet:
		var goal: Vector3 = _stand(foot)
		if foot.lay.y - floor_at(foot.lay) < ANKLE + 0.10 and Vector2(foot.lay.x - goal.x, foot.lay.z - goal.z).length() < 0.5:
			_plant(foot, foot.lay, foot.yaw)
			foot.ankle = foot.lay
			foot.kept = true


## Where a foot stands when nobody walks.
func _stand(foot: Foot) -> Vector3:
	return stance_of.foot(foot.side, stand_wide)


func floor_at(p: Vector3) -> float:
	if not ground.is_valid():
		return 0.0
	# Holes and walls do not count, but an even slope goes on: a long step ends far below.
	var even: float = clampf(-tan(grade) * p.z, -LONG_FALL, LONG_FALL)
	return clampf((inside * Vector3((place * p).x, ground.call(place * p), (place * p).z)).y, minf(even - SLOPE_ROOM, -0.45), maxf(even + SLOPE_ROOM, 0.45))


func _plant(foot: Foot, at: Vector3, yaw: float) -> void:
	var swung: bool = foot.mode == Mode.SWING
	foot.kept = false
	foot.mode = Mode.PLANTED
	at.y = floor_at(at)
	var ahead := Vector3(-sin(yaw), 0, -cos(yaw))
	foot.ramp = 0.0
	if ground.is_valid():
		foot.ramp = _ramp_at(at, ahead)
	foot.landed = maxf(foot.tilt - foot.ramp, 0.0) if swung else 0.0
	foot.on_toes = minf(foot.tilt - foot.ramp, 0.0) if swung else 0.0
	foot.spot = place * at
	foot.facing = yaw + place.basis.get_euler().y
	foot.luck = Vector3(_rng.randf_range(-0.012, 0.012) * (1.0 + 4.0 * unsteady), _rng.randf_range(-0.012, 0.014), _rng.randf_range(-0.025, 0.025) * (1.0 + 7.0 * unsteady))


## Rise of the ground below a foot, radians. On the edge of a step the foot stays level.
func _ramp_at(at: Vector3, ahead: Vector3) -> float:
	var before: float = (floor_at(at + ahead * 0.12) - at.y) / 0.12
	var behind: float = (at.y - floor_at(at - ahead * 0.06)) / 0.06
	if before * behind <= 0.0:
		return 0.0
	return atan(before if absf(before) < absf(behind) else behind)


func leave_ground() -> void:
	_hangs = 0.0
	air_lead = -1.0 if feet[0].ankle.z < feet[1].ankle.z else 1.0
	braced = 0.0
	turn_side = 0.0
	for foot: Foot in feet:
		foot.mode = Mode.AIR


func land(strength: float) -> void:
	var way: Vector3 = velocity / maxf(speed, 0.01)
	var front: int = 0 if feet[0].ankle.dot(way) > feet[1].ankle.dot(way) else 1
	for foot: Foot in feet:
		var high: float = foot.ankle.y
		_plant(foot, Vector3(foot.ankle.x, 0, foot.ankle.z), foot.yaw)
		foot.drop = clampf(high - (inside * foot.spot).y - ANKLE, 0.0, 0.2)
		touched.emit(foot.side < 0.0, speed, maxf(strength, 0.05))
	if going:
		# On with the leg in front; the other one swings through.
		phase = fposmod((0.01 - 0.5 * front) * TAU, TAU)
		jumped = true
		for i: int in 2:
			feet[i].share = fposmod(phase / TAU + _offset(i), 1.0)


## Second part: where the ankles are, for the pelvis of this picture.
## hips: the two hip joints. rising: upward speed in the air.
func step_on(delta: float, hips: Array[Vector3], rising: float) -> void:
	for i: int in 2:
		var foot: Foot = feet[i]
		var other: Foot = feet[1 - i]
		var ankle_before: Vector3 = foot.ankle
		var tilt_before: float = foot.tilt
		match foot.mode:
			Mode.PLANTED:
				_turn_on_ball(foot)
				_roll(foot, hips[i])
				if going:
					if foot.share >= stance * 0.97 or foot.torn or forward > 0.5 and foot.share > stance * 0.6 and foot.tilt - foot.ramp < _leaving() - 0.10:
						# It leaves with the swing it had, not where the stretched leg pulled it.
						foot.ankle = ankle_before + foot.speed * delta
						foot.tilt = tilt_before + foot.turn_speed * delta
						foot.ankle = hips[i] + (foot.ankle - hips[i]).limit_length(REACH * lerpf(0.997, 0.982, run))
						_lift(foot, hips[i])
				elif braced > 0.0:
					pass  # it carries the body until that has stopped or turned
				elif other.mode == Mode.PLANTED or foot.ankle.distance_to(hips[i]) > REACH + 0.004:
					_step_if_needed(foot, other)
			Mode.SWING:
				if not going:
					_to_stand(foot)
					_settle(foot, delta, hips[i])
				elif foot.share < 0.5 and (foot.share < stance * 0.3 or foot.share < stance * 0.8 and foot.since > STAYS_UP):
					var down: Vector3 = ankle_before + foot.speed * delta
					if absf(aside) > SIDEWAYS:
						down = _touch_down(foot, hips[i], delta)
					_plant(foot, _on_its_step(foot), foot.yaw)
					touched.emit(foot.side < 0.0, speed, 0.0)
					foot.drop = 0.0
					_roll(foot, hips[i])
					# The ankle lies ahead of the point the heel turns on: put the heel where it came down.
					foot.spot += place.basis * Vector3(down.x - foot.ankle.x, 0, down.z - foot.ankle.z)
					_roll(foot, hips[i])
					foot.drop = clampf(ankle_before.y - foot.ankle.y - 0.006, 0.0, 0.2)
					foot.ankle.y += foot.drop
				else:
					foot.share = maxf(foot.share, stance)
					_swing(foot, hips[i])
			Mode.SETTLE:
				if going and foot.share > stance:
					_lift(foot, hips[i])
					_swing(foot, hips[i])
				else:
					_settle(foot, delta, hips[i])
			Mode.BRACE:
				if braced == 0.0:
					_to_stand(foot)
					_settle(foot, delta, hips[i])
				else:
					_catch(foot, delta, hips[i])
			Mode.AIR:
				_hang(foot, hips[i], rising, delta)
		if delta > 0.0:
			foot.speed = ((foot.ankle - ankle_before) / delta).limit_length(9.0)
			foot.turn_speed = clampf((foot.tilt - tilt_before) / delta, -12.0, 12.0)


## Close to the edge of a step the foot stands on the step it aimed at, not on the next one,
## a hand's breadth higher or lower.
func _on_its_step(foot: Foot) -> Vector3:
	var at := Vector3(foot.ankle.x, 0, foot.ankle.z)
	var way: Vector3 = Vector3(velocity.x, 0, velocity.z) / maxf(speed, 0.01)
	for off: float in EDGE_NEAR:
		if absf(floor_at(at + way * off) - foot.there) < 0.05:
			return at + way * off
	return at


## Where a side step stands. The foot flies so fast that it matters when within this picture
## it touched the ground: since then it stands and the body moves on.
func _touch_down(foot: Foot, hip: Vector3, delta: float) -> Vector3:
	var stood: float = minf(foot.share * 2.0 * step / maxf(speed, 0.01), delta)
	var share: float = foot.share
	foot.share = 0.9999
	_swing(foot, hip)
	foot.share = share
	return foot.ankle - velocity * stood


## On a slope that bends, the line from step to step cuts through the ground: so much higher
## heel and ball have to be. Not over steps, there the foot rises before it is there.
func _over_slope(foot: Foot, ankle: Vector3) -> float:
	var deep: float = 0.0
	if ground.is_valid() and not coarse:
		var lies := Basis(Vector3.UP, foot.yaw) * Basis(Vector3.RIGHT, foot.tilt)
		var heel: Vector3 = ankle + lies * HEEL
		var ball: Vector3 = ankle + lies * BALL
		deep = minf(maxf(floor_at(heel) - heel.y, floor_at(ball) - ball.y), MOST_LIFT)
		if deep <= 0.0 or _has_step(heel, ball):
			deep = 0.0
	foot.lifts = lerpf(foot.lifts, deep, 1.0 - exp(-(LIFTS.x if deep > foot.lifts else LIFTS.y) * _delta))
	return foot.lifts


## Is there an edge under the foot or close before and behind it, not an even slope?
func _has_step(heel: Vector3, ball: Vector3) -> bool:
	var piece: Vector3 = (ball - heel) * 0.5
	var before: float = floor_at(heel - piece * 2.0)
	for k: int in range(-1, 5):
		var here: float = floor_at(heel + piece * k)
		if absf(here - before) > STEEPEST * Vector2(piece.x, piece.z).length():
			return true
		before = here
	return false


## Hip, knee and ankle of the usual path, as a point below the hip.
func _path(foot: Foot, hip: Vector3, share: float) -> Vector3:
	var angles: Vector3 = _angles(share)
	var ahead: float = THIGH * sin(angles.x) + SHIN * sin(angles.x - angles.y)
	var down: float = THIGH * cos(angles.x) + SHIN * cos(angles.x - angles.y)
	if ahead > 0.0:  # careful downhill
		ahead *= 1.0 - 0.75 * clampf(-grade, 0.0, 0.6)
	var way: Vector3 = Vector3(velocity.x, 0, velocity.z) / maxf(speed, 0.01)
	var narrow: float = foot.side * (lerpf(0.082, 0.045, run) + 0.02 * low / 0.30 + 0.065 * unsteady) + foot.luck.x
	# Walking backwards or aside the foot follows the body, not the toes.
	return Vector3(narrow * absf(way.z) + foot.side * 0.135 * (1.0 - absf(way.z)), hip.y + low - down, hip.z) + way * ahead * (1.0 + foot.luck.z)


## A borrowed movement only knows a steady stride on level ground, the way ahead and an
## upright body, 0-1. The first steps after standing are our own.
func borrowing() -> float:
	return smoothstep(0.0, 1.0, _in_stride) * suits()


## The same for the arms, which take part from the first step on.
func suits() -> float:
	return clampf(forward, 0.0, 1.0) * (1.0 - smoothstep(0.10, 0.35, absf(grade))) * (1.0 - smoothstep(0.0, 0.15, low))


func _angles(share: float) -> Vector3:
	var angles: Vector3 = GaitCurves.legs(share, stance, run)
	# Short steps need less swing.
	var size: float = clampf(step / lerpf(0.86, 1.75, run), 0.25, 1.15)
	angles.x = 0.16 + (angles.x - 0.16) * size
	angles.y *= lerpf(1.0, size, 0.55)
	var share_of_it: float = lerpf(borrowed.x, borrowed.y, run) * borrowing()
	if share_of_it > 0.0:
		var leg: Vector3 = GaitTable.leg(share, stance, run)
		var long: float = clampf(step / lerpf(BORROWED_STEP.x, BORROWED_STEP.y, run), 0.25, 1.25)
		var theirs := Vector3(0.16 + (leg.x - 0.16) * long, leg.y * lerpf(1.0, long, 0.55), leg.z)
		angles = angles.lerp(theirs, share_of_it)
	return angles


## Lift of the heel at which a foot has to leave the ground. The borrowed walk is a slow one
## with a low heel; in our longer steps the foot stays as long as in our own movement.
func _leaving() -> float:
	var usual: float = _tilt(stance)
	if borrowed == Vector2.ZERO:
		return usual
	var kept: Vector2 = borrowed
	borrowed = Vector2.ZERO
	var own: float = _tilt(stance)
	borrowed = kept
	return minf(usual, own)


func _tilt(share: float) -> float:
	var angles: Vector3 = _angles(share)
	var tilt: float = angles.x - angles.y + angles.z
	# Heel first only when walking ahead, and hardly when sneaking.
	return tilt * (1.12 if tilt < 0.0 else 1.0) * clampf(forward, 0.0, 1.0) * (1.0 - 1.5 * low)


## The standing foot: heel down, flat, then up onto the toes.
func _roll(foot: Foot, hip: Vector3) -> void:
	var at: Vector3 = inside * foot.spot
	foot.yaw = angle_difference(place.basis.get_euler().y, foot.facing)
	var turned := Basis(Vector3.UP, foot.yaw)
	var tilt: float = 0.0
	if going:
		tilt = _tilt(foot.share)
		if foot.share < stance * 0.35:
			# On the heel only until the sole has come down.
			foot.on_toes *= exp(-18.0 * _delta)
			tilt = foot.landed * smoothstep(0.13, 0.0, foot.share) + foot.on_toes
		else:
			tilt = minf(tilt, 0.0) * smoothstep(0.30, 0.55, foot.share / stance) * moving
	else:
		tilt = lerpf(foot.tilt - foot.ramp, 0.0, 1.0 - exp(-13.0 * _delta))
	var ankle: Vector3 = _over(at, turned, tilt, foot.ramp)
	# The body is already further than the leg is long: up onto the toes.
	# In a run the knee never stretches completely.
	var long: float = REACH * lerpf(0.997, 0.982, run)
	if braced > 0.0 and at.z < hip.z or going and foot.share < stance * 0.3:  # it takes the weight: the hips sink instead
		ankle = hip + (ankle - hip).limit_length(long)
	elif tilt <= 0.0 and ankle.distance_to(hip) > long:
		var usual: float = tilt
		var enough: float = tilt - 0.9
		for i: int in 5 if coarse and going else 9:
			var middle: float = (tilt + enough) * 0.5
			if _over(at, turned, middle, foot.ramp).distance_to(hip) > long:
				tilt = middle
			else:
				enough = middle
		foot.torn = _over(at, turned, enough, foot.ramp).distance_to(hip) > long + 0.004
		tilt = maxf(enough, minf(foot.tilt - foot.ramp, usual) - HEEL_FAST * _delta)
		ankle = _over(at, turned, tilt, foot.ramp)
		ankle = hip + (ankle - hip).limit_length(long + 0.004)
	foot.drop *= exp(-26.0 * _delta)
	foot.ankle = ankle + Vector3.UP * foot.drop
	foot.tilt = tilt + foot.ramp
	foot.toes = maxf(-tilt, 0.0)


## Ankle over a planted foot, turned on its heel or on its ball.
func _over(at: Vector3, turned: Basis, tilt: float, ramp: float) -> Vector3:
	var lying := turned * Basis(Vector3.RIGHT, ramp)
	var pivot: Vector3 = HEEL if tilt > 0.0 else BALL
	return at + lying * (Vector3.UP * ANKLE + pivot - Basis(Vector3.RIGHT, tilt) * pivot)


func _lift(foot: Foot, hip: Vector3) -> void:
	foot.mode = Mode.SWING
	foot.share = maxf(foot.share, stance)
	foot.lifted = (foot.share - stance) / (1.0 - stance)
	foot.floor_height = (inside * foot.spot).y
	foot.torn = false
	_remember(foot, _path(foot, hip, foot.share), _tilt(foot.share), 0.0)
	# Speeds of the usual path here.
	var next: float = minf(foot.share + 0.01, 1.0)
	var rate: float = speed / (2.0 * step) / 0.01
	foot.speed_over = foot.speed - (_path(foot, hip, next) - _path(foot, hip, foot.share)) * rate
	foot.turn_over = foot.turn_speed - (_tilt(next) - _tilt(foot.share)) * rate
	foot.since = 0.0


func _remember(foot: Foot, usual: Vector3, tilt: float, yaw: float) -> void:
	foot.left_over = foot.ankle - usual
	foot.tilt_over = foot.tilt - tilt
	foot.yaw_over = angle_difference(yaw, foot.yaw)


func _swing(foot: Foot, hip: Vector3) -> void:
	var u: float = clampf((foot.share - stance) / (1.0 - stance), 0.0, 1.0)
	# Lifted late, as after a jump, it still takes its time to leave the ground.
	var gone_by: float = clampf((u - foot.lifted) / (1.0 - minf(foot.lifted, 0.7)), 0.0, 1.0)
	var old: float = 1.0 - smoothstep(0.0, 0.85, gone_by)
	foot.since += _delta
	var fading: float = exp(-foot.since * 14.0) * foot.since
	var ankle: Vector3 = _path(foot, hip, foot.share) + (foot.left_over + foot.speed_over * fading) * old
	foot.tilt = _tilt(foot.share) + (foot.tilt_over + foot.turn_over * fading) * old
	foot.tilt -= _tilt(0.9999) * 0.55 * run * smoothstep(0.55, 1.0, u)
	foot.yaw = foot.yaw_over * old - foot.side * lerpf(0.12, 0.05, run) * (1.0 - old)
	# The foot comes down exactly on the ground that lies there.
	var end: Vector3 = _path(foot, hip, 0.9999)
	var level: float = grade
	# There it will come down when the body has moved on.
	var left: float = (1.0 - u) * (1.0 - stance) * 2.0 * step
	var there: float = 0.0
	foot.floor_height = 0.0
	if ground.is_valid():
		var way: Vector3 = Vector3(velocity.x, 0, velocity.z) / maxf(speed, 0.01)
		there = floor_at(end + way * left)
		foot.there = there if foot.since <= _delta else lerpf(foot.there, there, maxf(1.0 - exp(-22.0 * _delta), smoothstep(0.75, 1.0, u)))
		there = foot.there
		if not coarse:
			var at: Vector3 = end + way * left
			at.y = floor_at(at)
			var ramp: float = _ramp_at(at, way)
			foot.ramp_there = ramp if foot.since <= _delta else lerpf(foot.ramp_there, ramp, 1.0 - exp(-16.0 * _delta))
			level = foot.ramp_there
		var from: Vector3 = inside * foot.spot
		var gone: float = clampf((ankle - from).dot(way) / maxf((end + way * left - from).dot(way), 0.1), 0.0, 1.0)
		# Up a step the foot rises before it is there.
		foot.floor_height = lerpf(from.y, there, maxf(gone, smoothstep(0.0, 0.6, u)) if there > from.y else gone)
	foot.tilt += level * smoothstep(0.35, 0.95, u)
	var landing: float = _tilt(0.9999) * lerpf(1.0, 0.45, run) + level
	# The body will have climbed or sunk too by then; the heel comes down first.
	there -= tan(grade) * left
	foot.meets = there
	there -= tan(level) * 0.052
	var needed: float = there + (-(Basis(Vector3.RIGHT, landing) * HEEL)).y if landing > level else there + ANKLE
	var near: float = smoothstep(0.25, 1.0, u)
	ankle.y += (needed - end.y) * near + foot.luck.y * sin(PI * u)
	ankle.y = lerpf(ankle.y, needed, smoothstep(0.80, 1.0, u))
	# A runner's foot is already on its way back when it comes down.
	if run > 0.0:
		var way_on: Vector3 = Vector3(velocity.x, 0, velocity.z) / maxf(speed, 0.01)
		var reached: float = (ankle - hip).dot(way_on)
		var wanted: float = RUN_LANDS + DOWN_LANDS * drop + RUN_REACHES * (1.0 - exp(-4.3 * left))
		ankle += way_on * (wanted - reached) * run * smoothstep(0.62, 0.92, u)
	# Heel and toes stay clear of the ground.
	var below: float = foot.floor_height
	var tip: float = minf((Basis(Vector3.RIGHT, foot.tilt) * HEEL).y, (Basis(Vector3.RIGHT, foot.tilt) * Vector3(0, -0.09, -0.15)).y if foot.tilt < 0.0 else 0.0)
	var free: float = below + 0.014 * sin(PI * u) * (1.0 - u) - tip
	ankle.y = maxf(ankle.y, lerpf(ankle.y, free, smoothstep(0.0, 0.2 + 0.16 * smoothstep(0.02, 0.12, absf(foot.there - (inside * foot.spot).y)), gone_by)))
	ankle.y += _over_slope(foot, ankle)
	# A leg cannot step further than it is long.
	ankle.y = maxf(ankle.y, hip.y - REACH * 0.985)
	var out := Vector3(ankle.x - hip.x, 0, ankle.z - hip.z)
	var most: float = sqrt(maxf(pow(REACH * lerpf(0.991, 0.982, run), 2.0) - pow(hip.y - ankle.y, 2.0), 0.0))
	var far: float = out.length()
	if far > most * 0.88:  # gently, so that the knee does not stop with a jerk
		# Right after leaving the ground it is still stretched.
		out *= lerpf(minf(most / far, 1.0), most * (1.0 - 0.12 * exp((0.88 - far / most) / 0.12)) / far, smoothstep(0.0, 0.5, u))
		ankle = Vector3(hip.x + out.x, ankle.y, hip.z + out.z)
	foot.ankle = ankle
	foot.toes = maxf(-foot.tilt, 0.0) * old * 0.7


## From the air to where it stands when nobody walks.
func _to_stand(foot: Foot) -> void:
	foot.mode = Mode.SETTLE
	foot.way = 0.25
	foot.began = 0.25
	_remember(foot, _stand(foot) + Vector3.UP * ANKLE, 0.0, 0.0)
	foot.speed_over = foot.speed
	foot.turn_over = foot.turn_speed
	foot.since = 0.0


## The foot flies to the place where it brakes the body.
func _catch(foot: Foot, delta: float, hip: Vector3) -> void:
	foot.way += delta / foot.takes
	var t: float = clampf(foot.way, 0.0, 1.0)
	var goal: Vector3 = inside * foot.aim
	goal.y = floor_at(goal) + ANKLE
	# On from the swing it had, ending softly.
	var on: Vector3 = inside.basis * foot.flew * foot.takes * t * (1.0 - t) * (1.0 - t)
	var ankle: Vector3 = (inside * foot.spot).lerp(goal, smoothstep(0.0, 1.0, t)) + on.limit_length(0.25)
	ankle.y = maxf(ankle.y + 0.04 * sin(PI * t), goal.y)
	foot.ankle = hip + soft_reach(ankle - hip)
	foot.tilt = lerpf(foot.tilt_over, 0.0, smoothstep(0.0, 1.0, t))
	foot.yaw = angle_difference(place.basis.get_euler().y, lerp_angle(foot.facing, foot.aim_yaw, smoothstep(0.0, 1.0, t)))
	foot.toes = maxf(-foot.tilt, 0.0) * 0.7
	if t >= 1.0:
		_plant(foot, Vector3(foot.ankle.x, 0.0, foot.ankle.z), foot.yaw)
		foot.landed = 0.0
		foot.drop = clampf(foot.ankle.y - goal.y, 0.0, 0.2)
		touched.emit(foot.side < 0.0, maxf(speed, 2.0), 0.0)


## From the hip to an ankle: near its full length a leg stretches ever more slowly, it does
## not snap straight.
static func soft_reach(way: Vector3) -> Vector3:
	var far: float = way.length() / REACH
	if far < SOFT_FROM:
		return way
	var most: float = 0.99 - SOFT_FROM
	return way / far * (SOFT_FROM + most * (1.0 - exp((SOFT_FROM - far) / most)))


## The body turns over a standing foot: beyond a comfortable angle it turns along on its ball.
func _turn_on_ball(foot: Foot) -> void:
	var off: float = angle_difference(foot.facing, place.basis.get_euler().y + stance_of.toes(foot.side))
	if absf(off) < TWIST:
		return
	var much: float = (off - signf(off) * TWIST) * (1.0 - exp(-20.0 * _delta))
	var ball: Vector3 = foot.spot + Basis(Vector3.UP, foot.facing) * Vector3(BALL.x, 0.0, BALL.z)
	foot.facing += much
	foot.spot = ball - Basis(Vector3.UP, foot.facing) * Vector3(BALL.x, 0.0, BALL.z)


## A small step to a better stand.
func _step_if_needed(foot: Foot, other: Foot) -> void:
	var at: Vector3 = inside * foot.spot
	var goal: Vector3 = _stand(foot)
	var off: float = Vector2(at.x - goal.x, at.z - goal.z).length() / 0.12
	var turned: float = absf(angle_difference(foot.yaw, stance_of.toes(foot.side))) / 0.50
	var there: Vector3 = inside * other.spot
	var other_goal: Vector3 = _stand(other)
	var other_off: float = maxf(Vector2(there.x - other_goal.x, there.z - other_goal.z).length() / 0.12, absf(angle_difference(other.yaw, stance_of.toes(other.side))) / 0.50)
	if maxf(off, turned) > 1.0 and maxf(off, turned) >= other_off:
		foot.mode = Mode.SETTLE
		foot.way = 0.0
		foot.began = 0.0
		_remember(foot, goal + Vector3.UP * ANKLE, 0.0, 0.0)
		foot.speed_over = Vector3.ZERO
		foot.turn_over = 0.0


func _settle(foot: Foot, delta: float, hip: Vector3) -> void:
	foot.way += delta / SETTLE_SECONDS
	var t: float = minf(foot.way, 1.0)
	var old: float = 1.0 - smoothstep(foot.began, 1.0, t)
	var rise: float = pow(sin(PI * t), 2.0) * smoothstep(foot.began, foot.began + 0.3, t)
	var goal: Vector3 = _stand(foot)
	foot.since += delta
	var fading: float = exp(-foot.since * 14.0) * foot.since
	foot.floor_height = floor_at(goal)
	var ankle: Vector3 = goal + Vector3.UP * ANKLE + (foot.left_over + foot.speed_over * fading) * old
	var far: float = clampf(Vector2(foot.left_over.x, foot.left_over.z).length() * 0.22 + 0.025, 0.03, 0.09)
	ankle.y = maxf(ankle.y, foot.floor_height + ANKLE + far * rise)
	foot.tilt = (foot.tilt_over + foot.turn_over * fading) * old + 0.12 * rise
	foot.yaw = foot.yaw_over * old + stance_of.toes(foot.side) * (1.0 - old)
	foot.toes = maxf(-foot.tilt, 0.0) * old
	if ankle.distance_to(hip) > REACH:
		ankle = hip + (ankle - hip).normalized() * REACH
	foot.ankle = ankle
	if t >= 1.0:
		_plant(foot, goal, foot.yaw)
		touched.emit(foot.side < 0.0, 0.3, 0.0)


## In the air: stretched behind from the push, then drawn up, then reaching down.
func _hang(foot: Foot, hip: Vector3, rising: float, delta: float) -> void:
	var up: float = smoothstep(4.2, 1.2, rising)
	var down: float = smoothstep(0.5, -3.5, rising)
	var lead: float = -1.0 if foot.side == air_lead else 1.0
	var fast: float = clampf(speed / 4.0, 0.0, 1.0)
	var pushed := Vector3(foot.side * 0.09, -0.80, 0.16 + 0.16 * lead * fast)
	# The knee in front comes up high, the other leg stays stretched behind.
	var drawn := Vector3(foot.side * 0.10, lerpf(-0.60, -0.50 if lead < 0.0 else -0.66, fast), 0.02 + (0.10 + 0.30 * fast) * lead)
	var reaching := Vector3(foot.side * 0.11, -0.745, -0.12 + (0.05 + 0.16 * fast) * lead)
	# A runner pulls the feet back just before they touch.
	reaching.z += 0.25 * fast * smoothstep(-3.2, -4.3, rising)
	var goal: Vector3 = hip * Vector3(0, 1, 1) + pushed.lerp(drawn, up).lerp(reaching, down)
	_hangs += delta * 0.5
	var k: float = 1.0 - exp(-lerpf(HANG_RATE.x, HANG_RATE.y, smoothstep(0.0, HANG_SOFT, _hangs)) * delta)
	foot.ankle = foot.ankle.lerp(goal, k)
	foot.tilt = lerpf(foot.tilt, lerpf(lerpf(-0.95, -0.45, up), -0.08, down), k)
	foot.yaw = lerp_angle(foot.yaw, -foot.side * 0.1, k)
	foot.toes = lerpf(foot.toes, 0.0, k)
	foot.ankle.y = maxf(foot.ankle.y, floor_at(foot.ankle) + ANKLE)
