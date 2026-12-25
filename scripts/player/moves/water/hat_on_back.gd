class_name HatOnBack
extends Node
## While somebody swims, the hat hangs at the back by its string. Lives as long
## as the swimming; afterwards the hat sits on the head again.

## Middle of the brim, from the joint of the chest, and how far it is tipped back.
const PLACE := Vector3(0.0, 0.13, 0.185)
const TIPPED: float = 1.50
const SECONDS: float = 0.25

var _figure: Figure
var _bones: Skeleton3D
var _share: float = 0.0


static func wears(figure: Figure) -> bool:
	return figure.look.headwear in [FigureLook.Headwear.FELT_HAT, FigureLook.Headwear.STRAW_HAT]


func _init(figure: Figure) -> void:
	_figure = figure
	_bones = figure.get("_bones")
	# After the figure has taken its pose.
	process_priority = 5


func _process(delta: float) -> void:
	# Again in every picture: the one before this may have put the hat on late.
	_figure.motion.has_hat = false
	for part: Variant in [_figure.get("_head"), _figure.get("_hair"), _figure.get("_beard")]:
		if part != null:
			(part as MeshInstance3D).set_instance_shader_parameter(&"brim", Vector4(0.0, -9999.0, 0.0, 0.1))
	_share = minf(_share + delta / SECONDS, 1.0)
	# The neck stands on the chest: from the chest to the head in two joints.
	var head: Transform3D = _bones.get_bone_pose(FigureRig.NECK) * _bones.get_bone_pose(FigureRig.HEAD)
	var from_head: Transform3D = head.affine_inverse() * Transform3D(Basis(Vector3.RIGHT, TIPPED), PLACE)
	_bones.set_bone_pose(FigureRig.HAT, _bones.get_bone_rest(FigureRig.HAT).interpolate_with(from_head, smoothstep(0.0, 1.0, _share)))


func _exit_tree() -> void:
	if is_instance_valid(_bones):
		_bones.reset_bone_pose(FigureRig.HAT)
		_figure.motion.has_hat = true
