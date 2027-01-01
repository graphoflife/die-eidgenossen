class_name FigureJoints
extends RefCounted
## Keeps elbow and knee whole. Between two bones that bend lies a third one that bends half
## as much, so the limb keeps its thickness; it pushes the point of the elbow and the
## kneecap out. The bend itself stays short, see FigureRig.

## Helper, the bone it stands for, way out in the bend (metres at a right angle, in the
## space of the half bone), how much thicker the bend gets at a right angle.
const HELPERS: Array[Array] = [
	[FigureRig.BEND_ELBOW_L, FigureRig.FOREARM_L, Vector3(0, -0.006, 0.010), 0.10],
	[FigureRig.BEND_ELBOW_R, FigureRig.FOREARM_R, Vector3(0, -0.006, 0.010), 0.10],
	[FigureRig.BEND_KNEE_L, FigureRig.SHIN_L, Vector3(0, 0.004, -0.014), 0.10],
	[FigureRig.BEND_KNEE_R, FigureRig.SHIN_R, Vector3(0, 0.004, -0.014), 0.10],
	[FigureRig.BEND_ARM_L, FigureRig.ARM_L, Vector3.ZERO, 0.04],
	[FigureRig.BEND_ARM_R, FigureRig.ARM_R, Vector3.ZERO, 0.04],
	[FigureRig.BEND_HIP_L, FigureRig.THIGH_L, Vector3.ZERO, 0.03],
	[FigureRig.BEND_HIP_R, FigureRig.THIGH_R, Vector3.ZERO, 0.03]]

## A lifted arm: the half bone of the shoulder goes this far towards the neck, metres, or
## the armpit would stand out like a second elbow. From this lift on, radians, up to that one.
const DRAWN_IN := Vector2(-0.045, 0.010)
const LIFTED := Vector2(1.35, 2.60)


## Call after every change of the pose.
static func follow(bones: Skeleton3D) -> void:
	for row: Array in HELPERS:
		var limb: int = row[1]
		var turned: Quaternion = bones.get_bone_pose_rotation(limb)
		if turned.w < 0.0:
			turned = -turned
		var half := Quaternion(turned.x, turned.y, turned.z, turned.w + 1.0).normalized()
		var much: float = 1.0 - turned.w * turned.w  # 0 = straight, 0.5 = a right angle
		var at: Vector3 = bones.get_bone_pose_position(limb) + half * (row[2] as Vector3) * (2.0 * much)
		if limb == FigureRig.ARM_L or limb == FigureRig.ARM_R:
			var lift: float = (bones.get_bone_pose_rotation(limb - 1) * turned * Vector3.DOWN).angle_to(Vector3.DOWN)
			at += Vector3(DRAWN_IN.x if limb == FigureRig.ARM_R else -DRAWN_IN.x, DRAWN_IN.y, 0.0) * smoothstep(LIFTED.x, LIFTED.y, lift)
		bones.set_bone_pose(row[0], Transform3D(Basis(half).scaled(Vector3.ONE * (1.0 + 2.0 * much * float(row[3]))), at))
