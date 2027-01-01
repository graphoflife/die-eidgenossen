class_name FigureRig
extends RefCounted
## The bones of every figure and which bones move which part of the body.
## A figure looks along -z; left is -x. All bones rest without rotation.

enum {HIPS, SPINE, CHEST, NECK, HEAD, HAT, FEATHER, EYE_L, EYE_R,
	COLLAR_L, ARM_L, FOREARM_L, HAND_L, FINGERS_L, TIPS_L, THUMB_L,
	COLLAR_R, ARM_R, FOREARM_R, HAND_R, FINGERS_R, TIPS_R, THUMB_R,
	THIGH_L, SHIN_L, FOOT_L, TOES_L, THIGH_R, SHIN_R, FOOT_R, TOES_R,
	SKIRT_FL, SKIRT_FR, SKIRT_BL, SKIRT_BR, SWORD, BAG, CAPE, HILT, HEM_L, HEM_R, HEM_BL, HEM_BR,
	BEND_ELBOW_L, BEND_ELBOW_R, BEND_KNEE_L, BEND_KNEE_R, BEND_ARM_L, BEND_ARM_R, BEND_HIP_L, BEND_HIP_R,
	ENDS_L, ENDS_R, THUMB_END_L, THUMB_END_R}

## Parts that hang on several bones; every smaller number is one single bone.
enum Part {TORSO = 100, NECKLINE, ARM, HAND, LEG, SHOE, SKIRT, CAPE_CLOTH, PALM, THUMB}

const NAMES: Array[String] = ["hips", "spine", "chest", "neck", "head", "hat", "feather", "eye_l", "eye_r",
	"collar_l", "arm_l", "forearm_l", "hand_l", "fingers_l", "tips_l", "thumb_l",
	"collar_r", "arm_r", "forearm_r", "hand_r", "fingers_r", "tips_r", "thumb_r",
	"thigh_l", "shin_l", "foot_l", "toes_l", "thigh_r", "shin_r", "foot_r", "toes_r",
	"skirt_fl", "skirt_fr", "skirt_bl", "skirt_br", "sword", "bag", "cape", "hilt", "hem_l", "hem_r", "hem_bl", "hem_br",
	"bend_elbow_l", "bend_elbow_r", "bend_knee_l", "bend_knee_r", "bend_arm_l", "bend_arm_r", "bend_hip_l", "bend_hip_r",
	"ends_l", "ends_r", "thumb_end_l", "thumb_end_r"]
const PARENTS: Array[int] = [-1, HIPS, SPINE, CHEST, NECK, HEAD, HAT, HEAD, HEAD,
	CHEST, COLLAR_L, ARM_L, FOREARM_L, HAND_L, FINGERS_L, HAND_L,
	CHEST, COLLAR_R, ARM_R, FOREARM_R, HAND_R, FINGERS_R, HAND_R,
	HIPS, THIGH_L, SHIN_L, FOOT_L, HIPS, THIGH_R, SHIN_R, FOOT_R,
	HIPS, HIPS, HIPS, HIPS, HIPS, HIPS, CHEST, SWORD, SKIRT_FL, SKIRT_FR, SKIRT_BL, SKIRT_BR,
	ARM_L, ARM_R, THIGH_L, THIGH_R, COLLAR_L, COLLAR_R, HIPS, HIPS,
	TIPS_L, TIPS_R, THUMB_L, THUMB_R]
## Where each joint is when the figure stands straight, metres, for 1.80 m.
const JOINTS: Array[Vector3] = [Vector3(0, 0.94, 0), Vector3(0, 1.06, 0.005), Vector3(0, 1.24, 0.010), Vector3(0, 1.490, 0.022), Vector3(0, 1.615, 0.012),
	Vector3(0, 1.735, 0), Vector3(0.095, 1.775, 0.02), Vector3(-0.0315, 1.682, -0.071), Vector3(0.0315, 1.682, -0.071),
	Vector3(-0.025, 1.455, 0.0), Vector3(-0.172, 1.432, 0.010), Vector3(-0.204, 1.147, 0.018), Vector3(-0.222, 0.898, 0.004), Vector3(-0.226, 0.812, -0.002), Vector3(-0.223, 0.770, -0.002), Vector3(-0.212, 0.868, -0.024),
	Vector3(0.025, 1.455, 0.0), Vector3(0.172, 1.432, 0.010), Vector3(0.204, 1.147, 0.018), Vector3(0.222, 0.898, 0.004), Vector3(0.226, 0.812, -0.002), Vector3(0.223, 0.770, -0.002), Vector3(0.212, 0.868, -0.024),
	Vector3(-0.092, 0.910, 0), Vector3(-0.096, 0.495, -0.004), Vector3(-0.098, 0.09, 0.012), Vector3(-0.102, 0.026, -0.113),
	Vector3(0.092, 0.910, 0), Vector3(0.096, 0.495, -0.004), Vector3(0.098, 0.09, 0.012), Vector3(0.102, 0.026, -0.113),
	Vector3(-0.05, 1.02, -0.06), Vector3(0.05, 1.02, -0.06), Vector3(-0.05, 1.02, 0.06), Vector3(0.05, 1.02, 0.06),
	Vector3(-0.19, 1.0, 0.0), Vector3(0.19, 1.04, 0.05), Vector3(0, 1.44, 0.05), Vector3(-0.215, 1.03, -0.055),
	Vector3(-0.05, 0.50, -0.06), Vector3(0.05, 0.50, -0.06), Vector3(-0.05, 0.50, 0.06), Vector3(0.05, 0.50, 0.06),
	Vector3(-0.204, 1.147, 0.018), Vector3(0.204, 1.147, 0.018), Vector3(-0.096, 0.495, -0.004), Vector3(0.096, 0.495, -0.004),
	Vector3(-0.172, 1.432, 0.010), Vector3(0.172, 1.432, 0.010), Vector3(-0.092, 0.910, 0), Vector3(0.092, 0.910, 0),
	Vector3(-0.222, 0.738, -0.002), Vector3(0.222, 0.738, -0.002), Vector3(-0.2085, 0.8225, -0.041), Vector3(0.2085, 0.8225, -0.041)]
## The bend of a joint runs from here to there, metres of height. Only
## a hand's width, so that upper arm and forearm, thigh and shin stay straight.
const ELBOW_BOW := Vector2(1.197, 1.100)
const KNEE_BOW := Vector2(0.558, 0.440)
const HIP_BOW := Vector2(0.985, 0.780)
## The shoulder, measured slanting from the neck to the armpit. Below the first two
## heights the trunk stays with the chest; below the other two the sleeve is only arm. Between
## them the sleeve is tucked in at the armpit.
const SHOULDER_BOW := Vector2(0.050, 0.215)
const ARMPIT := Vector2(1.330, 1.465)
const TUCKED := Vector2(1.240, 1.320)
## The armpit side of the sleeve goes over from chest to arm in one long straight pull, as
## a stretched muscle does: a rounded bend there would bulge like a second elbow. Heights.
const PULLED := Vector2(1.410, 1.190)
## Share of that pull; with all of it the shoulder tears when the arm points forward.
const PULL: float = 0.5


static func make_skeleton() -> Skeleton3D:
	var skeleton := Skeleton3D.new()
	for i: int in NAMES.size():
		skeleton.add_bone(NAMES[i])
		skeleton.set_bone_parent(i, PARENTS[i])
		skeleton.set_bone_rest(i, Transform3D(Basis.IDENTITY, offset(i)))
	skeleton.reset_bone_poses()
	return skeleton


## From the parent joint to this one.
static func offset(bone: int) -> Vector3:
	return JOINTS[bone] - (JOINTS[PARENTS[bone]] if PARENTS[bone] >= 0 else Vector3.ZERO)


## Adds the four bones and weights that hold a point of this part.
static func hold(part: int, p: Vector3, bones: PackedInt32Array, weights: PackedFloat32Array) -> void:
	var left: bool = p.x < 0.0
	match part:
		Part.TORSO:
			_torso(p, bones, weights)
		Part.NECKLINE:
			# The throat follows the head before the back of the neck does.
			var tilted: float = p.y - p.z * 0.5
			var head: float = smoothstep(1.545, 1.600, tilted)
			var chest: float = smoothstep(1.520, 1.462, p.y)
			_add(bones, weights, HEAD, head, NECK, (1.0 - head) * (1.0 - chest), CHEST, (1.0 - head) * chest)
		Part.ARM:
			_arm(p, COLLAR_L if left else COLLAR_R, bones, weights)
		Part.HAND:
			_hand(p, HAND_L if left else HAND_R, bones, weights)
		Part.PALM:
			var grown: float = smoothstep(0.935, 0.880, p.y)
			_add(bones, weights, HAND_L if left else HAND_R, grown, FOREARM_L if left else FOREARM_R, 1.0 - grown)
		Part.THUMB:
			var end: float = smoothstep(0.831, 0.814, p.y)
			_add(bones, weights, THUMB_L if left else THUMB_R, 1.0 - end, THUMB_END_L if left else THUMB_END_R, end)
		Part.LEG:
			_leg(p, THIGH_L if left else THIGH_R, bones, weights)
		Part.SHOE:
			var toes: float = smoothstep(-0.095, -0.135, p.z)
			var shin: float = smoothstep(0.085, 0.165, p.y)
			var foot: int = FOOT_L if left else FOOT_R
			_add(bones, weights, foot, (1.0 - toes) * (1.0 - shin), foot + 1, toes * (1.0 - shin), foot - 1, shin)
		Part.SKIRT:
			_skirt(p, bones, weights)
		Part.CAPE_CLOTH:
			var free: float = smoothstep(1.42, 1.22, p.y)
			_add(bones, weights, CHEST, 1.0 - free, CAPE, free)
		_:
			_add(bones, weights, part, 1.0)


## Between two bones that bend: the first, the half bone, the second. t: 0-1 along the bow.
static func _bow(bones: PackedInt32Array, weights: PackedFloat32Array, t: float, above: int, middle: int, below: int) -> void:
	var first: float = smoothstep(0.55, 0.0, t)
	var last: float = smoothstep(0.45, 1.0, t)
	_add(bones, weights, above, first, middle, 1.0 - first - last, below, last)


## Around the shoulder trunk and sleeve hold on to the same bones in the same way.
static func _shoulder(p: Vector3, of_arm: bool, bones: PackedInt32Array, weights: PackedFloat32Array) -> void:
	var left: int = 0 if p.x < 0.0 else 1
	var t: float = inverse_lerp(SHOULDER_BOW.x, SHOULDER_BOW.y, absf(p.x) - (p.y - 1.40) * 0.45)
	t = clampf(t, 0.0, 1.0)
	t = lerpf(1.0, t, smoothstep(TUCKED.x, TUCKED.y, p.y)) if of_arm else t * smoothstep(ARMPIT.x, ARMPIT.y, p.y)
	var chest: float = smoothstep(0.42, 0.0, t)
	var arm: float = smoothstep(0.50, 1.0, t)
	var middle: float = smoothstep(0.25, 0.70, t) * (1.0 - arm)
	var collar: float = maxf(1.0 - chest - arm - middle, 0.0)
	if of_arm:
		var axis: float = 0.172 + (1.432 - p.y) * 0.112
		var inner: float = smoothstep(0.012, -0.030, absf(p.x) - axis) * smoothstep(1.460, 1.400, p.y)
		var pull: float = smoothstep(PULLED.x, PULLED.y, p.y)
		inner *= PULL
		chest = lerpf(chest, 1.0 - pull, inner)
		arm = lerpf(arm, pull, inner)
		middle *= 1.0 - inner
		collar *= 1.0 - inner
	_add(bones, weights, CHEST, chest, COLLAR_L if left == 0 else COLLAR_R, collar, BEND_ARM_L + left, middle, ARM_L if left == 0 else ARM_R, arm)


static func _add(bones: PackedInt32Array, weights: PackedFloat32Array, a: int, wa: float, b: int = 0, wb: float = 0.0, c: int = 0, wc: float = 0.0, d: int = 0, wd: float = 0.0) -> void:
	bones.append(a)
	bones.append(b)
	bones.append(c)
	bones.append(d)
	var sum: float = 1.0 / maxf(wa + wb + wc + wd, 0.0001)
	weights.append(wa * sum)
	weights.append(wb * sum)
	weights.append(wc * sum)
	weights.append(wd * sum)


static func _torso(p: Vector3, bones: PackedInt32Array, weights: PackedFloat32Array) -> void:
	var side: float = absf(p.x)
	var hips: float = smoothstep(1.13, 0.98, p.y)
	var chest: float = smoothstep(1.12, 1.31, p.y)
	# The outer shoulder rises and turns with collarbone and arm.
	var collar: float = smoothstep(0.075, 0.165, side) * smoothstep(1.27, 1.40, p.y)
	var neck: float = smoothstep(1.475, 1.55, p.y) * (1.0 - collar)
	var left: bool = p.x < 0.0
	if p.y < 1.27:
		_add(bones, weights, HIPS, hips, SPINE, (1.0 - hips) * (1.0 - chest), CHEST, chest)
		return
	if side > 0.03 and p.y < 1.475:
		_shoulder(p, false, bones, weights)
		return
	var arm: float = collar * smoothstep(0.155, 0.215, side) * 0.55
	_add(bones, weights, CHEST, (1.0 - collar) * (1.0 - neck), COLLAR_L if left else COLLAR_R, collar - arm, ARM_L if left else ARM_R, arm, NECK, neck)


static func _arm(p: Vector3, collar: int, bones: PackedInt32Array, weights: PackedFloat32Array) -> void:
	if p.y > ELBOW_BOW.x:
		_shoulder(p, true, bones, weights)
	elif p.y > 1.02:
		_bow(bones, weights, inverse_lerp(ELBOW_BOW.x, ELBOW_BOW.y, p.y), collar + 1, BEND_ELBOW_L if p.x < 0.0 else BEND_ELBOW_R, collar + 2)
	else:
		var hand: float = smoothstep(0.925, 0.872, p.y)
		_add(bones, weights, collar + 2, 1.0 - hand, collar + 3, hand)


## The fingers; the thumb is a part of its own.
static func _hand(p: Vector3, hand: int, bones: PackedInt32Array, weights: PackedFloat32Array) -> void:
	var fingers: float = smoothstep(0.826, 0.800, p.y)
	var tips: float = smoothstep(0.780, 0.760, p.y) * fingers
	var ends: float = smoothstep(0.745, 0.731, p.y) * tips
	_add(bones, weights, hand, 1.0 - fingers, hand + 1, fingers - tips, hand + 2, tips - ends, ENDS_L if hand == HAND_L else ENDS_R, ends)


static func _leg(p: Vector3, thigh: int, bones: PackedInt32Array, weights: PackedFloat32Array) -> void:
	var right: int = 0 if p.x < 0.0 else 1
	if p.y > 0.72:
		# Buttock and groin stay with the pelvis longer than the outer thigh.
		_bow(bones, weights, clampf(inverse_lerp(HIP_BOW.x, HIP_BOW.y, p.y + p.z * 0.35), 0.0, 1.0), HIPS, BEND_HIP_L + right, thigh)
	elif p.y > 0.26:
		_bow(bones, weights, clampf(inverse_lerp(KNEE_BOW.x, KNEE_BOW.y, p.y), 0.0, 1.0), thigh, BEND_KNEE_L + right, thigh + 1)
	else:
		var foot: float = smoothstep(0.165, 0.075, p.y)
		_add(bones, weights, thigh + 1, 1.0 - foot, thigh + 2, foot)


## Skirts hang on four hinges at the waist, which the legs push outwards. The
## front of a long one also bends at the knee, for sitting and kneeling.
static func _skirt(p: Vector3, bones: PackedInt32Array, weights: PackedFloat32Array) -> void:
	if p.y > 1.03:
		_torso(p, bones, weights)
		return
	var free: float = smoothstep(1.03, 0.90, p.y)
	var right: float = smoothstep(-0.10, 0.10, p.x)
	var back: float = smoothstep(-0.09, 0.09, p.z)
	# Weights for four hinges; the hips keep what is left near the waist.
	var w: Array[float] = [(1.0 - right) * (1.0 - back), right * (1.0 - back), (1.0 - right) * back, right * back]
	if free < 1.0:
		var nearest: int = (SKIRT_FL if back < 0.5 else SKIRT_BL)
		var share: float = maxf(back, 1.0 - back)
		_add(bones, weights, HIPS, 1.0 - free * share, nearest, free * share * (1.0 - right), nearest + 1, free * share * right)
		return
	var fold: float = smoothstep(0.72, 0.30, p.y)
	if fold <= 0.0:
		_add(bones, weights, SKIRT_FL, w[0], SKIRT_FR, w[1], SKIRT_BL, w[2], SKIRT_BR, w[3])
	elif back <= 0.0:
		_add(bones, weights, SKIRT_FL, w[0] * (1.0 - fold), SKIRT_FR, w[1] * (1.0 - fold), HEM_L, w[0] * fold, HEM_R, w[1] * fold)
	elif back >= 1.0:
		_add(bones, weights, SKIRT_BL, w[2] * (1.0 - fold), SKIRT_BR, w[3] * (1.0 - fold), HEM_BL, w[2] * fold, HEM_BR, w[3] * fold)
	else:
		# So low a skirt is wide: a point at the side belongs to one leg only.
		var leg: int = 0 if right < 0.5 else 1
		_add(bones, weights, SKIRT_FL + leg, (1.0 - back) * (1.0 - fold), HEM_L + leg, (1.0 - back) * fold, SKIRT_BL + leg, back * (1.0 - fold), HEM_BL + leg, back * fold)
