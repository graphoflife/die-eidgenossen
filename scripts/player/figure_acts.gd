class_name FigureActs
extends RefCounted
## Whole movements that are not walking: a roll, climbing, a jump over a wall,
## swimming, sliding, kneeling; and on top of walking drinking and being hit.
## FigureMotion.act names the movement, act_time says how far it is. Every pose
## is a short list of key positions with soft curves between them.

const WHOLE: Array[StringName] = [&"roll", &"climb", &"vault", &"swim", &"slide", &"kneel", &"rest", &"given"]
## Cloth must not sink into the ground here.
const ON_GROUND: Array[StringName] = [&"roll", &"kneel", &"rest"]
## Seconds from the pose before into this one; 0.12 where nothing is said.
const FADES: Dictionary = {&"hit": 0.06, &"kneel": 0.38, &"rest": 0.35, &"given": 0.30, &"swim": 0.30, &"slide": 0.20, &"": 0.20}
const FADE: float = 0.12
## The swimmer's origin is this deep under water, metres.
## Rolling, the arms follow the body with this rate.
const ARM_FOLLOWS: float = 24.0
## Hands stay at least so far in front of the chest while rolling, metres.
const HANDS_BEFORE: float = 0.24
const SWIM_DEPTH: float = 1.35
## Edge of a wall to climb: this far ahead of the feet at the start.
const EDGE_AHEAD: float = 0.42
const STROKE_SECONDS: float = 1.55
## Hands that hang at an edge: the palm seen from it, where the fingers point, where the palm looks.
const EDGE_HAND := Vector3(0.0, 0.03, 0.0)
const EDGE_FINGERS := Vector3(0.0, 0.45, -0.90)
const EDGE_PALM := Vector3(0.0, -0.90, -0.45)

## Second, then pitch of the hips, bend of the trunk, of the head, hip, knee (degrees, forward = positive).
const ROLL: Array[Array] = [[0.0, 15, 12, 0, 25, 40], [0.15, 62, 50, 35, 80, 88], [0.32, 135, 76, 55, 105, 118], [0.50, 205, 82, 55, 118, 128],
	[0.68, 275, 70, 42, 116, 128], [0.84, 328, 48, 15, 104, 118], [1.0, 360, 14, 0, 38, 58]]
## Hips over the edge and behind it while climbing; then pitch and bend.
const CLIMB: Array[Array] = [[0.35, -0.30, 0.33, 4, 6], [0.50, 0.10, 0.27, 16, 12], [0.64, 0.36, 0.14, 48, 24], [0.80, 0.52, -0.08, 44, 26], [1.0, 0.89, -0.40, 6, 6]]
## Ankles measured from the edge: aside, up, behind it.
const CLIMB_RIGHT: Array[Array] = [[0.30, 0.10, -0.62, 0.17], [0.48, 0.13, -0.36, 0.17], [0.60, 0.17, 0.15, 0.06], [0.72, 0.13, 0.09, -0.24], [1.0, 0.105, 0.09, -0.36]]
const CLIMB_LEFT: Array[Array] = [[0.30, -0.10, -0.72, 0.17], [0.58, -0.10, -0.70, 0.16], [0.76, -0.13, -0.16, 0.19], [0.87, -0.14, 0.17, 0.02], [1.0, -0.105, 0.09, -0.44]]
## Hands of a swimmer seen from the chest: aside, towards the head, in front of the chest.
const STROKE: Array[Array] = [[0.0, 0.06, 0.72, 0.08], [0.18, 0.42, 0.55, 0.14], [0.34, 0.35, 0.18, 0.24], [0.47, 0.10, 0.08, 0.25], [0.62, 0.07, 0.50, 0.16], [0.73, 0.05, 0.72, 0.08], [1.0, 0.06, 0.72, 0.08]]
## Hip, knee, legs apart, toes down.
const KICK: Array[Array] = [[0.0, 0, 4, 3, 55], [0.34, 6, 12, 4, 50], [0.54, 38, 118, 18, -5], [0.63, 34, 92, 38, -20], [0.74, 8, 20, 24, 20], [0.86, -2, 3, 5, 58], [1.0, 0, 4, 3, 55]]
## Places that can touch the ground: bone, point of the standing figure, radius.
const TOUCHING: Array[Array] = [[FigureRig.HEAD, Vector3(0, 1.70, 0.0), 0.115], [FigureRig.CHEST, Vector3(-0.15, 1.42, 0.03), 0.085], [FigureRig.CHEST, Vector3(0.15, 1.42, 0.03), 0.085],
	[FigureRig.CHEST, Vector3(0, 1.36, 0.06), 0.105], [FigureRig.SPINE, Vector3(0, 1.15, 0.03), 0.115], [FigureRig.HIPS, Vector3(-0.07, 0.93, 0.05), 0.115], [FigureRig.HIPS, Vector3(0.07, 0.93, 0.05), 0.115],
	[FigureRig.SHIN_L, Vector3(-0.096, 0.495, 0), 0.075], [FigureRig.SHIN_R, Vector3(0.096, 0.495, 0), 0.075], [FigureRig.FOOT_L, Vector3(-0.098, 0.0, 0.06), 0.0], [FigureRig.FOOT_R, Vector3(0.098, 0.0, 0.06), 0.0],
	[FigureRig.FOOT_L, Vector3(-0.1, 0.0, -0.16), 0.0], [FigureRig.FOOT_R, Vector3(0.1, 0.0, -0.16), 0.0]]

# Added to the usual walk by drinking and being hit.
var nod: float = 0.0
var bend: float = 0.0
var yaw: float = 0.0
var sink: float = 0.0
var lean_aside: float = 0.0
var _was_struck: bool = false
## How far the scabbard is lifted off the ground, radians.
var sword_up: float = 0.0

var _m: FigureMotion
var _bones: Skeleton3D
var _act: StringName = &""
var _before := PackedVector4Array()
var _hips_before := Vector3.ZERO
var _age: float = 10.0
var _long: float = 0.1
## Where the figure stood when the movement began.
var _start := Transform3D.IDENTITY
var _time_before: float = 0.0
## How much of the movement passes per second.
var _rate: float = 1.0
var _delta: float = 0.0
## Upper arm and forearm of both sides in a roll.
var _rolled: Array[Quaternion] = [Quaternion.IDENTITY, Quaternion.IDENTITY, Quaternion.IDENTITY, Quaternion.IDENTITY]
var _place_before := Vector3.ZERO
## Real speed of the figure in its own space, m/s.
var _going := Vector3.ZERO
var _flat := Follower.new(0.9, 0.9)


func _init(motion: FigureMotion, bones: Skeleton3D) -> void:
	_m = motion
	_bones = bones


## The body is on its own way and does not walk.
func whole() -> bool:
	return _act in WHOLE


## First: has the movement changed?
func prepare(delta: float) -> void:
	if _m.act != _act:
		_remember()
		var walked: bool = not whole()
		_long = FADES.get(_m.act, FADE)
		var left: StringName = _act
		_act = _m.act
		_start = _m.feet.place
		_time_before = _m.act_time
		if not whole() and not walked:
			for foot: FigureFeet.Foot in _m.feet.feet:
				foot.lay = foot.ankle
			_m.feet.stand_still()
			if left in [&"roll", &"vault", &"climb"]:
				if left == &"climb" or _m.velocity.length() < 1.0:
					_m.feet.resume()
				for one: bool in [true, false]:
					_m.feet.touched.emit(one, 1.5, 0.15)
	elif delta > 0.0 and _m.act_time > _time_before:
		_rate = lerpf(_rate, (_m.act_time - _time_before) / delta, 0.5)
	if delta > 0.0:
		var gone: Vector3 = _m.feet.inside.basis * (_m.feet.place.origin - _place_before) / delta
		_going = gone if _age == 0.0 else _going.lerp(gone, 1.0 - exp(-20.0 * delta))
	_place_before = _m.feet.place.origin
	_time_before = _m.act_time
	sword_up = move_toward(sword_up, {&"kneel": 0.75, &"slide": 0.95, &"swim": -0.35, &"roll": 0.6, &"rest": _m.seated.sword_up if _m.seated != null else 0.0}.get(_act, 0.0), delta * 4.0)
	nod = 0.0
	bend = 0.0
	yaw = 0.0
	sink = 0.0
	if _act == &"hit" or _was_struck:
		lean_aside = 0.0
		_was_struck = _act == &"hit"
	var t: float = _m.act_time
	if _act == &"drink":
		nod = 0.42 * smoothstep(0.28, 0.50, t) * smoothstep(0.88, 0.70, t)
		bend = 0.06 * smoothstep(0.28, 0.50, t) * smoothstep(0.88, 0.70, t)
	elif _act == &"hit":
		var blow: float = smoothstep(0.0, 0.10, t) * pow(1.0 - clampf(t, 0.0, 1.0), 1.6)
		bend = 0.42 * blow
		yaw = 0.40 * blow
		nod = 0.20 * blow
		sink = 0.07 * blow
		if _m.act_side >= 0:
			_struck(t)


## The body answers from where it was struck: quickly there, slowly back.
## Sides as the one who strikes sees them: his right is the left shoulder here.
func _struck(t: float) -> void:
	var blow: float = smoothstep(0.0, 0.07, t) * pow(1.0 - clampf(t, 0.0, 1.0), 1.4) * _m.act_force
	match _m.act_side:
		0:  # from above: head down, knees give
			bend = 0.68 * blow
			nod = 0.60 * blow
			yaw = 0.12 * blow
			sink = 0.13 * blow
		1, 2:
			var side: float = 1.0 if _m.act_side == 1 else -1.0
			bend = 0.24 * blow
			yaw = 0.90 * side * blow
			nod = 0.26 * blow
			lean_aside = -0.52 * side * blow
			sink = 0.09 * blow
		3:  # a thrust: folds over it
			bend = 0.70 * blow
			nod = -0.12 * blow
			yaw = 0.0
			sink = 0.08 * blow


func _remember() -> void:
	_before.resize(FigureRig.SKIRT_FL)
	for bone: int in FigureRig.SKIRT_FL:
		var q: Quaternion = _bones.get_bone_pose_rotation(bone)
		_before[bone] = Vector4(q.x, q.y, q.z, q.w)
	_hips_before = _bones.get_bone_pose_position(FigureRig.HIPS)
	_age = 0.0


## Last: from the pose before softly into the new one.
func soften(delta: float) -> void:
	_age += delta
	if _age >= _long or _before.is_empty():
		return
	var share: float = smoothstep(0.0, 1.0, _age / _long)
	for bone: int in _before.size():
		var q: Vector4 = _before[bone]
		_bones.set_bone_pose_rotation(bone, Quaternion(q.x, q.y, q.z, q.w).slerp(_bones.get_bone_pose_rotation(bone), share))
	_bones.set_bone_pose_position(FigureRig.HIPS, _hips_before.lerp(_bones.get_bone_pose_position(FigureRig.HIPS), share))
	var stands: Array[Vector3] = [_m.feet.feet[0].ankle, _m.feet.feet[1].ankle]
	_read_back()
	if _act != &"":
		return
	for i: int in 2:  # a foot that already stands again stays there while the body still rises
		var foot: FigureFeet.Foot = _m.feet.feet[i]
		if foot.mode == FigureFeet.Mode.PLANTED and foot.kept:
			foot.ankle = stands[i]
			_m.place_leg(i, _m.pelvis.basis.transposed(), foot.ankle, foot.tilt, foot.yaw, foot.toes)


## Pelvis, chest and ankles as they are now, for clothes and hands.
func _read_back() -> void:
	_m.pelvis = _bones.get_bone_global_pose(FigureRig.HIPS)
	_m.chest = _bones.get_bone_global_pose(FigureRig.CHEST)
	for i: int in 2:
		_m.feet.feet[i].ankle = _bones.get_bone_global_pose(FigureRig.FOOT_L if i == 0 else FigureRig.FOOT_R).origin


func pose(delta: float) -> void:
	_delta = delta
	var t: float = _m.act_time
	match _act:
		&"roll": _roll(clampf(t, 0.0, 1.0))
		&"climb": _climb(clampf(t, 0.0, 1.0))
		&"vault": _vault(clampf(t, 0.0, 1.0))
		&"swim": _swim(delta)
		&"slide": _slide()
		&"kneel": _kneel(t)
		&"given": _given(_m.given.now())
		&"rest": _m.seated.pose(_m, _bones, delta)


## Upper body on top of walking.
func overlay() -> void:
	var t: float = _m.act_time
	if _act == &"drink":
		var up: float = smoothstep(0.0, 0.28, t) * smoothstep(1.0, 0.76, t)
		var tip: float = smoothstep(0.28, 0.55, t) * smoothstep(0.86, 0.70, t)
		var cup := Transform3D(Basis(Vector3.RIGHT, 0.10 + 0.85 * tip), _m.on_head(Vector3(0.030, 1.575 + 0.015 * tip, -0.165)))
		_m.grip(1, cup, up)
	elif _act == &"hit":
		var blow: float = smoothstep(0.0, 0.12, t) * smoothstep(1.0, 0.35, t)
		for i: int in 2:
			var side: float = -1.0 if i == 0 else 1.0
			_m.hands().guide(i, _m.chest * Vector3(side * 0.42, 0.02 + 0.06 * side, -0.26), Vector3(side, -0.6, 0.6), blow * 0.8, 0.35)


# --- the poses


func _roll(t: float) -> void:
	var key: PackedFloat32Array = _keys(ROLL, t)
	# Over one shoulder, not over the head.
	var axis: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, 0.38 * sin(PI * t))
	_trunk(Vector3(0, 0.6, 0), Quaternion(axis.normalized(), -deg_to_rad(key[0])), key[1], key[2])
	var apart: float = sin(PI * t)
	_leg(0, key[3] + 6.0 * apart, key[4], 6.0, 0.0)
	_leg(1, key[3] - 16.0 * apart, key[4] - 10.0 * apart, 6.0, 0.0)
	var middle: Vector3 = (_m.pelvis.origin + _m.chest.origin) * 0.5
	_shift(Vector3(-middle.x * apart, -_lowest(), -0.10 * apart - middle.z))
	var reach: float = smoothstep(0.30, 0.10, t)
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		var ground := Vector3(side * 0.20, 0.06, middle.z - 0.55 - 0.05 * side)
		var shin: Vector3 = _bones.get_bone_global_pose(FigureRig.SHIN_L if i == 0 else FigureRig.SHIN_R) * Vector3(side * 0.06, -0.12, -0.10)
		var out: Vector3 = _m.chest * Vector3(side * 0.26, -0.08, -0.36)
		var arm: int = FigureRig.ARM_L if i == 0 else FigureRig.ARM_R
		var before: Array[Quaternion] = [_rolled[i * 2], _rolled[i * 2 + 1]]
		var aim: Vector3 = _m.chest.affine_inverse() * ground.lerp(shin, 1.0 - reach).lerp(out, smoothstep(0.76, 1.0, t))
		# The body rolls on over the hands: they come along in front of the chest, never behind it.
		aim.z = minf(aim.z, -HANDS_BEFORE)
		_m.hands().guide(i, _m.chest * aim, _m.chest.basis * Vector3(side, -0.3, 0.5), 1.0, 0.45)
		# Arms have weight: they follow the turning body, they never flip over.
		for k: int in 2:
			var now: Quaternion = _bones.get_bone_pose_rotation(arm + k)
			_rolled[i * 2 + k] = now if _age <= 0.0 else before[k].slerp(now, 1.0 - exp(-ARM_FOLLOWS * _delta))
			_m.turn(arm + k, _rolled[i * 2 + k])


func _climb(t: float) -> void:
	# The edge stays where it is in the world while the owner lifts the figure.
	var edge: Vector3 = _m.feet.inside * _from_start(Vector3(0, _m.act_height, -EDGE_AHEAD))
	var stands: float = smoothstep(0.78, 1.0, t)
	var low: float = FigureMotion.HIP_HEIGHT - _m.act_height
	var key: PackedFloat32Array = _keys(CLIMB, maxf(t, 0.35))
	var first: float = smoothstep(0.0, 0.35, t)
	var hangs: bool = _m.act_hangs
	var high: float = lerpf(low, maxf(key[0], minf(low, 0.0)), first) if t < 0.35 else maxf(key[0], minf(low + (t - 0.35) * 2.0, key[0]))
	var hips := Vector3(0.0, edge.y + high, edge.z + lerpf(EDGE_AHEAD, key[1], first))
	hips = hips.lerp(Vector3(0, FigureMotion.HIP_HEIGHT, 0), stands)
	_trunk(hips, Quaternion(Vector3.RIGHT, -deg_to_rad(key[2] * first)), key[3] * first, -16.0 * (1.0 - stands) - key[2] * 0.4 * (1.0 - stands))
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		var at: PackedFloat32Array = _keys(CLIMB_LEFT if i == 0 else CLIMB_RIGHT, maxf(t, 0.30))
		var foot: Vector3 = edge + Vector3(at[0], at[1], at[2])
		var stood := Vector3(side * 0.105, FigureFeet.ANKLE, 0.03 * side)
		if hangs and t < 0.5:
			stood = edge + Vector3(side * 0.12, -1.45 - 0.07 * (side + 1.0), 0.145)
		foot = stood.lerp(foot, smoothstep(0.0, 0.30, t)).lerp(stood, stands)
		var on_wall: float = (1.0 if hangs else smoothstep(0.05, 0.25, t)) * smoothstep(edge.y + 0.12, edge.y - 0.05, foot.y)
		_foot(i, _soft(i, foot, smoothstep(0.0, 0.2, t) * (1.0 - stands)), 0.35 * on_wall, side)
		# Fingers over the edge while it hangs, then the palm presses down on top.
		var press: float = smoothstep(0.24, 0.48, t)
		var hand: Vector3 = edge + EDGE_HAND.lerp(Vector3(0.0, 0.035, -0.03), press) + Vector3(side * 0.21, 0, 0)
		var beside: Vector3 = _m.chest * Vector3(side * 0.27, -0.42, -0.12)
		var holds: float = (1.0 if hangs else smoothstep(0.0, 0.14, t)) * smoothstep(0.92, 0.76, t)
		var elbow := Vector3(side * 0.8, lerpf(-0.7, 0.35, smoothstep(0.35, 0.55, t) * holds), 0.7)
		_m.hands().guide(i, beside.lerp(hand, holds), elbow, 1.0, 0.5)
		if holds > 0.0:
			_m.hands().lay(i, beside.lerp(hand, holds), elbow, holds, EDGE_FINGERS.lerp(Vector3(-side * 0.15, -0.15, -1.0), press), EDGE_PALM.lerp(Vector3.DOWN, press), 0.55 - 0.35 * press)


## A place in the world, in real metres from where the move began: tall people are drawn larger, walls are not.
func _from_start(local: Vector3) -> Vector3:
	return _start.origin + _start.basis.orthonormalized() * local


## One hand on the wall, the legs swing past beside it.
func _vault(t: float) -> void:
	var local: Vector3 = _going
	var rest: float = (0.5 - t) / maxf(_rate, 0.5)
	var top: float = (_m.feet.inside * _from_start(Vector3(0, _m.act_height, 0))).y
	var edge := Vector3(-0.30, top + 0.03, clampf(local.z, -7.0, -1.0) * rest)
	var over: float = smoothstep(0.10, 0.44, t) * smoothstep(0.94, 0.60, t)
	var hips := Vector3(0.14 * over, lerpf(FigureMotion.HIP_HEIGHT - 0.04, maxf(top + 0.36, 0.70), over), 0.0)
	_trunk(hips, Quaternion(Vector3.BACK, 0.72 * over) * Quaternion(Vector3.RIGHT, -0.12 - 0.30 * over), 14.0 * over, -18.0 * over)
	var tuck: float = smoothstep(0.14, 0.42, t) * smoothstep(0.92, 0.62, t)
	var apart: float = 1.0 - tuck
	_leg(0, lerpf(22.0 - 40.0 * t, 88.0, tuck), lerpf(28.0, 72.0, tuck), 25.0 * tuck, -8.0 * tuck)
	_leg(1, lerpf(-12.0 + 40.0 * t, 74.0, tuck), lerpf(34.0, 42.0, tuck), 25.0 * tuck, 14.0 * tuck)
	if apart > 0.0:
		for i: int in 2:
			var foot: FigureFeet.Foot = _m.feet.feet[i]
			if foot.ankle.y < FigureFeet.ANKLE:
				_foot(i, Vector3(foot.ankle.x, FigureFeet.ANKLE, foot.ankle.z), 0.0, -1.0 if i == 0 else 1.0)
	var leans: float = smoothstep(0.06, 0.30, t) * smoothstep(0.80, 0.62, t)
	_m.hands().guide(0, (_m.chest * Vector3(-0.26, -0.30, -0.22)).lerp(edge, leans), Vector3(-0.8, 0.2, 0.7), 1.0, 0.35)
	_m.hands().guide(1, _m.chest * Vector3(0.36 + 0.20 * over, -0.20 + 0.26 * over, -0.22), Vector3(0.6, -0.8, 0.5), 1.0, 0.4)


## Breast stroke; without speed the swimmer stands upright and treads water.
func _swim(delta: float) -> void:
	var local: Vector3 = _m.feet.inside.basis * _m.velocity
	var flat: float = clampf(_flat.follow(Vector3(smoothstep(0.15, 0.65, Vector2(local.x, local.z).length()), 0, 0), delta).x, 0.0, 1.0)
	var beat: float = fposmod(_m.act_time / STROKE_SECONDS, 1.0)
	var stroke: PackedFloat32Array = _keys(STROKE, beat)
	var kick: PackedFloat32Array = _keys(KICK, beat)
	var breath: float = smoothstep(0.10, 0.36, beat) * smoothstep(0.70, 0.45, beat)
	var round_about: float = _m.act_time * 4.2
	var surface: float = SWIM_DEPTH * _m.feet.inside.basis.y.length()
	var pitch: float = lerpf(10.0, 72.0 - 13.0 * breath, flat)
	var hips := Vector3(0, surface - lerpf(0.585 + 0.012 * sin(round_about), 0.185 - 0.02 * breath, flat), 0.36 * flat)
	_trunk(hips, Quaternion(Vector3.RIGHT, -deg_to_rad(pitch)), lerpf(4.0, -9.0, flat), lerpf(-10.0, -52.0 + 8.0 * breath, flat))
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		var circle: float = round_about + (PI if i == 0 else 0.0)
		_leg(i, lerpf(34.0 + 16.0 * sin(circle), kick[0], flat), lerpf(56.0 + 26.0 * cos(circle), kick[1], flat), lerpf(20.0, kick[3], flat), side * lerpf(16.0, kick[2], flat))
		var hand := Vector3(side * stroke[0], stroke[1], -stroke[2])
		var scull := Vector3(side * (0.40 + 0.11 * sin(round_about * 0.8)), 0.0 + 0.03 * cos(round_about * 0.8), -0.24)
		_m.hands().guide(i, _m.chest * scull.lerp(hand, flat), _m.chest.basis * Vector3(side, -0.35, lerpf(0.2, -0.1, flat)), 1.0, 0.12)


## On the seat down a slope, one hand behind.
func _slide() -> void:
	var t: float = _m.act_time
	var slope := Quaternion(Vector3.RIGHT, atan(clampf(_m.slope.x, -1.2, 0.3)))
	var shake: float = 0.02 * sin(t * 17.0) + 0.02 * sin(t * 11.0 + 1.0)
	_trunk(slope * Vector3(0, 0.150 + shake * 0.3, 0.16), Quaternion(Vector3.RIGHT, 0.36 + shake), 26.0, 10.0)
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		_foot(i, slope * Vector3(side * 0.13, 0.085 + 0.012 * sin(t * 13.0 + side), -0.66 if i == 0 else -0.46), atan(clampf(_m.slope.x, -1.2, 0.3)) + 0.25, side)
	_m.hands().guide(0, slope * Vector3(-0.36, 0.05, 0.44), Vector3(-0.8, 0.3, 0.8), 1.0, 0.15)
	_m.hands().guide(1, _m.chest * Vector3(0.44 + shake, 0.02 + shake * 2.0, -0.30), Vector3(0.7, -0.8, 0.3), 1.0, 0.3)


## One knee on the ground; the right hand picks something and brings it up.
func _kneel(t: float) -> void:
	var pick: float = 0.5 - 0.5 * cos(t * TAU / 1.7)
	pick = smoothstep(0.1, 0.9, pick)
	_trunk(Vector3(0.0, 0.500 - 0.02 * pick, 0.12), Quaternion(Vector3.RIGHT, -deg_to_rad(16.0 + 14.0 * pick)), 26.0 + 14.0 * pick, 16.0)
	_foot(0, Vector3(-0.13, FigureFeet.ANKLE, -0.30), 0.0, -1.0)
	_foot(1, Vector3(0.115, 0.125, 0.52), -1.15, 0.3)
	_m.turn(FigureRig.TOES_R, Quaternion(Vector3.RIGHT, 1.0))
	var knee: Vector3 = _bones.get_bone_global_pose(FigureRig.SHIN_L).origin
	_m.hands().guide(0, knee + Vector3(-0.01, 0.10, 0.02), Vector3(-1.0, -0.1, 0.5), 1.0, 0.45)
	_m.hands().guide(1, Vector3(0.05, 0.46, -0.24).lerp(Vector3(0.13, 0.08, -0.46), pick), Vector3(1.0, -0.2, 0.5), 1.0, 0.55 + 0.5 * (1.0 - pick))


## A pose from outside, see GivenPose.
func _given(g: GivenPose) -> void:
	var into: Transform3D = _bones.transform.affine_inverse()
	_trunk(into * g.hips, g.turn, g.curl, g.head)
	if g.twist != 0.0 or g.look != 0.0:
		var half := Quaternion(Vector3.UP, g.twist * 0.5) * Quaternion(Vector3.RIGHT, -deg_to_rad(g.curl) * 0.5)
		_m.turn(FigureRig.SPINE, half)
		_m.turn(FigureRig.CHEST, half)
		_m.chest = _m.pelvis * Transform3D(Basis(half), FigureRig.offset(FigureRig.SPINE)) * Transform3D(Basis(half), _bones.get_bone_pose_position(FigureRig.CHEST))
		var bow: float = -deg_to_rad(g.head)
		_m.set_head(Quaternion(Vector3.UP, g.look * 0.45) * Quaternion(Vector3.RIGHT, bow * 0.45), Quaternion(Vector3.UP, g.look * 0.55) * Quaternion(Vector3.RIGHT, bow * 0.55))
	for i: int in 2:
		var ankle: Vector3 = into * g.ankles[i]
		_m.feet.feet[i].ankle = ankle
		_m.place_leg(i, _m.pelvis.basis.transposed(), ankle, g.tilts[i], g.yaws[i], g.toes[i])
		if g.fingers == Vector3.ZERO:
			_m.hands().guide(i, into * g.hands[i], g.elbows[i], 1.0, g.closed)
		else:
			_m.hands().lay(i, into * g.hands[i], g.elbows[i], 1.0, g.fingers, g.palm, g.closed)


# --- helpers


## Smooth value of all columns at time t; rows start with their time.
static func _keys(table: Array[Array], t: float) -> PackedFloat32Array:
	var i: int = 0
	while i < table.size() - 2 and t > float(table[i + 1][0]):
		i += 1
	var a: Array = table[i]
	var b: Array = table[i + 1]
	var before: Array = table[maxi(i - 1, 0)]
	var after: Array = table[mini(i + 2, table.size() - 1)]
	var result := PackedFloat32Array()
	for k: int in range(1, a.size()):
		result.append(cubic_interpolate_in_time(a[k], b[k], before[k], after[k], clampf((t - a[0]) / (b[0] - a[0]), 0.0, 1.0),
			1.0, (float(before[0]) - float(a[0])) / (float(b[0]) - float(a[0])), (float(after[0]) - float(a[0])) / (float(b[0]) - float(a[0]))))
	return result


## Hips, back and head. curl and head: degrees forward, against the part below.
func _trunk(hips: Vector3, how: Quaternion, curl: float, head: float) -> void:
	_m.pelvis = Transform3D(Basis(how), hips)
	_bones.set_bone_pose_position(FigureRig.HIPS, hips)
	_m.turn(FigureRig.HIPS, how)
	var half := Quaternion(Vector3.RIGHT, -deg_to_rad(curl) * 0.5)
	_m.turn(FigureRig.SPINE, half)
	_m.turn(FigureRig.CHEST, half)
	_m.chest = _m.pelvis * Transform3D(Basis(half), FigureRig.offset(FigureRig.SPINE)) * Transform3D(Basis(half), _bones.get_bone_pose_position(FigureRig.CHEST))
	_m.set_head(Quaternion(Vector3.RIGHT, -deg_to_rad(head) * 0.45), Quaternion(Vector3.RIGHT, -deg_to_rad(head) * 0.55))
	for i: int in 2:
		_m.turn(FigureRig.COLLAR_L if i == 0 else FigureRig.COLLAR_R, Quaternion.IDENTITY)


## A free leg by its joints, degrees. toes: pointed down; apart: to the right.
func _leg(i: int, hip: float, knee: float, toes: float, apart: float) -> void:
	var thigh: int = FigureRig.THIGH_L if i == 0 else FigureRig.THIGH_R
	var upper: Quaternion = Quaternion(Vector3.BACK, deg_to_rad(apart)) * Quaternion(Vector3.RIGHT, deg_to_rad(hip))
	var lower := Quaternion(Vector3.RIGHT, -deg_to_rad(maxf(knee, 1.0)))
	_m.turn(thigh, upper)
	_m.turn(thigh + 1, lower)
	_m.turn(thigh + 2, Quaternion(Vector3.RIGHT, -deg_to_rad(toes)))
	_m.turn(thigh + 3, Quaternion.IDENTITY)
	var shin: Transform3D = _m.pelvis * Transform3D(Basis(upper), FigureRig.offset(thigh)) * Transform3D(Basis(lower), FigureRig.offset(thigh + 1))
	_m.feet.feet[i].ankle = shin * FigureRig.offset(thigh + 2)


## A leg that hangs or climbs stretches softly, it does not snap straight. share: 0 = as told.
func _soft(i: int, ankle: Vector3, share: float) -> Vector3:
	var hip: Vector3 = _m.pelvis * FigureRig.offset(FigureRig.THIGH_L if i == 0 else FigureRig.THIGH_R)
	return ankle.lerp(hip + FigureFeet.soft_reach(ankle - hip), share)


## A leg whose ankle is at a certain place.
func _foot(i: int, ankle: Vector3, tilt: float, side: float) -> void:
	_m.feet.feet[i].ankle = ankle
	_m.feet.feet[i].yaw = -side * 0.14
	_m.place_leg(i, _m.pelvis.basis.transposed(), ankle, tilt, -side * 0.14, 0.0)


## Lowest point of the body, metres over the origin.
func _lowest() -> float:
	var low: float = INF
	for one: Array in TOUCHING:
		var p: Vector3 = _bones.get_bone_global_pose(one[0]) * ((one[1] as Vector3) - FigureRig.JOINTS[one[0]])
		low = minf(low, p.y - float(one[2]))
	return low


func _shift(way: Vector3) -> void:
	_m.pelvis.origin += way
	_m.chest.origin += way
	_bones.set_bone_pose_position(FigureRig.HIPS, _m.pelvis.origin)
	for foot: FigureFeet.Foot in _m.feet.feet:
		foot.ankle += way
