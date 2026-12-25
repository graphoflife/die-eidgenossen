class_name FigureFeet
extends RefCounted
## Walks: plants the feet on the real ground, rolls them from heel to toes,
## swings them forward like people do, takes small steps while turning or
## stopping. Works in the space of the skeleton; planted feet stay where they
## are in the world. FigureMotion asks for the legs after moving the pelvis.

## A foot touches the ground. speed in m/s; landing: 0 = a step, up to 1 = after a high jump.
signal touched(left: bool, speed: float, landing: float)

enum Mode {PLANTED, SWING, SETTLE, AIR, SEATED}

const THIGH: float = 0.415
const SHIN: float = 0.405
const REACH: float = (THIGH + SHIN) * 0.997
const ANKLE: float = 0.09
## From the ankle to the heel's edge and to the ball of the foot.
const HEEL := Vector3(0, -0.09, 0.052)
const BALL := Vector3(0, -0.064, -0.125)
## Slower than this counts as standing, m/s.
const STILL: float = 0.22
const SETTLE_SECONDS: float = 0.34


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
	## After a jump the ankle sinks the last bit to the ground.
	var drop: float = 0.0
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
## Own rhythm of this person and shorter steps on snow and slopes, 1 = usual.
var step_factor: float = 1.0
## Slope of the ground ahead, radians.
var grade: float = 0.0
var going: bool = false
var feet: Array[Foot] = [Foot.new(), Foot.new()]
## Height of the ground under each foot.
var floors := Vector2.ZERO
## Fully in motion = 1; standing = 0.
var moving: float = 0.0
var stand_wide: float = 0.105
## How far the hips are lower than usual, metres.
var low: float = 0.0
## 0-1: wide, uneven steps.
var unsteady: float = 0.0
## Direction of walking seen from the body: 1 = ahead, -1 = backwards; and to the right.
var forward: float = 1.0
var aside: float = 0.0

var _rng := RandomNumberGenerator.new()
var _first: bool = true
## No leg is so long: the body has been put somewhere else, metres.
const OUT_OF_REACH: float = 3.0
var _delta: float = 0.0


func _init(random_seed: int) -> void:
	_rng.seed = random_seed
	feet[0].side = -1.0
	feet[1].side = 1.0


## First part of a picture: rhythm and length of the steps.
func advance(delta: float) -> void:
	_delta = delta
	speed = Vector2(velocity.x, velocity.z).length()
	run = smoothstep(2.7, 3.9, speed)
	stance = GaitCurves.stance(speed, run)
	var way: Vector3 = velocity / maxf(speed, 0.01)
	var soon: float = 1.0 - exp(-10.0 * delta) if going else 1.0
	forward = lerpf(forward, -way.z if speed > STILL else 1.0, soon)
	aside = lerpf(aside, way.x if speed > STILL else 0.0, soon)
	# Backwards in shorter steps; sideways one foot follows the other and they never cross.
	var side: float = aside * aside
	step = GaitCurves.step_length(speed) * step_factor * lerpf(0.80, 1.0, smoothstep(-0.6, 0.2, forward))
	step = lerpf(step, (0.22 + 0.09 * speed) * step_factor, side)
	stance = lerpf(stance, 0.74, side * (1.0 - run))
	stand_wide = 0.105 + 0.035 * low / 0.30 + 0.05 * unsteady
	var starts: bool = speed > STILL and not going
	going = speed > STILL
	moving = move_toward(moving, smoothstep(0.1, 1.1, speed), delta * 5.0)
	if starts:
		_start()
	if going:
		phase = fposmod(phase + TAU * speed / (2.0 * step) * delta, TAU)
	for i: int in 2:
		feet[i].share = fposmod(phase / TAU + _offset(i), 1.0)
	if _first or feet.any(func(foot: Foot) -> bool: return foot.mode == Mode.PLANTED and foot.spot.distance_to(place.origin) > OUT_OF_REACH):
		_first = false
		stand_still()


## When a foot steps, as a share of the stride. Sideways the leading foot goes
## first and the other one closes up soon after.
func _offset(i: int) -> float:
	return 0.25 * maxf(aside, 0.0) * absf(aside) if i == 0 else 0.5 + 0.25 * maxf(-aside, 0.0) * absf(aside)


## The foot that is further behind makes the first step.
func _start() -> void:
	var way: Vector3 = velocity / maxf(speed, 0.01)
	var behind: int = 0 if feet[0].ankle.dot(way) < feet[1].ankle.dot(way) else 1
	if feet[behind].mode == Mode.SETTLE:
		pass
	elif feet[1 - behind].mode == Mode.SETTLE or feet[1 - behind].mode == Mode.AIR:
		behind = 1 - behind
	phase = fposmod((stance + 0.02 - 0.5 * behind) * TAU, TAU)


## Both feet under the body at once.
func stand_still() -> void:
	for foot: Foot in feet:
		_plant(foot, _stand(foot), -foot.side * (0.17 if foot.side < 0.0 else 0.24))
		foot.ankle = _stand(foot) + Vector3.UP * ANKLE
		foot.tilt = 0.0
	moving = smoothstep(0.1, 1.1, speed)
	going = false


## Where a foot stands when nobody walks.
func _stand(foot: Foot) -> Vector3:
	return Vector3(foot.side * stand_wide, 0.0, -0.035 if foot.side < 0.0 else 0.045)


func floor_at(p: Vector3) -> float:
	if not ground.is_valid():
		return 0.0
	return clampf((inside * Vector3((place * p).x, ground.call(place * p), (place * p).z)).y, -0.45, 0.45)


func _plant(foot: Foot, at: Vector3, yaw: float) -> void:
	var swung: bool = foot.mode == Mode.SWING
	foot.mode = Mode.PLANTED
	at.y = floor_at(at)
	var ahead := Vector3(-sin(yaw), 0, -cos(yaw))
	foot.ramp = 0.0
	if ground.is_valid():
		# On the edge of a step the foot stays level.
		var before: float = (floor_at(at + ahead * 0.12) - at.y) / 0.12
		var behind: float = (at.y - floor_at(at - ahead * 0.06)) / 0.06
		if before * behind > 0.0:
			foot.ramp = atan(before if absf(before) < absf(behind) else behind)
	foot.landed = maxf(foot.tilt - foot.ramp, 0.0) if swung else 0.0
	foot.spot = place * at
	foot.facing = yaw + place.basis.get_euler().y
	foot.luck = Vector3(_rng.randf_range(-0.012, 0.012) * (1.0 + 4.0 * unsteady), _rng.randf_range(-0.012, 0.014), _rng.randf_range(-0.025, 0.025) * (1.0 + 7.0 * unsteady))


func leave_ground() -> void:
	for foot: Foot in feet:
		foot.mode = Mode.AIR


func land(strength: float) -> void:
	for foot: Foot in feet:
		var high: float = foot.ankle.y
		_plant(foot, Vector3(foot.ankle.x, 0, foot.ankle.z), foot.yaw)
		foot.drop = clampf(high - (inside * foot.spot).y - ANKLE, 0.0, 0.2)
		touched.emit(foot.side < 0.0, speed, maxf(strength, 0.05))
	if going:
		# On with the leg in front; the other one swings through.
		var way: Vector3 = velocity / maxf(speed, 0.01)
		var front: int = 0 if feet[0].ankle.dot(way) > feet[1].ankle.dot(way) else 1
		phase = fposmod((0.05 - 0.5 * front) * TAU, TAU)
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
				_roll(foot, hips[i])
				if going:
					if foot.share >= stance * 0.97 or foot.torn or forward > 0.5 and foot.share > stance * 0.6 and foot.tilt - foot.ramp < _tilt(stance) - 0.10:
						# It leaves with the swing it had, not where the stretched leg pulled it.
						foot.ankle = ankle_before + foot.speed * delta
						foot.tilt = tilt_before + foot.turn_speed * delta
						foot.ankle = hips[i] + (foot.ankle - hips[i]).limit_length(REACH * lerpf(0.997, 0.982, run))
						_lift(foot, hips[i])
				elif other.mode == Mode.PLANTED or foot.ankle.distance_to(hips[i]) > REACH + 0.004:
					_step_if_needed(foot, other)
			Mode.SWING:
				if not going:
					foot.mode = Mode.SETTLE
					foot.way = 0.25
					foot.began = 0.25
					_remember(foot, _stand(foot) + Vector3.UP * ANKLE, 0.0, 0.0)
					foot.speed_over = foot.speed
					foot.turn_over = foot.turn_speed
					foot.since = 0.0
					_settle(foot, delta, hips[i])
				elif foot.share < stance and foot.share < 0.5:
					_plant(foot, Vector3(foot.ankle.x, 0, foot.ankle.z), foot.yaw)
					touched.emit(foot.side < 0.0, speed, 0.0)
					foot.drop = 0.0
					_roll(foot, hips[i])
					# The ankle lies ahead of the point the heel turns on: put the heel where it came down.
					foot.spot += place.basis * Vector3(ankle_before.x + foot.speed.x * delta - foot.ankle.x, 0, ankle_before.z + foot.speed.z * delta - foot.ankle.z)
					_roll(foot, hips[i])
					foot.drop = clampf(ankle_before.y - foot.ankle.y - 0.006, 0.0, 0.1)
					foot.ankle.y += foot.drop
				else:
					_swing(foot, hips[i])
			Mode.SETTLE:
				if going and foot.share > stance:
					_lift(foot, hips[i])
					_swing(foot, hips[i])
				else:
					_settle(foot, delta, hips[i])
			Mode.AIR:
				_hang(foot, hips[i], rising, delta)
		if delta > 0.0:
			foot.speed = ((foot.ankle - ankle_before) / delta).limit_length(9.0)
			foot.turn_speed = clampf((foot.tilt - tilt_before) / delta, -12.0, 12.0)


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


func _angles(share: float) -> Vector3:
	var angles: Vector3 = GaitCurves.legs(share, stance, run)
	# Short steps need less swing.
	var size: float = clampf(step / lerpf(0.86, 1.75, run), 0.25, 1.15)
	angles.x = 0.16 + (angles.x - 0.16) * size
	angles.y *= lerpf(1.0, size, 0.55)
	return angles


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
			tilt = foot.landed * smoothstep(0.13, 0.0, foot.share)
		else:
			tilt = minf(tilt, 0.0) * smoothstep(0.30, 0.55, foot.share / stance) * moving
	else:
		tilt = lerpf(foot.tilt - foot.ramp, 0.0, 1.0 - exp(-13.0 * _delta))
	var ankle: Vector3 = _over(at, turned, tilt, foot.ramp)
	# The body is already further than the leg is long: up onto the toes.
	# In a run the knee never stretches completely.
	var long: float = REACH * lerpf(0.997, 0.982, run)
	if tilt <= 0.0 and ankle.distance_to(hip) > long:
		var enough: float = tilt - 0.9
		for i: int in 9:
			var middle: float = (tilt + enough) * 0.5
			if _over(at, turned, middle, foot.ramp).distance_to(hip) > long:
				tilt = middle
			else:
				enough = middle
		tilt = enough
		foot.torn = _over(at, turned, tilt, foot.ramp).distance_to(hip) > long + 0.004
		ankle = _over(at, turned, tilt, foot.ramp)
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
	var old: float = 1.0 - smoothstep(0.0, 0.85, u)
	foot.since += _delta
	var fading: float = exp(-foot.since * 14.0) * foot.since
	var ankle: Vector3 = _path(foot, hip, foot.share) + (foot.left_over + foot.speed_over * fading) * old
	foot.tilt = _tilt(foot.share) + (foot.tilt_over + foot.turn_over * fading) * old + grade * smoothstep(0.35, 0.95, u)
	foot.tilt -= _tilt(0.9999) * 0.55 * run * smoothstep(0.55, 1.0, u)
	foot.yaw = foot.yaw_over * old - foot.side * lerpf(0.12, 0.05, run) * (1.0 - old)
	# The foot comes down exactly on the ground that lies there.
	var end: Vector3 = _path(foot, hip, 0.9999)
	var landing: float = _tilt(0.9999) * lerpf(1.0, 0.45, run) + grade
	# There it will come down when the body has moved on.
	var left: float = (1.0 - u) * (1.0 - stance) * 2.0 * step
	var there: float = 0.0
	foot.floor_height = 0.0
	if ground.is_valid():
		var way: Vector3 = Vector3(velocity.x, 0, velocity.z) / maxf(speed, 0.01)
		there = floor_at(end + way * left)
		var from: Vector3 = inside * foot.spot
		var gone: float = clampf((ankle - from).dot(way) / maxf((end + way * left - from).dot(way), 0.1), 0.0, 1.0)
		# Up a step the foot rises before it is there.
		foot.floor_height = lerpf(from.y, there, maxf(gone, smoothstep(0.0, 0.6, u)) if there > from.y else gone)
	# The body will have climbed or sunk too by then; the heel comes down first.
	there -= tan(grade) * (left + 0.052)
	var needed: float = there + (-(Basis(Vector3.RIGHT, landing) * HEEL)).y if landing > grade else there + ANKLE
	var near: float = smoothstep(0.25, 1.0, u)
	ankle.y += (needed - end.y) * near + foot.luck.y * sin(PI * u)
	ankle.y = lerpf(ankle.y, needed, smoothstep(0.80, 1.0, u))
	# A runner's foot is already on its way back when it comes down.
	if run > 0.0:
		var way_on: Vector3 = Vector3(velocity.x, 0, velocity.z) / maxf(speed, 0.01)
		var reached: float = (ankle - hip).dot(way_on)
		var wanted: float = 0.27 + 0.14 * (1.0 - exp(-4.3 * left))
		ankle += way_on * (wanted - reached) * run * smoothstep(0.62, 0.92, u)
	# Heel and toes stay clear of the ground.
	var below: float = foot.floor_height
	var tip: float = minf((Basis(Vector3.RIGHT, foot.tilt) * HEEL).y, (Basis(Vector3.RIGHT, foot.tilt) * Vector3(0, -0.09, -0.15)).y if foot.tilt < 0.0 else 0.0)
	var free: float = below + 0.014 * sin(PI * u) * (1.0 - u) - tip
	ankle.y = maxf(ankle.y, lerpf(ankle.y, free, smoothstep(0.0, 0.2, u)))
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


## A small step to a better stand.
func _step_if_needed(foot: Foot, other: Foot) -> void:
	var at: Vector3 = inside * foot.spot
	var goal: Vector3 = _stand(foot)
	var off: float = Vector2(at.x - goal.x, at.z - goal.z).length() / 0.12
	var turned: float = absf(angle_difference(foot.yaw, -foot.side * 0.2)) / 0.50
	var there: Vector3 = inside * other.spot
	var other_goal: Vector3 = _stand(other)
	var other_off: float = maxf(Vector2(there.x - other_goal.x, there.z - other_goal.z).length() / 0.12, absf(angle_difference(other.yaw, -other.side * 0.2)) / 0.50)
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
	foot.yaw = foot.yaw_over * old - foot.side * 0.2 * (1.0 - old)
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
	var lead: float = -1.0 if foot.side < 0.0 else 1.0
	var fast: float = clampf(speed / 4.0, 0.0, 1.0)
	var pushed := Vector3(foot.side * 0.09, -0.80, 0.16 + 0.16 * lead * fast)
	var drawn := Vector3(foot.side * 0.10, -0.60, 0.02 + (0.10 + 0.24 * fast) * lead)
	var reaching := Vector3(foot.side * 0.11, -0.745, -0.12 + (0.05 + 0.16 * fast) * lead)
	# A runner pulls the feet back just before they touch.
	reaching.z += 0.25 * fast * smoothstep(-3.2, -4.3, rising)
	var goal: Vector3 = hip * Vector3(0, 1, 1) + pushed.lerp(drawn, up).lerp(reaching, down)
	var k: float = 1.0 - exp(-16.0 * delta)
	foot.ankle = foot.ankle.lerp(goal, k)
	foot.tilt = lerpf(foot.tilt, lerpf(lerpf(-0.95, -0.45, up), -0.08, down), k)
	foot.yaw = lerp_angle(foot.yaw, -foot.side * 0.1, k)
	foot.toes = lerpf(foot.toes, 0.0, k)
	foot.ankle.y = maxf(foot.ankle.y, floor_at(foot.ankle) + ANKLE)
