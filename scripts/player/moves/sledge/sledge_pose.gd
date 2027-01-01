class_name SledgePose
extends RefCounted
## Lays the sledge on the snow and puts the driver between its horns: walking
## in front of it, sitting with the heels ahead, hanging out in a bend, or
## lying beside it.

## Where the driver is, seen from the middle of the sledge, metres back.
const WALKS_AT: float = -1.06
## Nobody pulls while standing: the horns are beside him then.
const STANDS_AT: float = -0.90
const SITS_AT: float = -0.56
const SEAT_HIGH: float = 0.50
## Where the ground is felt, metres back.
const NOSE: float = -0.60
const TAIL: float = 1.0

var _r: Sledging
var _pose: GivenPose
var _hips := Follower.new(2.6, 0.66)
var _trunk := Follower.new(1.9, 0.68)
var _heights := Vector2.ZERO
var _lie: float = 0.0
var _time: float = 0.0
var _pulls: float = 0.0
## The hands are at the horns; on the flat they come off while he stands, and he straightens up.
var _holds: float = 0.0


func _init(ride: Sledging) -> void:
	_r = ride
	_pose = ride.motion.given


func set_up() -> void:
	_pose.plain()
	_hips.set_to(Vector3(0, 0.88, 0))
	_heights = Vector2.ONE * _r.feet.y
	advance(0.001)


func advance(delta: float) -> void:
	_time += delta
	_lay_sledge(delta)
	_place_driver(delta)


func _lay_sledge(delta: float) -> void:
	var r: Sledging = _r
	var facing := Basis(Vector3.UP, r.yaw)
	var sits: float = smoothstep(0.0, 1.0, r.seat)
	var works: bool = r.state != Sledging.State.FOOT or r.stick().length() > 0.1 or absf(r.speed) > 0.1 or r.normal.y < 0.995
	_holds = move_toward(_holds, 1.0 if works else 0.0, delta * (8.0 if works else 1.5))
	_pulls = move_toward(_pulls, smoothstep(0.1, 0.7, r.speed), delta * 2.5)
	var middle: Vector3 = r.feet - facing.z * lerpf(lerpf(STANDS_AT, WALKS_AT, _pulls), SITS_AT, sits)
	var flying: bool = r.state == Sledging.State.AIR
	for i: int in 2:
		var at: Vector3 = middle + facing.z * (NOSE if i == 0 else TAIL)
		var high: float = r.feet.y
		if flying:
			# The nose sinks with the way it flies.
			high -= clampf(r.player.velocity.y * 0.08, -0.35, 0.2) * (-1.0 if i == 0 else 1.0) * 0.5
		else:
			var hit: Dictionary = r.ground_under(Vector3(at.x, high, at.z), 1.3, 1.8)
			high = hit.position.y if not hit.is_empty() else high
		_heights[i] = lerpf(high, _heights[i], exp((-9.0 if flying else -26.0) * delta)) if absf(high - _heights[i]) < 1.2 else high
	var nose: Vector3 = middle + facing.z * NOSE
	var tail: Vector3 = middle + facing.z * TAIL
	nose.y = _heights.x
	tail.y = _heights.y
	var z: Vector3 = (tail - nose).normalized()
	var x: Vector3 = r.normal.cross(z).normalized()
	var lying := Basis(x, z.cross(x), z)
	# Over the outer runner, and shaken by the ground.
	var side: float = signf(r.tilt)
	var pivot := Vector3(side * HornSledge.HALF_TRACK, 0.0, 0.0)
	var shake: float = 0.010 * smoothstep(3.0, 11.0, absf(r.speed)) * sin(_time * 23.0) if not flying else 0.0
	var origin: Vector3 = nose.lerp(tail, -NOSE / (TAIL - NOSE))
	var frame := Transform3D(lying, origin + r.normal * 0.004)
	r.sledge.global_transform = frame * Transform3D(Basis(Vector3.BACK, -r.tilt + shake), pivot - Basis(Vector3.BACK, -r.tilt + shake) * pivot)


func _place_driver(delta: float) -> void:
	var r: Sledging = _r
	var into: Transform3D = r.stands.affine_inverse()
	var on: Transform3D = into * r.sledge.global_transform
	var lies: float = 0.0
	if r.state == Sledging.State.TIPPED:
		lies = smoothstep(0.0, 0.4, r.state_time)
	elif r.state == Sledging.State.RIGHTING:
		lies = 1.0 - smoothstep(0.0, 0.5, r.state_time)
	_lie = lies
	var walks: bool = r.seat < 0.35 and lies <= 0.0
	r.motion.act = &"" if walks else &"given"
	var grips: Array[Transform3D] = []
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		var grip := Vector3(HornSledge.GRIP.x * side, HornSledge.GRIP.y, HornSledge.GRIP.z)
		grips.append(on * Skill.pointing(grip, Vector3(side * 0.03, 1.0, 0.38), Vector3.FORWARD))
	r.motion.grips = grips
	r.motion.grip_weight = Vector2.ONE * (1.0 - lies) * smoothstep(0.3, 1.0, _holds)
	if walks:
		_hips.set_to(Vector3(0, 0.88, 0))
		return
	_sit(delta, on, into)
	if lies > 0.0:
		_lie_down(lies, into)


func _sit(delta: float, on: Transform3D, into: Transform3D) -> void:
	var r: Sledging = _r
	var fast: float = smoothstep(3.0, 11.0, absf(r.speed))
	# Lifting the weight: out to the side, away from the runner that carries.
	var out: float = r.weight * 0.22
	var high: float = SEAT_HIGH + 0.03 * absf(r.weight) - 0.10 * r.knock + (0.10 if r.state == Sledging.State.AIR else 0.0)
	var goal: Vector3 = on * Vector3(out, high + 0.007 * sin(_time * 17.0) * fast, SITS_AT - 0.03 + 0.05 * r.heels)
	var hips: Vector3 = _hips.follow(goal, delta)
	var bend: float = 0.06 + 0.20 * fast - 0.20 * r.heels + 0.35 * r.knock
	var bank: float = -r.weight * 0.62 - r.horns * 0.08 + 0.4 * r.tilt
	var trunk: Vector3 = _trunk.follow(Vector3(bank, bend, -r.horns * 0.30), delta)
	_pose.hips = hips
	_pose.turn = on.basis.get_rotation_quaternion().slerp(Quaternion.IDENTITY, 0.35) * Quaternion(Vector3.UP, trunk.z * 0.4) * Quaternion(Vector3.BACK, trunk.x) * Quaternion(Vector3.RIGHT, -trunk.y * 0.5 + 0.10)
	_pose.curl = rad_to_deg(trunk.y) * 0.75 + 8.0
	_pose.twist = trunk.z * 0.6
	_pose.head = -rad_to_deg(trunk.y) * 0.7 - 6.0
	_pose.look = clampf(-r.horns * 0.55, -0.6, 0.6)
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		# In a bend with the heels down the inner one digs deeper.
		var digs: float = r.heels * lerpf(1.0, 0.75, clampf(-side * r.horns, 0.0, 1.0))
		var rest := Vector3(side * 0.17, 0.30, -1.17)
		var down := Vector3(side * 0.25, 0.085 + 0.02 * sin(_time * 31.0 + i * 2.0) * fast, -1.20 - 0.05 * digs)
		var foot: Vector3 = on * rest.lerp(down, clampf(0.45 + 0.55 * digs if absf(r.speed) < 5.0 else digs, 0.0, 1.0))
		if digs > 0.3:
			var world: Vector3 = r.stands * foot
			var floor_now: float = r.shape.height_at(world.x, world.z)
			if absf(world.y - floor_now) < 0.5:
				foot.y += (floor_now + 0.075 - world.y) * digs
		_pose.ankles[i] = foot
		_pose.tilts[i] = lerpf(0.22, 0.75, digs) + asin(clampf(-(into.basis * r.sledge.global_basis).z.normalized().y, -0.8, 0.8))
		_pose.yaws[i] = -side * 0.14
		_pose.toes[i] = 0.0


## On the side in the snow, one arm out.
func _lie_down(share: float, into: Transform3D) -> void:
	var r: Sledging = _r
	var side: float = signf(r.tilt)
	var up: Vector3 = into.basis.orthonormalized() * r.normal
	var ground := func(x: float, z: float) -> float: return -(up.x * x + up.z * z) / maxf(up.y, 0.4)
	var seat := Vector3(side * 0.55, 0.0, -0.35)
	seat.y = ground.call(seat.x, seat.z) + 0.15
	_pose.hips = _pose.hips.lerp(seat, share)
	_pose.turn = _pose.turn.slerp(Quaternion(Vector3.BACK, -side * 1.05) * Quaternion(Vector3.UP, side * 0.3), share)
	_pose.curl = lerpf(_pose.curl, 28.0, share)
	_pose.head = lerpf(_pose.head, 10.0, share)
	for i: int in 2:
		var foot := Vector3(side * (0.95 if (i == 1) == (side > 0.0) else 0.72), 0.0, -0.95 + 0.25 * i)
		foot.y = ground.call(foot.x, foot.z) + 0.10
		_pose.ankles[i] = _pose.ankles[i].lerp(foot, share)
		_pose.tilts[i] = lerpf(_pose.tilts[i], 0.0, share)
	var arms: Array[Vector3] = [Vector3(side * 0.75 - 0.25, 0.0, -0.05), Vector3(side * 0.75 + 0.25, 0.0, 0.12)]
	for i: int in 2:
		arms[i].y = ground.call(arms[i].x, arms[i].z) + 0.10 + (0.25 if (i == 0) == (side > 0.0) else 0.0)
		_pose.hands[i] = arms[i]
