class_name AlpinePose
extends RefCounted
## The stance of a racer: skis apart, both on edge, outer leg long and inner
## knee under the chest, hips low inside the turn, trunk upright over the outer
## ski, hands ahead. In the tuck an egg with the poles under the arms.

const ANKLE: float = 0.09
const APART: float = 0.150
## While skating and in the herringbone step the skis point so far outwards, radians.
const SKATE_OUT: float = 0.22
const CLIMB_OUT: float = 0.34
## Pushing off: so tall one stands between two pushes, so much the body dips with each one, metres,
## and how far the trunk bends, always and with each push, radians. Never as if one sat on a chair.
const PUSH_TALL: float = 0.93
const PUSH_DIPS: float = 0.065
const PUSH_BEND := Vector2(0.34, 0.26)
## Between the tails, from middle to ski, metres; and half a step ahead and back.
const CLEAR: float = 0.06
const STRIDE: float = 0.17
## The body leans no further in the picture, radians.
const MOST: float = 0.98

## Places of both skis in the world.
var skis: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D.IDENTITY]

var _a: AlpineSkiing
var _pose: GivenPose
var _hips := Follower.new(3.4, 0.80)
var _trunk := Follower.new(2.2, 0.72)
var _hand_l := Follower.new(2.8, 0.75)
var _hand_r := Follower.new(2.8, 0.75)
var _n := Vector3.UP
var _tuck: float = 0.0
var _lean: float = 0.0
var _time: float = 0.0
var _lie: float = 0.0
var _has_pole: Array[bool] = [false, false]
var _air: float = 0.0
var _bed: float = 0.0
## 1 = stands and waits: upright, poles in the snow beside the boots.
var _rests: float = 1.0
## Where a lost ski slides, and its speed.
var _lost: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D.IDENTITY]
var _uneven: Array[float] = [0.0, 0.0]
var _lost_speed: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]


func _init(way: AlpineSkiing) -> void:
	_a = way
	_pose = way.motion.given
	_pose.plain()
	jump()


## After a leap to another place nothing swings.
func jump() -> void:
	_n = _a.run.normal
	# Whoever stands begins upright, he does not get up out of the knees first.
	var still: bool = _a.run.speed() < 0.5
	_hips.set_to(Vector3(0, 0.955 if still else 0.80, 0.02 if still else 0.05))
	_trunk.set_to(Vector3(0, 0.12 if still else 0.55, 0))
	_hand_l.set_to(Vector3(-0.36, 1.0, -0.42))
	_hand_r.set_to(Vector3(0.36, 1.0, -0.42))
	_lie = 0.0
	_uneven = [0.0, 0.0]
	_rests = 1.0 if _a.run.speed() < 0.5 else 0.0
	_bed = _bed_here()


## Groomed snow is drawn a little above the land.
func _bed_here() -> float:
	return PisteRibbon.RAISED + 0.006 if SkiSnow.is_laid(_a.run.body) else 0.015


func advance(delta: float) -> void:
	_time += delta
	var r: SkiRun = _a.run
	_n = _n.lerp(r.normal if not r.flying else (r.normal + Vector3.UP * 0.25).normalized(), 1.0 - exp(-(18.0 if not r.flying else 3.0) * delta)).normalized()
	# Nobody skates in the egg: first the arms and legs work, then the body goes down.
	_tuck = lerpf(_tuck, r.tuck * (1.0 - smoothstep(0.0, 0.5, r.pushing)), 1.0 - exp(-7.0 * delta))
	var waits: bool = r.speed() < 0.5 and r.pushing < 0.05 and not r.flying and _a.state == AlpineSkiing.State.RIDE
	_rests = move_toward(_rests, 1.0 if waits else 0.0, delta * (1.6 if waits else 3.2))
	_lean = lerpf(_lean, clampf(atan(r.tilt), -MOST, MOST), 1.0 - exp(-16.0 * delta))
	_air = move_toward(_air, 1.0 if r.flying else 0.0, delta * (3.0 if r.flying else 7.0))
	var lies: float = 0.0
	if _a.state == AlpineSkiing.State.FALLEN:
		lies = smoothstep(0.0, 0.35, _a.state_time)
	elif _a.state == AlpineSkiing.State.RISING:
		lies = 1.0 - smoothstep(0.1, 0.9, _a.state_time / _a.rise_seconds)
	_lie = move_toward(_lie, lies, delta * 4.5)
	_bed = lerpf(_bed, _bed_here(), 1.0 - exp(-8.0 * delta))
	_lay_skis(delta)
	_move_body(delta)


func _lay_skis(delta: float) -> void:
	var r: SkiRun = _a.run
	var beat: float = r.beat
	var skates: float = r.pushing * (1.0 - r.climbing)
	var plough: float = r.want_brake * smoothstep(6.0, 2.5, r.speed()) * smoothstep(0.2, 1.0, r.speed()) if not r.flying else 0.0
	var much: float = clampf(absf(_lean) / 0.8, 0.0, 1.0)
	var middle: Vector3 = _a.player.global_position
	var facing := Basis(Vector3.UP, r.yaw)
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		var inner: bool = signf(_lean) == side
		var step: float = maxf(sin(beat + (0.0 if i == 0 else PI)), 0.0)
		var apart: float = lerpf(APART, 0.20, much) if _tuck < 0.5 else lerpf(APART, 0.17, _tuck)
		apart += 0.22 * plough
		var ahead: float = 0.13 * much * (1.0 if inner else -0.5) * clampf(1.0 - absf(r.slip), 0.2, 1.0)
		var out: float = SKATE_OUT * skates + CLIMB_OUT * r.climbing
		var turned: float = side * (-0.38 * plough + out)
		# Skis that point outwards come together behind the heels: the feet stand so wide that they never cross.
		apart = maxf(apart, lerpf(apart, _a.gear.long * PisteGear.BEHIND * sin(out) + CLEAR, clampf(skates + r.climbing, 0.0, 1.0)))
		# The free ski swings ahead, the other one pushes off behind.
		ahead -= STRIDE * cos(beat + (0.0 if i == 0 else PI)) * skates
		var lift: float = 0.11 * step * (skates + r.climbing)
		var at: Vector3 = middle + facing * Vector3(side * apart, 0.0, -ahead)
		var h: float = _a._height(at.x, at.z)
		var on: float = middle.y - (_n.x * (at.x - middle.x) + _n.z * (at.z - middle.z)) / _n.y
		# How the ground under this ski lies against the slope of the body, softly: see AlpineSkiing._soles().
		var off: float = 0.0 if r.flying else (h - on) * 0.7 if absf(h - on) < 0.25 else maxf(h - on, 0.0)
		_uneven[i] = lerpf(_uneven[i], off, 1.0 - exp(-12.0 * delta))
		at.y = maxf(h, on) if r.flying else on + _uneven[i]
		at += _n * (lift + _bed)
		var z: Vector3 = -OtherWay.heading(r.yaw - turned)
		z = (z - _n * z.dot(_n)).normalized()
		var lying := Basis(_n.cross(z).normalized(), _n, z)
		# Knees push both skis onto their edges; a drifting ski stands against the way.
		var edge: float = -clampf(r.edge * 0.92, -1.0, 1.0) + side * (0.30 * plough + 0.28 * r.climbing + 0.20 * skates * step)
		edge += -clampf(r.slip, -1.0, 1.0) * 0.42 * (1.0 - much * 0.7)
		edge += r.chatter * 0.05 * sin(_time * 71.0 + i)
		var place := Transform3D(lying * Basis(Vector3.BACK, edge), at)
		if absf(edge) > 0.02:  # on its edge, not through the snow
			place.origin += _n * absf(sin(edge)) * 0.036
		if r.flying:
			place.basis = place.basis * Basis(Vector3.RIGHT, 0.05 + 0.05 * sin(_time * 5.0 + i * 1.7))
		if _a.skis_off > 0.0:
			place = _lose_ski(i, place, delta)
		else:
			_lost[i] = place
			_lost_speed[i] = r.velocity
		skis[i] = place
		_a.gear.skis[i].global_transform = place


## The binding opens; the ski slides on by itself until its brake holds.
func _lose_ski(i: int, back: Transform3D, delta: float) -> Transform3D:
	var side: float = -1.0 if i == 0 else 1.0
	if _a.state == AlpineSkiing.State.FALLEN:
		var v: Vector3 = _lost_speed[i]
		v = v.move_toward(Vector3.ZERO, (4.0 + i * 1.5 + _a.state_time * 4.0) * delta)
		v = v.rotated(Vector3.UP, side * 0.25 * delta)
		_lost_speed[i] = v
		var at: Vector3 = _lost[i].origin + v * delta
		at.y = lerpf(at.y, _a._height(at.x, at.z) + 0.03, 1.0 - exp(-9.0 * delta))
		_lost[i] = Transform3D(_lost[i].basis.rotated(Vector3.UP, side * 0.09 * v.length() * delta).orthonormalized(), at)
		return _lost[i]
	var t: float = smoothstep(0.0, 1.0, 1.0 - _a.skis_off)
	return Transform3D(Basis(Quaternion(_lost[i].basis.orthonormalized()).slerp(Quaternion(back.basis.orthonormalized()), t)), _lost[i].origin.lerp(back.origin, t))


func _move_body(delta: float) -> void:
	var r: SkiRun = _a.run
	var into: Transform3D = _a.figure.global_transform.affine_inverse()
	var tall: float = 1.0 / maxf(_a.figure.look.height, 0.5)
	var n: Vector3 = into.basis.orthonormalized() * _n
	var fast: float = smoothstep(2.0, 14.0, r.speed())
	var skates: float = r.pushing
	var stands: float = (1.0 - fast) * (1.0 - _tuck)
	var rests: float = smoothstep(0.0, 1.0, _rests)
	var stroke: float = maxf(sin(r.beat), 0.0)
	var glides: float = skates * (1.0 - r.climbing)
	# The leg's length comes from the mechanics: every wave can be seen in the knees.
	var long: float = clampf(r.height - 0.07 + 0.21 * stands, 0.38, 0.90) - 0.07 * _tuck - 0.05 * absf(sin(_lean))
	long = lerpf(long, clampf(r.height, 0.45, 0.62) if r.absorb else lerpf(0.70, 0.56, _tuck), _air)
	long -= 0.13 * r.want_brake * fast
	# Between the pushes the legs are nearly straight, with each push the body falls onto the poles.
	long = lerpf(long, PUSH_TALL - PUSH_DIPS * absf(sin(r.beat)), glides)
	long = lerpf(long, 0.88, r.climbing)
	long = lerpf(long, 0.955 + 0.005 * sin(_time * 1.7), rests)
	long -= 0.06 * _a.knock + 0.05 * r.climbing * stroke
	var lean: float = _lean
	var axis: Vector3 = n.rotated(Vector3.BACK, -lean).normalized()
	# On slow skis the body stands upright, at speed square to the snow.
	axis = axis.lerp((Vector3.UP * 1.0 + n * 0.35).normalized(), stands * (1.0 - absf(lean))).normalized()
	var goal: Vector3 = axis * (long + 0.06 * absf(sin(lean)) + PisteGear.TOP)
	# A chair behind the heels: hips back, knees and chest ahead.
	# The weight goes over the ski that glides.
	goal.x += 0.21 * sin(r.beat) * glides
	var chair: float = lerpf(0.08 + 0.13 * _tuck + 0.16 * clampf(0.80 - long, 0.0, 0.4), 0.02, maxf(rests, skates * 0.7))
	goal += Vector3(0.022 * sin(_time * 0.8) * rests, 0, chair)
	var hips: Vector3 = _hips.follow(goal * tall, delta)
	hips.y = maxf(hips.y, 0.33)

	var slope_ahead: float = atan2(n.z, n.y)
	var bend: float = lerpf(0.72, 1.32, _tuck) - 0.24 * stands + 0.20 * _a.knock + 0.16 * r.climbing * stroke + 0.20 * clampf(0.8 - long, 0.0, 0.4)
	bend = lerpf(bend, PUSH_BEND.x + PUSH_BEND.y * absf(sin(r.beat)), glides)
	bend -= slope_ahead * lerpf(0.35, 0.85, fast)
	bend = lerpf(bend, 0.12 + 0.02 * sin(_time * 1.7), rests)
	var shaky: float = 1.0 - r.balance
	# The trunk stays more upright than the legs: that is what presses the outer ski.
	var bank: float = -lean * lerpf(0.36, 0.28, absf(lean)) + shaky * 0.22 * sin(_time * 8.7)
	var twist: float = -r.slip * 0.55 + lean * 0.20 + 0.10 * sin(r.beat) * skates
	var trunk: Vector3 = _trunk.follow(Vector3(bank, bend, twist), delta)
	_pose.hips = hips
	_pose.turn = Quaternion(Vector3.UP, trunk.z * 0.35) * Quaternion(Vector3.BACK, trunk.x * 1.15) * Quaternion(Vector3.RIGHT, -trunk.y * 0.62)
	_pose.curl = rad_to_deg(trunk.y) * 0.46
	_pose.twist = trunk.z * 0.8
	_pose.head = -rad_to_deg(trunk.y) * 0.90 + 2.0
	# Whoever waits looks around.
	_pose.look = clampf(-lean * 0.45 + r.slip * 0.5 + 0.35 * rests * sin(_time * 0.55) * absf(sin(_time * 0.31)), -0.7, 0.7)
	for i: int in 2:
		var ski: Transform3D = into * skis[i]
		if _a.skis_off > 0.0:
			_loose_foot(i, n)
			continue
		var up: Vector3 = ski.basis.y.normalized()
		_pose.ankles[i] = (ski.origin + up * (PisteGear.TOP + ANKLE)) * tall
		_pose.tilts[i] = asin(clampf(-ski.basis.z.normalized().y, -0.9, 0.9))
		_pose.toes[i] = 0.0
		_pose.yaws[i] = atan2(ski.basis.z.x, ski.basis.z.z)
	if _lie > 0.0:
		_lie_down(n)
	_arms(delta, n, fast, stands, shaky, rests)


func _loose_foot(i: int, n: Vector3) -> void:
	var side: float = -1.0 if i == 0 else 1.0
	var kick: float = 0.10 * sin(_time * 7.0 + i * 2.0) * clampf(_a.run.speed() / 5.0, 0.0, 1.0)
	var foot := Vector3(-_a.fall_side * 0.30 + side * 0.17, 0.0, -0.20 + 0.25 * side + kick)
	var stand := Vector3(side * 0.14, 0.0, 0.0)
	foot = stand.lerp(foot, _lie)
	foot.y = -(n.x * foot.x + n.z * foot.z) / maxf(n.y, 0.4) + ANKLE + 0.10 * _lie * (0.5 + 0.5 * side)
	_pose.ankles[i] = foot
	_pose.tilts[i] = 0.3 * _lie
	_pose.yaws[i] = -side * 0.3 * _lie


## On the hip and forearm, gliding along; nothing that hurts to look at.
func _lie_down(n: Vector3) -> void:
	var side: float = _a.fall_side
	var seat := Vector3(side * 0.30, 0.0, 0.10)
	seat.y = -(n.x * seat.x + n.z * seat.z) / maxf(n.y, 0.4) + 0.17
	var rolls: float = 0.10 * sin(_time * 6.0) * clampf(_a.run.speed() / 6.0, 0.0, 1.0)
	_pose.hips = _pose.hips.lerp(seat, _lie)
	_pose.turn = _pose.turn.slerp(Quaternion(Vector3.BACK, -side * 0.95 + rolls) * Quaternion(Vector3.UP, side * 0.3), _lie)
	_pose.curl = lerpf(_pose.curl, 24.0, _lie)
	_pose.head = lerpf(_pose.head, 10.0, _lie)
	_pose.look = lerpf(_pose.look, 0.0, _lie)


func _arms(delta: float, n: Vector3, fast: float, stands: float, shaky: float, rests: float) -> void:
	var r: SkiRun = _a.run
	var size: float = maxf(_a.figure.look.height, 0.5)
	var chest: Vector3 = (_pose.hips + _pose.turn * Vector3(0, 0.44, -0.04)) * size
	var ground := func(x: float, z: float) -> float: return -(n.x * x + n.z * z) / maxf(n.y, 0.4)
	var grips: Array[Transform3D] = []
	var push: float = r.pushing
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		var inner: float = clampf(side * _lean * 1.3, -1.0, 1.0)
		# Ready: hands wide and ahead, where the eye still sees them.
		var hand: Vector3 = chest + Vector3(side * 0.37, -0.20 - 0.06 * stands, -0.44)
		# In a turn the inner hand leads high, the outer one drives down along the boot.
		hand += Vector3(-_lean * 0.05, 0.10 * maxf(inner, 0.0) - 0.13 * maxf(-inner, 0.0), -0.06 * maxf(inner, 0.0))
		var back := Vector3(side * 0.16, -0.42, 0.90)
		# Tuck: fists together before the chin.
		var egg: Vector3 = chest + _pose.turn * Vector3(side * 0.075, 0.10, -0.46)
		hand = hand.lerp(egg, _tuck)
		back = back.lerp(Vector3(side * 0.24, -0.02 - 0.10 * n.z, 0.97), _tuck)
		if push > 0.02:
			var swing: float = sin(r.beat * (1.0 if r.climbing < 0.5 else 0.5) + (0.0 if r.climbing < 0.5 else PI * i))
			var way: float = cos(r.beat + (0.0 if r.climbing < 0.5 else PI * i))
			# The basket stays where it bites while the body goes past it; the hands go from the chest to the hips.
			var gone: float = (1.0 - way) * 0.5
			var planted := Vector3(side * 0.44, 0.0, lerpf(-0.24, 0.98, gone))
			planted.y = ground.call(planted.x, planted.z) + 0.20 * maxf(-swing, 0.0)
			var top := Vector3(side * lerpf(0.27, 0.31, gone), _pose.hips.y * size + lerpf(0.34, 0.02, smoothstep(0.0, 1.0, gone)) + 0.05 * maxf(-swing, 0.0), lerpf(-0.52, 0.10, gone))
			if r.climbing > 0.0:
				var step := Vector3(side * 0.42, 0.0, -0.05 - 0.45 * way)
				step.y = ground.call(step.x, step.z) + 0.12 * maxf(-swing, 0.0)
				planted = planted.lerp(step, r.climbing)
				top = top.lerp(Vector3(side * 0.30, _pose.hips.y * size + 0.30 - 0.14 * maxf(swing, 0.0), -0.30 - 0.25 * way), r.climbing)
			hand = hand.lerp(top, push)
			back = back.lerp((planted - top).normalized(), push)
		if rests > 0.0:
			# Both poles stand in the snow, the hands lie on them.
			var spot := Vector3(side * 0.40, 0.0, -0.20)
			spot.y = ground.call(spot.x, spot.z)
			var held := Vector3(side * 0.34, 0.0, -0.27)
			held.y = spot.y + PisteGear.POLE - 0.075
			hand = hand.lerp(held, rests)
			back = back.normalized().lerp((spot - held).normalized(), rests)
		if _air > 0.0:
			# Arms spread for balance.
			hand += Vector3(side * 0.12, 0.06 + 0.05 * sin(_time * 5.0 + i * 2.0), 0.0) * _air * (1.0 - _tuck)
		hand += Vector3(side * 0.18, 0.22 * sin(_time * 9.0 + i * 2.4), 0.10 * sin(_time * 7.0 + i)) * shaky * fast
		if _lie > 0.0:
			var lies := Vector3(_a.fall_side * 0.42 + side * 0.36, 0.0, -0.42 - 0.12 * side)
			lies.y = ground.call(lies.x, lies.z) + 0.16 + (0.25 if side != _a.fall_side else 0.0)
			hand = hand.lerp(lies, _lie)
			back = back.lerp(Vector3(side * 0.5, 0.05, 0.8), _lie)
		hand = (_hand_l if i == 0 else _hand_r).follow(hand, delta)
		var tip: Vector3 = hand + back.normalized() * (PisteGear.POLE - 0.06)
		# Baskets brush the snow, they do not dig in.
		var low: float = ground.call(tip.x, tip.z) + 0.03
		if tip.y < low and push < 0.5:
			tip.y = low
		var axis: Vector3 = (hand - tip).normalized()
		var pole: Transform3D = Skill.pointing(hand - axis * (PisteGear.POLE - 0.06), axis, Vector3.FORWARD)
		var grip: Transform3D = pole.translated_local(Vector3(0, PisteGear.POLE - 0.06, 0))
		grips.append(Transform3D(grip.basis, grip.origin / size))
		# The bow of a downhill pole lies around the hip: outwards.
		var out: Vector3 = Vector3(side, 0, 0) - axis * axis.x * side
		var x: Vector3 = axis.cross(out.normalized())
		# No pole stands by itself: it is there as soon as the hand is.
		_has_pole[i] = _has_pole[i] or _a.motion.has_taken(i)
		_a.gear.poles[i].visible = _has_pole[i]
		_a.gear.poles[i].global_transform = _a.figure.global_transform * Transform3D(Basis(x, axis, x.cross(axis)), pole.origin)
	_a.motion.grips = grips
	_a.motion.grip_weight = Vector2.ONE
	_pose.closed = 1.0
	_pose.hands[0] = grips[0].origin
	_pose.hands[1] = grips[1].origin
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		_pose.elbows[i] = Vector3(side, -0.55, 0.35).lerp(Vector3(side * 0.45, -0.9, 0.5), clampf(rests + push, 0.0, 1.0)).lerp(Vector3(side * 0.25, -1.0, 0.1), _tuck)
