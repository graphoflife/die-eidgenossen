class_name FigureBuild
extends RefCounted
## Proportions of a figure that need no other mesh: how large the head is and where
## the shoulders sit. The bones are only moved in the pose, so whatever is drawn
## for the usual body (1.80 m, see FigureRig.JOINTS) fits every build.

## Size of the head as drawn, chosen by the user from a sheet (man B, woman D: 87 and 91 % of
## what it was). Children have their own in FigureLook.head_size.
const HEAD_MAN: float = 1.044
const HEAD_WOMAN: float = 1.119
## The neck carries it: thicker by this much, or a large head sits on a stalk.
const NECK_MAN: float = 1.04
const NECK_WOMAN: float = 1.10
## Hands too: small ones look like a doll's.
const HAND_MAN: float = 1.08
const HAND_WOMAN: float = 0.97
## The chest sits lower on the hips than drawn, so the legs look longer, metres.
const SHORT: float = 0.045
## Shoulders are this much nearer to the neck and lower than drawn, metres.
const SHOULDER_MAN := Vector2(0.012, 0.0)
const SHOULDER_WOMAN := Vector2(0.022, 0.010)
const SHOULDER_CHILD := Vector2(0.034, 0.008)
## Broad people have broader shoulders: metres for every 1.0 of stoutness.
const BROADER: float = 0.10
## A narrow waist: the arms hang closer, radians.
const ARM_IN_WOMAN: float = -0.01


static func head(look: FigureLook) -> float:
	var large: float = HEAD_WOMAN if look.woman else HEAD_MAN
	return look.head_size * lerpf(large, 1.0, look.childlike)


static func hand(look: FigureLook) -> float:
	return HAND_WOMAN if look.woman else HAND_MAN


## Puts head and shoulders of a skeleton where they belong for this person.
static func shape(bones: Skeleton3D, look: FigureLook) -> void:
	# Everywhere the same, so that nothing gets bent when the head turns.
	var thick: float = NECK_WOMAN if look.woman else NECK_MAN
	var neck: float = lerpf(thick, 1.0, look.childlike)
	bones.set_bone_pose_position(FigureRig.CHEST, FigureRig.offset(FigureRig.CHEST) + Vector3.DOWN * SHORT * (1.0 - look.childlike))
	bones.set_bone_pose_scale(FigureRig.NECK, Vector3.ONE * neck)
	bones.set_bone_pose_position(FigureRig.HEAD, FigureRig.offset(FigureRig.HEAD) / neck)
	bones.set_bone_pose_scale(FigureRig.HEAD, Vector3.ONE * head(look) / neck)
	var off: Vector2 = (SHOULDER_WOMAN if look.woman else SHOULDER_MAN).lerp(SHOULDER_CHILD, look.childlike)
	off.x -= clampf((look.stoutness - 1.0) * BROADER, -0.008, 0.022)
	for collar: int in [FigureRig.COLLAR_L, FigureRig.COLLAR_R]:
		var side: float = -1.0 if collar == FigureRig.COLLAR_L else 1.0
		bones.set_bone_pose_position(collar, FigureRig.offset(collar) + Vector3(-side * off.x, -off.y, 0.0))
