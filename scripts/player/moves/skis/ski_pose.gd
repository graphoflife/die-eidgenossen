class_name SkiPose
extends RefCounted
## Puts skis, pole and figure where the run needs them. The skis lie on the
## snow, the feet stand on the skis, and the hips follow on a spring, so every
## bump and turn has weight.

const TOP: float = SkiGear.THICK + 0.008
const ANKLE: float = 0.09
const APART: float = 0.105

## Places of both skis in the world.
var skis: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D.IDENTITY]

var _s: Skiing
var _gear: SkiGear
var _pose: GivenPose
## Aside, up, ahead; lean of the trunk: aside, forward, twist; which ski is ahead.
var _hips := Follower.new(2.1, 0.62)
var _trunk := Follower.new(1.6, 0.66)
var _scissor := Follower.new(1.5, 0.85)
var _pole_tip := Follower.new(2.6, 0.8)
var _pole_top := Follower.new(2.6, 0.8)
var _heights: Array[float] = [0.0, 0.0]
var _lie: float = 0.0
var _has_pole: bool = false
var _time: float = 0.0
## 1 = stands and waits: upright, the pole beside him, one hand hangs down.
var _rests: float = 1.0


func _init(skiing: Skiing, gear: SkiGear) -> void:
	_s = skiing
	_gear = gear
	_pose = skiing.motion.given


func set_up() -> void:
	_pose.plain()
	_rests = 1.0 if _s.player.velocity.length() < 0.5 else 0.0
	_hips.set_to(Vector3(0, 0.95, 0))
	_pole_tip.set_to(Vector3(0.42, 0.0, -0.16))
	_pole_top.set_to(Vector3(0.36, 2.05, -0.22))
	advance(0.001)


func advance(delta: float) -> void:
	_time += delta
	var waits: bool = absf(_s.speed) < 0.4 and _s.state == Skiing.State.GLIDE and maxf(maxf(_s.pushing, _s.crouch), maxf(_s.herringbone, _s.sidestep)) < 0.05
	_rests = move_toward(_rests, 1.0 if waits else 0.0, delta * (1.5 if waits else 3.5))
	_lay_skis(delta)
	_move_body(delta)


# --- Skis --------------------------------------------------------------------------

func _lay_skis(delta: float) -> void:
	var s: Skiing = _s
	var stride: float = sin(s.beat)
	var walks: float = s.pushing * smoothstep(3.6, 2.0, absf(s.speed))
	# In a turn the outer ski runs ahead: a deep step in telemark, a small one otherwise.
	var much: float = clampf(absf(s.lean) / 0.45, 0.0, 1.0)
	var ahead: float = -signf(s.lean) * much * lerpf(0.10, 0.36, s.telemark) * (0.0 if absf(s.lean) < 0.03 else 1.0)
	ahead = lerpf(ahead, 0.30 * stride, walks)
	ahead = _scissor.follow(Vector3(ahead, 0, 0), delta).x
	var flying: float = 1.0 if s.state == Skiing.State.AIR else 0.0
	# Groomed snow is drawn a little above the land.
	var bed: float = PisteRibbon.RAISED if SkiSnow.is_laid(s.feet) else 0.0
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		var step: float = maxf(sin(s.beat * 2.0 + (PI if i == 0 else 0.0)), 0.0)
		var open: float = lerpf(APART * lerpf(1.0, 0.86, s.telemark), 0.155, s.plough)
		# The tails must not lie one over the other behind the heels.
		open = lerpf(open, 0.29, s.herringbone)
		open = lerpf(open, 0.17, _lie)
		# Tips together in the plough, but never one over the other; apart in the herringbone.
		var turned: float = side * (-0.28 * s.plough + 0.28 * s.herringbone)
		var lift: float = 0.0
		var strides: float = 0.0
		if s.herringbone > 0.0:
			lift = 0.13 * step * s.herringbone * absf(s.stick().y)
			strides = 0.17 * cos(s.beat * 2.0 + (PI if i == 0 else 0.0)) * s.herringbone * absf(s.stick().y)
		if s.sidestep > 0.0:
			lift = maxf(lift, 0.12 * step * s.sidestep)
			open += 0.10 * s.sidestep * absf(cos(s.beat)) * (1.0 if side == s.uphill_side else -0.2)
		var forward: float = ahead * (1.0 if i == 0 else -1.0)
		var local := Vector3(side * (open + 0.24 * s.plough), 0.0, -forward + 0.10 * s.plough + strides)
		var facing := Basis(Vector3.UP, s.yaw)
		var at: Vector3 = s.feet + facing * local
		var own_yaw: float = s.yaw - turned
		var n: Vector3 = s.normal
		if flying > 0.0:
			_heights[i] = lerpf(_heights[i], s.feet.y, 1.0 - exp(-12.0 * delta))
			n = n.lerp((Vector3.UP + OtherWay.heading(s.yaw) * clampf(-s.player.velocity.y * 0.10, -0.15, 0.5)).normalized(), 0.8).normalized()
		else:
			var hit: Dictionary = s.ground_under(Vector3(at.x, s.feet.y, at.z), 0.8, 1.2)
			var high: float = hit.position.y if not hit.is_empty() else s.feet.y
			_heights[i] = lerpf(high, _heights[i], exp(-30.0 * delta)) if absf(high - _heights[i]) < 0.8 else high
		at.y = _heights[i] + lift + 0.006 + bed
		var z: Vector3 = -OtherWay.heading(own_yaw)
		z = (z - n * z.dot(n)).normalized()
		var lying := Basis(n.cross(z).normalized(), n, z)
		# On edge: towards the hill, into the turn, both inside edges in the plough.
		var edge: float = -s.lean * 0.75 + side * (0.26 * s.plough + 0.24 * s.herringbone)
		edge += s.sidestep * -s.uphill_side * 0.25
		edge = lerpf(edge, -s.fall_side * 0.5, _lie)
		skis[i] = Transform3D(lying * Basis(Vector3.BACK, edge), at)
		if flying > 0.0:
			skis[i].basis = skis[i].basis * Basis(Vector3.RIGHT, 0.10 * sin(_time * 7.0 + i * 1.3) * s.air_time)
		_gear.skis[i].global_transform = skis[i]


# --- Body ---------------------------------------------------------------------------

func _move_body(delta: float) -> void:
	var s: Skiing = _s
	var lies: float = 0.0
	if s.state == Skiing.State.FALLEN:
		lies = smoothstep(0.0, 0.45, s.state_time)
	elif s.state == Skiing.State.RISING:
		lies = 1.0 - smoothstep(0.1, 1.15, s.state_time)
	_lie = lies
	var into: Transform3D = s.stands.affine_inverse()
	var fast: float = smoothstep(2.0, 12.0, absf(s.speed))
	var walks: float = s.pushing
	var beat: float = maxf(sin(s.beat), 0.0)
	var climbing: float = maxf(s.herringbone, s.sidestep)
	var local_n: Vector3 = into.basis.orthonormalized() * s.normal
	# Deep and loose at speed, deeper when crouching and in telemark.
	var rests: float = smoothstep(0.0, 1.0, _rests)
	var high: float = lerpf(0.94, 0.85, fast) - 0.27 * s.crouch - 0.13 * s.telemark * clampf(absf(s.lean) * 2.5, 0.35, 1.0) - 0.10 * s.plough
	high = lerpf(high, 0.99 + 0.004 * sin(_time * 1.6), rests)
	high -= walks * (0.01 + 0.09 * beat) + 0.03 * climbing + 0.20 * s.knock
	high -= 0.05 * absf(s.lean) + 0.012 * sin(_time * 9.0) * fast
	if s.state == Skiing.State.AIR:
		high -= 0.10
	var aside: float = sin(s.lean) * 0.52
	var back: float = 0.05 + 0.12 * s.crouch + 0.07 * s.plough
	back *= 1.0 - 0.7 * rests
	var goal := Vector3(aside + 0.022 * sin(_time * 0.75) * rests, high, back)
	# On a slope the body stays square to the snow while it runs, upright when it stands.
	var tip: float = lerpf(0.10, 0.92, fast)
	goal += Vector3(local_n.x * tip * 0.35, 0, local_n.z * tip) * 0.86
	var hips: Vector3 = _hips.follow(goal, delta)
	hips.y = maxf(hips.y, 0.42)

	var slope_ahead: float = atan2(local_n.z, local_n.y)
	var bend: float = 0.12 + 0.50 * s.crouch + 0.10 * s.plough + walks * (0.12 + 0.34 * beat) + 0.16 * climbing + 0.25 * s.knock + 0.10 * s.telemark
	bend = lerpf(bend, 0.05 + 0.015 * sin(_time * 1.6), rests)
	bend -= slope_ahead * tip * 0.6
	var bank: float = -s.lean * 0.55 + (-0.10 if climbing > 0.5 else 0.0) * s.uphill_side * s.sidestep
	# Shaky: the trunk swings, the arms fly.
	var shaky: float = 1.0 - s.balance
	bank += shaky * 0.28 * sin(_time * 8.3)
	bend += shaky * 0.16 * sin(_time * 6.1 + 1.0)
	var twist: float = -s.lean * 0.45 + 0.18 * sin(s.beat) * walks
	var trunk: Vector3 = _trunk.follow(Vector3(bank, bend, twist), delta)

	_pose.hips = hips
	_pose.turn = Quaternion(Vector3.UP, trunk.z * 0.4) * Quaternion(Vector3.BACK, trunk.x) * Quaternion(Vector3.RIGHT, -trunk.y * 0.62)
	_pose.curl = rad_to_deg(trunk.y) * 0.62 + 6.0
	_pose.twist = trunk.z * 0.6
	_pose.head = -rad_to_deg(trunk.y) * 0.95 - 4.0
	_pose.look = clampf(-s.lean * 0.7 + 0.4 * rests * sin(_time * 0.5) * absf(sin(_time * 0.29)), -0.6, 0.6)
	for i: int in 2:
		var ski: Transform3D = into * skis[i]
		var behind: float = clampf(_scissor.value.x * (-1.0 if i == 0 else 1.0) / 0.36, 0.0, 1.0)
		var heel: float = behind * lerpf(0.35, 0.85, s.telemark) * lerpf(1.0, 0.8, walks)
		# Free heel: the ball of the foot stays, the heel rises.
		_pose.ankles[i] = ski * Vector3(0, TOP + ANKLE + 0.115 * sin(heel), 0.012 - 0.055 * (1.0 - cos(heel)))
		_pose.tilts[i] = -heel + asin(clampf(-ski.basis.z.normalized().y, -0.9, 0.9))
		_pose.toes[i] = heel * 0.9
		_pose.yaws[i] = atan2(ski.basis.z.x, ski.basis.z.z)
	if lies > 0.0:
		_lie_down(lies, into)
	_arms(delta, shaky, fast)


## On the hip in the snow, legs downhill, one arm out.
func _lie_down(share: float, into: Transform3D) -> void:
	var s: Skiing = _s
	var side: float = s.fall_side
	var up: Vector3 = into.basis.orthonormalized() * s.normal
	var ground := func(x: float, z: float) -> float: return -(up.x * x + up.z * z) / maxf(up.y, 0.4)
	var seat := Vector3(side * 0.42, 0.0, 0.10)
	seat.y = ground.call(seat.x, seat.z) + 0.15
	var getting_up: float = 1.0 if s.state == Skiing.State.RISING else 0.0
	var roll: float = 0.05 * sin(_time * 11.0) * clampf(s.speed / 4.0, 0.0, 1.0)
	_pose.hips = _pose.hips.lerp(seat, share)
	_pose.turn = _pose.turn.slerp(Quaternion(Vector3.BACK, -side * (1.02 - 0.25 * getting_up) + roll) * Quaternion(Vector3.UP, side * 0.25), share)
	_pose.curl = lerpf(_pose.curl, 26.0 + 14.0 * getting_up, share)
	_pose.head = lerpf(_pose.head, 12.0, share)
	_pose.look = lerpf(_pose.look, 0.0, share)


# --- Arms and pole ---------------------------------------------------------------------

## The pole trails behind on the right; it pushes on the flat and is a third
## leg on the inside of a turn. Both hands are on it, as in the old pictures.
func _arms(delta: float, shaky: float, fast: float) -> void:
	var s: Skiing = _s
	var into: Transform3D = s.stands.affine_inverse()
	var up: Vector3 = into.basis.orthonormalized() * s.normal
	var ground := func(x: float, z: float) -> float: return -(up.x * x + up.z * z) / maxf(up.y, 0.4)
	var hips: Vector3 = _pose.hips
	# Running free: held across the body, tip behind on the right.
	var tip := Vector3(0.62, hips.y - 0.42, 0.62)
	var top := Vector3(-0.42, hips.y + 0.30, -0.42)
	# Pushing: planted beside the boot, then drawn past the hip.
	var push: float = s.pushing
	if push > 0.0:
		var swing: float = sin(s.beat)
		var way: float = cos(s.beat)
		var planted := Vector3(0.40, 0.0, -0.15 - 0.62 * way)
		planted.y = ground.call(planted.x, planted.z) + 0.02 + 0.16 * maxf(-swing, 0.0)
		var grip := Vector3(0.24, hips.y + 0.42 - 0.10 * maxf(swing, 0.0), -0.44 - 0.10 * way)
		tip = tip.lerp(planted, push)
		top = top.lerp(planted + (grip - planted).normalized() * SkiGear.POLE, push)
	var rests: float = smoothstep(0.0, 1.0, _rests)
	if rests > 0.0:
		var stick := Vector3(0.42, 0.0, -0.16)
		stick.y = ground.call(stick.x, stick.z)
		tip = tip.lerp(stick, rests)
		top = top.lerp(stick + Vector3(-0.04, 1.0, -0.03).normalized() * SkiGear.POLE, rests)
	var climbing: float = maxf(s.herringbone, s.sidestep)
	if climbing > 0.0:
		var side: float = -s.uphill_side if s.sidestep > 0.4 else 1.0
		var foot := Vector3(0.42 * side, 0.0, 0.16 + 0.10 * sin(s.beat))
		foot.y = ground.call(foot.x, foot.z)
		tip = tip.lerp(foot, climbing)
		top = top.lerp(foot + Vector3(-0.10 * side, 1.0, -0.30).normalized() * SkiGear.POLE, climbing)
	# In a turn the pole swings to the inside and the tip strokes the snow.
	var much: float = smoothstep(0.12, 0.45, absf(s.lean)) * (1.0 - push)
	if much > 0.0:
		var side: float = signf(s.lean)
		var stroke := Vector3(side * 0.98, 0.0, 0.30)
		stroke.y = ground.call(stroke.x, stroke.z) + 0.02
		var other := Vector3(-side * 0.34, hips.y + 0.34, -0.36)
		tip = tip.lerp(stroke, much)
		top = top.lerp(stroke + (other - stroke).normalized() * SkiGear.POLE, much)
	if s.plough > 0.0:
		# Between the legs and behind: the old way to brake.
		var brake := Vector3(0.52, 0.0, 0.70)
		brake.y = ground.call(brake.x, brake.z)
		tip = tip.lerp(brake, s.plough * (1.0 - much))
		top = top.lerp(brake + (Vector3(-0.26, hips.y + 0.24, -0.34) - brake).normalized() * SkiGear.POLE, s.plough * (1.0 - much))
	if _lie > 0.0:
		var fell: float = s.fall_side
		var there := Vector3(-fell * 0.15, 0.0, -0.75)
		there.y = ground.call(there.x, there.z) + 0.05
		tip = tip.lerp(there, _lie)
		top = top.lerp(there + Vector3(fell * 0.9, 0.18, 0.35).normalized() * SkiGear.POLE, _lie)
	tip += Vector3(0.15 * sin(_time * 7.1), 0.12 * sin(_time * 8.7), 0.0) * shaky * fast
	tip = _pole_tip.follow(tip, delta)
	top = _pole_top.follow(top, delta)
	var axis: Vector3 = (top - tip).normalized()
	var pole: Transform3D = Skill.pointing(tip, axis, Vector3.FORWARD)
	_gear.pole.global_transform = s.stands * pole
	# Nothing stands in the air by itself: it is there as soon as the hand is.
	_has_pole = _has_pole or _s.motion.has_taken(1)
	_gear.pole.visible = _has_pole

	# Each hand takes the pole where it is nearest to its shoulder.
	var chest: Vector3 = hips + _pose.turn * Vector3(0, 0.46, -0.06)
	var grips: Array[Transform3D] = []
	var places: Array[float] = []
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		var reach: Vector3 = chest + _pose.turn * Vector3(side * 0.24, -0.26, -0.30)
		if i == 1:
			reach = reach.lerp(chest + Vector3(0.30, -0.10, -0.25), rests)
		places.append(clampf((reach - tip).dot(axis), 0.55, SkiGear.POLE - 0.06))
	if absf(places[0] - places[1]) < 0.24:
		var middle: float = (places[0] + places[1]) * 0.5
		var upper: float = signf(places[0] - places[1]) if places[0] != places[1] else 1.0
		places = [middle + upper * 0.12, middle - upper * 0.12]
	for i: int in 2:
		var thumb: Transform3D = pole.translated_local(Vector3(0, places[i], 0))
		grips.append(thumb)
	_s.motion.grips = grips
	# Falling or flailing, the left hand lets go.
	var free_hand: float = clampf(maxf(_lie, smoothstep(0.45, 0.8, shaky)), 0.0, 1.0)
	_s.motion.grip_weight = Vector2(1.0 - maxf(free_hand, smoothstep(0.45, 0.55, rests)), 1.0)
	_pose.hands[0] = chest + Vector3(-0.62, 0.10 + 0.22 * sin(_time * 8.3), -0.12 + 0.15 * sin(_time * 6.0))
	_pose.hands[0] = _pose.hands[0].lerp(hips + Vector3(-0.30, -0.10, -0.06), rests)
	if _lie > 0.0:
		var support := Vector3(s.fall_side * 0.75, 0.0, -0.30) if s.fall_side < 0.0 else Vector3(-0.25, 0.0, -0.45)
		support.y = ground.call(support.x, support.z) + 0.07
		_pose.hands[0] = _pose.hands[0].lerp(support, _lie)
	_pose.hands[1] = chest + Vector3(0.4, -0.2, -0.3)
