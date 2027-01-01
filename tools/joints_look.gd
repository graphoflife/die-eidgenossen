extends "res://tools/body_look.gd"
## Open tools/joints_look.tscn and press F6. Shoulders, elbows, knees, wrist and neck from
## near, bent by hand one after the other, for two people: can one see where the joints are?
## One picture for each person into .godot/body/.

const SOFT: String = "res://scripts/player/figure_joints.gd"
const SIDE: float = -PI * 0.5
## Name, arm: forward, aside, nothing, elbow; leg: hip, knee; neck; camera: around, height, aside, distance. Degrees.
@export var poses: Array[Array] = [
	["arm down", 0, 3, 0, 8, 0, 0, 0, 0.3, 1.33, 0.08, 2.1],
	["arm forward", 85, 3, 0, 12, 0, 0, 0, 0.75, 1.33, 0.08, 2.1],
	["arm sideways", 0, 85, 0, 8, 0, 0, 0, 0.25, 1.33, 0.12, 2.1],
	["arm up", 0, 155, 0, 8, 0, 0, 0, 0.25, 1.42, 0.08, 2.3],
	["shoulder behind", 0, 40, 0, 20, 0, 0, 0, PI - 0.4, 1.33, 0.08, 2.1],
	["elbow 30", 12, 12, 0, 30, 0, 0, 0, 1.35, 1.17, 0.18, 1.7],
	["elbow 90", 12, 12, 0, 90, 0, 0, 0, 1.35, 1.17, 0.18, 1.7],
	["elbow 130", 12, 12, 0, 130, 0, 0, 0, 1.35, 1.17, 0.18, 1.7],
	["wrist", 6, 8, 0, 18, 0, 0, 0, 1.2, 0.88, 0.20, 1.2],
	["knee 30", 0, 4, 0, 10, 25, 30, 0, 1.25, 0.55, 0.10, 2.4],
	["knee 90", 0, 4, 0, 10, 75, 90, 0, 1.25, 0.62, 0.10, 2.4],
	["crouching", 20, 8, 0, 30, 115, 135, 0, 1.25, 0.75, 0.0, 3.0],
	["neck turned", 0, 3, 0, 8, 0, 0, 55, 0.25, 1.47, 0.0, 1.5]]


func _show(id: StringName, woman: bool) -> void:
	var figure := Figure.new()
	figure.look = person(id, woman)
	figure.exposed = 0.0
	figure.animate_itself = false
	_view.add_child(figure)
	var bones: Skeleton3D = figure._bones
	var sheet := Image.create_empty(cell.x * poses.size(), cell.y, false, Image.FORMAT_RGB8)
	for i: int in poses.size():
		_pose(figure, poses[i])
		if ResourceLoader.exists(SOFT):
			load(SOFT).follow(bones)
		await _near(sheet, i, poses[i], figure.look.height)
	sheet.save_png(output_folder.path_join("%s_joints_%s.png" % [mark, "woman" if woman else "man"]))
	figure.free()


func _pose(figure: Figure, p: Array) -> void:
	var bones: Skeleton3D = figure._bones
	figure.motion.advance(0.0)
	for bone: int in FigureRig.FOOT_L + 7:
		if bone not in [FigureRig.HAT, FigureRig.FEATHER]:
			bones.set_bone_pose_rotation(bone, Quaternion.IDENTITY)
	for side: int in [-1, 1]:
		var arm: int = FigureRig.ARM_L if side < 0 else FigureRig.ARM_R
		var much: float = 1.0 if side > 0 else 0.0
		# The arm points where the pose says, whatever the shoulder does.
		var whole: Quaternion = Quaternion(Vector3.BACK, side * deg_to_rad(lerpf(4.0, p[2], much))) * Quaternion(Vector3.RIGHT, much * deg_to_rad(p[1]))
		var collar: Quaternion = FigureShoulder.follow(whole * Vector3.DOWN, side)
		bones.set_bone_pose_rotation(arm - 1, collar)
		bones.set_bone_pose_rotation(arm, collar.inverse() * whole)
		bones.set_bone_pose_rotation(arm + 1, Quaternion(Vector3.RIGHT, deg_to_rad(lerpf(8.0, p[4], much))))
		figure.motion.hands().curl(0 if side < 0 else 1, 0.5)
		var thigh: int = FigureRig.THIGH_L if side < 0 else FigureRig.THIGH_R
		var bent: float = 1.0 if side > 0 or p[0] == "crouching" else 0.0
		bones.set_bone_pose_rotation(thigh, Quaternion(Vector3.RIGHT, bent * deg_to_rad(p[5])))
		bones.set_bone_pose_rotation(thigh + 1, Quaternion(Vector3.RIGHT, -bent * deg_to_rad(p[6])))
	for i: int in 2:
		figure.motion.feet.feet[i].ankle = bones.get_bone_global_pose(FigureRig.FOOT_L if i == 0 else FigureRig.FOOT_R).origin
	figure.motion.pelvis = bones.get_bone_global_pose(FigureRig.HIPS)
	figure.motion._move_skirt(0.2)
	bones.set_bone_pose_rotation(FigureRig.NECK, Quaternion(Vector3.UP, deg_to_rad(p[7]) * 0.45))
	bones.set_bone_pose_rotation(FigureRig.HEAD, Quaternion(Vector3.UP, deg_to_rad(p[7]) * 0.55))


func _near(sheet: Image, i: int, p: Array, tall: float) -> void:
	_stage.transform = Transform3D(Basis(Vector3.UP, -float(p[8])), Vector3(float(p[10]), 0, 0))
	_camera.position = Vector3(0, float(p[9]) * tall + 0.04, -float(p[11]))
	_camera.look_at(_stage.transform * Vector3(0, float(p[9]) * tall, 0))
	for k: int in 3:
		await RenderingServer.frame_post_draw
	var picture: Image = _view.get_texture().get_image()
	picture.convert(Image.FORMAT_RGB8)
	sheet.blit_rect(picture, Rect2i(Vector2i.ZERO, cell), Vector2i(i * cell.x, 0))
