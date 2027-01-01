class_name FigureGrips
extends RefCounted
## Hands that hold a tool. FigureMotion.grips says where: a handle along the y
## axis with the thumb towards +y. The arm bends to it, the fingers close around
## it, and shoulder and trunk come along when the place is far away.

## Elbow to wrist and shoulder to elbow, metres.
const FOREARM: float = 0.2501
const UPPER_ARM: float = 0.2869
## Metres from the shoulder that a palm reaches with ease.
const REACH: float = 0.56
## The middle finger, seen from the wrist to the front.
const MIDDLE: float = -0.002
## An arm is never stretched further than this share.
const LONGEST: float = 0.965
## From this share on the trunk helps.
const HELP_FROM: float = 0.90
## Smallest angle between a handle and the fingers' direction: it may lie
## across the palm at a slant, so the wrist bends less.
const SLANT: float = 0.90
const SECONDS: float = 0.14
const MOST_LEAN := Vector3(0.75, 0.60, 0.30)

## Help of the trunk, radians: forward, turned to the left, over to the left.
var lean := Vector3.ZERO

var _m: FigureMotion
var _bones: Skeleton3D
var _weight := Vector2.ZERO
var _goals: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D.IDENTITY]
## Turn of the handle inside each fist.
var _inside: Array[Quaternion] = [_usual(), _usual()]


func _init(motion: FigureMotion, bones: Skeleton3D) -> void:
	_m = motion
	_bones = bones


static func _usual() -> Quaternion:
	return Quaternion(Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP))


func busy() -> bool:
	return _weight != Vector2.ZERO


## How far along `ahead` from `from` a hand can hold a handle, when its arm shall be stretched by that share of its length.
func farthest(i: int, from: Vector3, ahead: Vector3, share_of_arm: float) -> float:
	var hand: int = FigureRig.HAND_L if i == 0 else FigureRig.HAND_R
	var wrist: Vector3 = _bones.get_bone_global_pose(hand).origin
	var shoulder: Vector3 = _bones.get_bone_global_pose(hand - 2).origin
	var to: Vector3 = from - (place(i).origin - wrist) - shoulder
	var beside: float = to.dot(ahead)
	var reach: float = share_of_arm * (UPPER_ARM + FOREARM)
	return -beside + sqrt(maxf(beside * beside - to.length_squared() + reach * reach, 0.0))


## Share with which a hand holds something now.
func share(i: int) -> float:
	return smoothstep(0.0, 1.0, _weight[i])


func advance(delta: float) -> void:
	var held: bool = _m.grips.size() == 2
	var into: Transform3D = _bones.transform.affine_inverse()
	var pull := Vector3.ZERO
	var slack: bool = true
	for i: int in 2:
		var goal: float = clampf(_m.grip_weight[i], 0.0, 1.0) if held else 0.0
		if goal > 0.0:
			_goals[i] = into * _m.grip_now(i)
			_goals[i].basis = _goals[i].basis.orthonormalized()
		_weight[i] = move_toward(_weight[i], goal, delta / SECONDS)
		if _weight[i] <= 0.0:
			_inside[i] = _usual()
			continue
		var far: Vector3 = hold(i, _goals[i], share(i))
		var missing: float = far.length() - HELP_FROM * (UPPER_ARM + FOREARM)
		slack = slack and missing < -0.03
		if missing > 0.0 and _m.grips_lean:
			var side: float = -1.0 if i == 0 else 1.0
			var way: Vector3 = far.normalized() * missing * share(i)
			pull += Vector3(-way.z + 0.8 * maxf(-way.y, 0.0), -way.z * side * 1.4, -way.x)
	if pull != Vector3.ZERO:
		lean += pull * minf(14.0 * delta, 0.5)
	elif slack:
		lean *= exp(-(2.5 if busy() else 7.0) * delta)
	lean = lean.clamp(Vector3(0.0, -MOST_LEAN.y, -MOST_LEAN.z), MOST_LEAN)


## Closes one hand around a handle (skeleton space). Returns the way from the
## shoulder to the wrist before the shoulder helped.
func hold(i: int, handle: Transform3D, how_much: float) -> Vector3:
	var collar: int = FigureRig.COLLAR_L if i == 0 else FigureRig.COLLAR_R
	var arm: int = collar + 1
	var side: float = -1.0 if i == 0 else 1.0
	var palm: Vector3 = _palm(i)
	var before: Array[Quaternion] = []
	for bone: int in range(collar, collar + 4):
		before.append(_bones.get_bone_pose_rotation(bone))
	var usual: Quaternion = before[0]
	var shoulder: Vector3 = _m.chest * (_bones.get_bone_pose_position(collar) + usual * FigureRig.offset(arm))
	var toward: Vector3 = (handle.origin - shoulder).normalized()
	var wrist: Vector3 = handle.origin
	var first := Vector3.ZERO
	var hand := Basis.IDENTITY
	var turned: Quaternion = usual
	var upper := Quaternion.IDENTITY
	var bend := Quaternion.IDENTITY
	for turn: int in 3:
		hand = _hand_on(handle.basis.y, toward)
		wrist = handle.origin - hand * palm
		if turn == 0:
			first = wrist - shoulder
			turned = _shoulder_follows(collar, usual, wrist, first.length())
			shoulder = _m.chest * (_bones.get_bone_pose_position(collar) + turned * FigureRig.offset(arm))
		var whole: Quaternion = Quaternion(_m.chest.basis) * turned
		var high: float = smoothstep(-0.05, 0.35, wrist.y - shoulder.y)
		# Beside the hip the elbow points backwards.
		var hanging: float = smoothstep(0.65, 0.92, -(wrist - shoulder).normalized().dot(_m.chest.basis.y))
		var pole: Vector3 = _m.chest.basis * Vector3(side * (0.50 + 0.55 * high), lerpf(-0.95, 0.0, hanging), lerpf(0.40 - 0.25 * high, 1.0, hanging))
		pole += _m.grip_elbows[i]
		var goal: Vector3 = whole.inverse() * (wrist - shoulder)
		var way: Vector3 = goal
		for k: int in 6:
			var solved: Array[Quaternion] = _bend_arm(way, whole.inverse() * pole, _m.grip_stretch[i])
			upper = solved[0]
			bend = solved[1]
			way += goal - upper * (FigureRig.offset(arm + 1) + bend * FigureRig.offset(arm + 2))
		toward = (whole * upper * bend * FigureRig.offset(arm + 2)).normalized()
	# Half of the turn around the long axis happens in the forearm.
	var fore: Quaternion = Quaternion(_m.chest.basis) * turned * upper * bend
	var local: Quaternion = fore.inverse() * Quaternion(hand)
	var long: Vector3 = FigureRig.offset(arm + 2).normalized()
	var roll: float = 2.0 * atan2(Vector3(local.x, local.y, local.z).dot(long), local.w)
	var half := Quaternion(long, wrapf(roll, -PI, PI) * 0.5)
	_m.turn(collar, before[0].slerp(turned, how_much))
	_m.turn(arm, before[1].slerp(upper, how_much))
	_m.turn(arm + 1, before[2].slerp(bend * half, how_much))
	_m.turn(arm + 2, before[3].slerp(half.inverse() * local, how_much))
	if how_much > 0.3:
		_m.hands().grip(i, FigureFist.around(_m.grip_thick[i]), how_much)
	_inside[i] = Quaternion(hand).inverse() * Quaternion(handle.basis)
	return first


## Middle of what the fist holds, seen from the wrist: a thick shaft lies further out.
func _palm(i: int) -> Vector3:
	var middle: Vector2 = FigureFist.around(_m.grip_thick[i]).middle
	return Vector3(middle.x if i == 1 else -middle.x, middle.y, MIDDLE)


## Fingers go on in the direction of the forearm as far as the handle lets them.
func _hand_on(handle: Vector3, forearm: Vector3) -> Basis:
	var ahead: Vector3 = (forearm - _m.chest.basis.y * 0.12).normalized()
	var across: Vector3 = ahead - handle * handle.dot(ahead)
	if across.length_squared() < 0.0004:
		across = _m.chest.basis.y * -1.0 - handle * handle.dot(-_m.chest.basis.y)
	across = across.normalized()
	var angle: float = clampf(acos(clampf(ahead.dot(handle), -1.0, 1.0)), SLANT, PI - SLANT)
	var fingers: Vector3 = handle * cos(angle) + across * sin(angle)
	var y: Vector3 = -fingers
	var z: Vector3 = -(handle - fingers * handle.dot(fingers)).normalized()
	return Basis(y.cross(z), y, z)


## The shoulder rises with the arm and turns towards what is far away.
func _shoulder_follows(collar: int, usual: Quaternion, wrist: Vector3, far: float) -> Quaternion:
	var to: Vector3 = _m.chest.affine_inverse() * wrist - _bones.get_bone_pose_position(collar)
	var side: float = -1.0 if collar == FigureRig.COLLAR_L else 1.0
	var risen: Quaternion = FigureShoulder.reach(to - usual * FigureRig.offset(collar + 1), side) * usual
	var from: Vector3 = risen * FigureRig.offset(collar + 1)
	var angle: float = from.angle_to(to)
	if angle < 0.01:
		return risen
	var much: float = 0.40 * smoothstep(0.75, 1.02, far / (UPPER_ARM + FOREARM))
	return Quaternion(from.cross(to).normalized(), minf(angle * 0.5, much)) * risen


func _bend_arm(way: Vector3, pole: Vector3, longest: float) -> Array[Quaternion]:
	const A: float = UPPER_ARM
	const B: float = FOREARM
	var far: float = clampf(way.length(), 0.10, (A + B) * longest)
	var aim: Vector3 = way.normalized()
	var at_shoulder: float = acos(clampf((A * A + far * far - B * B) / (2.0 * A * far), -1.0, 1.0))
	var at_hand: float = acos(clampf((B * B + far * far - A * A) / (2.0 * B * far), -1.0, 1.0))
	var z: Vector3 = (pole - aim * pole.dot(aim)).normalized()
	var y: Vector3 = -aim
	return [Quaternion(Basis(y.cross(z), y, z).orthonormalized()) * Quaternion(Vector3.RIGHT, -at_shoulder), Quaternion(Vector3.RIGHT, at_shoulder + at_hand)]


## Where a hand really is, as a handle in the figure's own space.
func place(i: int) -> Transform3D:
	var hand: Transform3D = _bones.get_bone_global_pose(FigureRig.HAND_L if i == 0 else FigureRig.HAND_R)
	var result: Transform3D = _bones.transform * hand * Transform3D(Basis(_inside[i]), _palm(i))
	result.basis = result.basis.orthonormalized()
	return result
