class_name BodyCapsules
extends RefCounted
## The body and its gear as round-ended rods that follow the bones. The cloak
## lies on them: cloak.gd for its few points, cloak.gdshader for all others.

enum For {ALL, LEFT, RIGHT, LOW, LOW_LEFT, LOW_RIGHT, FOREARM}

const COUNT: int = 21
## Hips and legs, and the left forearm, touch the cloak from here downwards, share of its length.
const LOW_FROM: float = 0.30
const FOREARM_FROM: float = 0.22
## The lid of the bag sticks out backwards: cloth lies on top of it instead of beside it.
const LID: int = 20
## The scabbard does so too when it lies flat, as in a boat.
const SCABBARD: int = 16
## Cloth up to this far inside of the scabbard is lifted over it, metres.
const BEHIND: float = 0.16
## The same for the left arm, which the cloak covers.
const SLEEVED: Array[int] = [6, 7]
const PACKED: Array[int] = [18, 19, LID]
const BEHIND_ARM: float = 0.12
## Thin rods slip through between two corners more easily: a little more distance.
const NARROW: Array[int] = [7, 8, 10, 11, SCABBARD]
const THIN: float = 0.006
## The elbow is pointed; the cloth keeps this much more room there.
const ELBOW: float = 0.018
const UPPER_ARMS: Array[int] = [6, 9]
## Upward share of the trunk's direction where it counts as leaning, and as lying.
const TILT_FROM: float = 0.77
const TILT_ALL: float = 0.45
## Bone, from, to (standing figure, metres), radius there and there, which part of the cloak it can touch.
const RODS: Array[Array] = [
	[FigureRig.CHEST, Vector3(-0.072, 1.370, 0.018), Vector3(-0.062, 1.240, 0.012), 0.116, 0.104, For.ALL],
	[FigureRig.CHEST, Vector3(0.072, 1.370, 0.018), Vector3(0.062, 1.240, 0.012), 0.116, 0.104, For.ALL],
	[FigureRig.SPINE, Vector3(-0.050, 1.230, 0.010), Vector3(-0.052, 1.080, 0.004), 0.100, 0.092, For.ALL],
	[FigureRig.SPINE, Vector3(0.050, 1.230, 0.010), Vector3(0.052, 1.080, 0.004), 0.100, 0.092, For.ALL],
	[FigureRig.HIPS, Vector3(-0.060, 1.040, 0.008), Vector3(-0.078, 0.900, 0.045), 0.100, 0.130, For.LOW],
	[FigureRig.HIPS, Vector3(0.060, 1.040, 0.008), Vector3(0.078, 0.900, 0.045), 0.100, 0.130, For.LOW],
	[FigureRig.ARM_L, Vector3(-0.165, 1.408, 0.010), Vector3(-0.204, 1.150, 0.018), 0.076, 0.058, For.LEFT],
	[FigureRig.FOREARM_L, Vector3(-0.204, 1.147, 0.018), Vector3(-0.222, 0.900, 0.004), 0.050, 0.042, For.FOREARM],
	[FigureRig.HAND_L, Vector3(-0.222, 0.880, 0.000), Vector3(-0.222, 0.770, -0.004), 0.040, 0.040, For.LEFT],
	[FigureRig.ARM_R, Vector3(0.165, 1.408, 0.010), Vector3(0.204, 1.150, 0.018), 0.076, 0.058, For.RIGHT],
	[FigureRig.FOREARM_R, Vector3(0.204, 1.147, 0.018), Vector3(0.222, 0.900, 0.004), 0.050, 0.042, For.RIGHT],
	[FigureRig.HAND_R, Vector3(0.222, 0.880, 0.000), Vector3(0.222, 0.770, -0.004), 0.040, 0.040, For.RIGHT],
	[FigureRig.THIGH_L, Vector3(-0.092, 0.900, 0.010), Vector3(-0.096, 0.495, -0.002), 0.096, 0.060, For.LOW_LEFT],
	[FigureRig.THIGH_R, Vector3(0.092, 0.900, 0.010), Vector3(0.096, 0.495, -0.002), 0.096, 0.060, For.LOW_RIGHT],
	[FigureRig.SHIN_L, Vector3(-0.096, 0.495, -0.002), Vector3(-0.098, 0.200, 0.012), 0.080, 0.070, For.LOW_LEFT],
	[FigureRig.SHIN_R, Vector3(0.096, 0.495, -0.002), Vector3(0.098, 0.200, 0.012), 0.080, 0.070, For.LOW_RIGHT],
	[FigureRig.SWORD, Vector3(-0.215, 1.03, -0.055), Vector3(-0.298, 0.400, 0.410), 0.035, 0.029, For.LEFT],
	[FigureRig.SWORD, Vector3(-0.215, 1.05, -0.075), Vector3(-0.195, 1.185, -0.170), 0.026, 0.032, For.LEFT],
	[FigureRig.BAG, Vector3(0.250, 0.900, 0.175), Vector3(0.250, 0.810, 0.175), 0.074, 0.080, For.LOW_RIGHT],
	[FigureRig.BAG, Vector3(0.160, 0.900, 0.080), Vector3(0.160, 0.810, 0.080), 0.074, 0.080, For.LOW_RIGHT],
	[FigureRig.BAG, Vector3(0.249, 0.940, 0.166), Vector3(0.161, 0.940, 0.084), 0.060, 0.060, For.RIGHT]]

## Where they are now, in the space of the skeleton.
var from := PackedVector3Array()
var to := PackedVector3Array()
var thick := PackedVector2Array()
## Middle of the body: hips and chest; cloth is always pushed away from this line.
var hips := Vector3.ZERO
var chest := Vector3.ZERO
## Direction the cloth is measured along: straight up while the trunk is more or
## less upright, along the trunk when it lies or rolls. tilted: 0-1.
var along := Vector3.UP
var tilted: float = 0.0

# The same once more, ready for push_out(): way along each rod, one through its
# squared length, how much thicker it gets, and does it lie flat like the lid.
var _along := PackedVector3Array()
var _per_length := PackedFloat32Array()
var _start := PackedFloat32Array()
var _more := PackedFloat32Array()
var _flat := PackedByteArray()
var _bone := PackedInt32Array()
var _from_rest := PackedVector3Array()
var _to_rest := PackedVector3Array()


func _init(armed: bool) -> void:
	from.resize(COUNT)
	to.resize(COUNT)
	for i: int in COUNT:
		var gear: bool = i >= 16
		var round_it: Vector2 = Vector2(RODS[i][3], RODS[i][4])
		thick.append(round_it if armed or not gear else Vector2.ZERO)
		_start.append(thick[i].x + (THIN if i in NARROW or i == LID else (ELBOW if i in UPPER_ARMS else 0.0)))
		_more.append(thick[i].y - thick[i].x)
		_bone.append(RODS[i][0])
		_from_rest.append(RODS[i][1] - FigureRig.JOINTS[_bone[i]])
		_to_rest.append(RODS[i][2] - FigureRig.JOINTS[_bone[i]])
	_along.resize(COUNT)
	_per_length.resize(COUNT)
	_flat.resize(COUNT)


func follow(bones: Skeleton3D) -> void:
	var before: int = -1
	var pose: Transform3D
	for i: int in COUNT:
		var bone: int = _bone[i]
		if bone != before:
			pose = bones.get_bone_global_pose(bone)
			before = bone
		from[i] = pose * _from_rest[i]
		to[i] = pose * _to_rest[i]
		var axis: Vector3 = to[i] - from[i]
		_along[i] = axis
		_per_length[i] = 1.0 / axis.length_squared()
		_flat[i] = 1 if i == LID or i == SCABBARD and axis.y * axis.y < 0.3 * axis.length_squared() else 0
	hips = bones.get_bone_global_pose(FigureRig.HIPS).origin
	chest = bones.get_bone_global_pose(FigureRig.CHEST) * Vector3(0, 0.12, 0.005)
	var trunk: Vector3 = (chest - hips).normalized()
	tilted = smoothstep(TILT_FROM, TILT_ALL, trunk.y)
	along = Vector3.UP if tilted == 0.0 else (Vector3.UP.lerp(trunk, tilted) if trunk.y > -0.9 else trunk).normalized()


## The rods a point of the cloak can touch. column: 0-1 across the cloak.
func rods_for(column: float, down: float, more: float = 0.04) -> PackedInt32Array:
	var result := PackedInt32Array()
	for i: int in COUNT:
		if thick[i].x > 0.0 and touches(i, column, down, more):
			result.append(i)
	return result


## Corners next to such a part count too: more = how far beside it, share of the width.
static func touches(i: int, column: float, down: float, more: float = 0.04) -> bool:
	var low: bool = down > LOW_FROM - more
	match RODS[i][5]:
		For.LEFT: return column >= 0.36 - more
		For.RIGHT: return column <= 0.45 + more
		For.LOW: return low
		For.FOREARM: return down > FOREARM_FROM - more and column >= 0.36 - more
		For.LOW_LEFT: return low and column >= 0.30 - more
		For.LOW_RIGHT: return low and column <= 0.62 + more
	return true


## Away from the line through the body, across it; over the shoulders also upwards.
func outwards(p: Vector3) -> Vector3:
	var t: float = clampf((p - hips).dot(along) / maxf((chest - hips).dot(along), 0.05), -0.8, 1.3)
	var out: Vector3 = p - hips.lerp(chest, t)
	out += along * (maxf((p - chest).dot(along) - 0.05, 0.0) - out.dot(along))
	return out / maxf(out.length(), 0.0001)


## Moves a point out of every rod it is in. rods: from rods_for().
func push_out(p: Vector3, rods: PackedInt32Array, gap: float) -> Vector3:
	var out: Vector3 = outwards(p)
	for i: int in rods:
		var axis: Vector3 = _along[i]
		var beside: Vector3 = p - from[i]
		if _flat[i] == 1 and tilted < 0.5:
			var level := Vector2(axis.x, axis.z)
			var off := Vector2(beside.x, beside.z)
			var s: float = clampf(off.dot(level) / level.length_squared(), 0.0, 1.0)
			var most: float = _start[i] + _more[i] * s + gap
			var free: float = most * most - (off - level * s).length_squared()
			if free > 0.0:
				p.y = maxf(p.y, from[i].y + axis.y * s + sqrt(free))
			continue
		var t: float = clampf(beside.dot(axis) * _per_length[i], 0.0, 1.0)
		var d: Vector3 = beside - axis * t
		var r: float = _start[i] + _more[i] * t + gap
		var c: float = d.length_squared() - r * r
		if c < 0.0:
			var b: float = d.dot(out)
			p += out * (-b + sqrt(b * b - c))
		elif i == SCABBARD or i in SLEEVED or i in PACKED and tilted > 0.0:
			# Cloth never slips in between the body and the scabbard or the
			# left arm, nor under the bag of somebody who lies or rolls.
			var b: float = d.dot(out)
			if b < 0.0 and b > (-BEHIND if i == SCABBARD else -BEHIND_ARM) and b * b > c:
				p += out * (-b + sqrt(b * b - c))
	return p


## How deep a point is inside, metres; 0 = outside.
## rods: those it can touch, from rods_for() with nothing more beside them.
func depth(p: Vector3, rods: PackedInt32Array) -> float:
	var deepest: float = 0.0
	for i: int in rods:
		var beside: Vector3 = p - from[i]
		var axis: Vector3 = _along[i]
		var t: float = clampf(beside.dot(axis) * _per_length[i], 0.0, 1.0)
		var deep: float = lerpf(thick[i].x, thick[i].y, t) - (beside - axis * t).length()
		if deep > deepest:
			deepest = deep
	return deepest


## Which part of the body a point is deepest in, for tests.
func deepest_rod(p: Vector3, column: float) -> String:
	var name: String = ""
	var deepest: float = 0.0
	for i: int in COUNT:
		if thick[i].x > 0.0 and touches(i, column, 1.0, 0.0):
			var axis: Vector3 = to[i] - from[i]
			var t: float = clampf((p - from[i]).dot(axis) / axis.length_squared(), 0.0, 1.0)
			var d: float = lerpf(thick[i].x, thick[i].y, t) - (p - from[i] - axis * t).length()
			if d > deepest:
				deepest = d
				name = "%d %s" % [i, FigureRig.NAMES[RODS[i][0]]]
	return name
