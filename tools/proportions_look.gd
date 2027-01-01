extends "res://tools/body_look.gd"
## Open tools/proportions_look.tscn and press F6. The same person with different proportions
## of head and face, one row each: from the front, three quarters and the side, the whole
## body, and as the camera of the game sees them in the valley. Changes nothing in the game.

## Name, size of the head against today's, size of the face in it.
@export var tries: Array = [["A today", 1.0, 1.0], ["B head smaller", 0.87, 1.0], ["C face smaller", 1.0, 0.88], ["D both, milder", 0.91, 0.92]]
@export var shot := Vector2i(400, 520)
## Middle of the face, and how far from there eyes, nose and mouth reach; metres on the drawn head.
@export var middle := Vector3(0.0, 1.655, -0.095)
@export var reach := Vector2(0.055, 0.075)
## Chin of man and woman on the drawn head, and its crown.
const CHIN := Vector2(1.553, 1.574)
const CROWN := Vector2(1.7975, 1.7825)

var _world: Node
var _player: Player
var _outside := Camera3D.new()


func _ready() -> void:
	Options.for_tools = true
	Options.remembers = false
	Season.use(season)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_folder))
	cell = shot
	_build_stage()
	_world = (load("res://scenes/valley.tscn") as PackedScene).instantiate()
	add_child(_world)
	_player = _world.get_node(^"Player")
	add_child(_outside)
	for i: int in 240:
		await get_tree().process_frame
	_player.visible = false
	for floor_of_stage: Node in _view.find_children("*", "MeshInstance3D", false, false):
		floor_of_stage.queue_free()
	for woman: bool in [false, true]:
		for hat: bool in [false, true]:
			await _sheet(woman, hat)
	get_tree().quit()


func _sheet(woman: bool, hat: bool) -> void:
	var look: FigureLook = person(&"maid" if woman else &"mercenary", woman)
	if not hat:
		look.headwear = FigureLook.Headwear.NONE
	elif woman:
		look.headwear = FigureLook.Headwear.STRAW_HAT
	else:
		look.headwear = FigureLook.Headwear.FELT_HAT
	var sheet := Image.create_empty(shot.x * 5, shot.y * tries.size(), false, Image.FORMAT_RGB8)
	for row: int in tries.size():
		var figure := Figure.new()
		figure.look = look
		figure.exposed = 0.0
		figure.animate_itself = false
		figure.motion_seed = 7
		_view.add_child(figure)
		figure.motion.gestures = false
		_change(figure, tries[row][1], tries[row][2])
		_advance(figure, 2.0, 0.0)
		_measure(figure, woman, tries[row])
		var eyes: float = figure._bones.global_transform.origin.y + (figure._bones.global_transform * figure._bones.get_bone_global_pose(FigureRig.HEAD)).origin.y
		_camera.fov = 17.0
		for k: int in 3:
			var turn: float = [0.0, -0.75, -PI * 0.5][k]
			_camera.look_at_from_position(Vector3(0, eyes + 0.05, -2.3), Vector3(0, eyes + 0.05, 0))
			figure.rotation.y = turn
			sheet.blit_rect(await _picture(_view), Rect2i(Vector2i.ZERO, shot), Vector2i(k * shot.x, row * shot.y))
		_camera.fov = 23.0
		figure.rotation.y = -0.4
		_camera.look_at_from_position(Vector3(0, 1.0, -5.2), Vector3(0, 0.92, 0))
		sheet.blit_rect(await _picture(_view), Rect2i(Vector2i.ZERO, shot), Vector2i(3 * shot.x, row * shot.y))
		# The same distance and lens as in the game, but from ahead.
		figure.reparent(_world, false)
		figure.global_position = _player.global_position
		figure.rotation.y = -0.45
		figure.animate(0.001)
		_outside.fov = 68.0
		_outside.make_current()
		var at: Vector3 = _player.global_position
		_outside.look_at_from_position(at + Vector3(0.0, 1.75, -2.9), at + Vector3(0, 1.45, 0))
		sheet.blit_rect(await _picture(get_viewport()), Rect2i(Vector2i.ZERO, shot), Vector2i(4 * shot.x, row * shot.y))
		figure.free()
	sheet.save_png(output_folder.path_join("proportions_%s_%s.png" % ["woman" if woman else "man", "hat" if hat else "bare"]))


func _picture(of: Viewport) -> Image:
	for i: int in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var seen: Image = of.get_texture().get_image()
	seen.convert(Image.FORMAT_RGB8)
	if seen.get_size() == shot:
		return seen
	# Only the part with the person, enlarged.
	var high: int = roundi(seen.get_height() * 0.54)
	@warning_ignore("integer_division")
	var wide: int = high * shot.x / shot.y
	@warning_ignore("integer_division")
	var part: Image = seen.get_region(Rect2i((seen.get_width() - wide) / 2, roundi(seen.get_height() * 0.36), wide, high))
	part.resize(shot.x, shot.y, Image.INTERPOLATE_LANCZOS)
	return part


func _change(figure: Figure, head: float, face: float) -> void:
	var bones: Skeleton3D = figure._bones
	bones.set_bone_pose_scale(FigureRig.HEAD, bones.get_bone_pose_scale(FigureRig.HEAD) * head)
	if face == 1.0:
		return
	var from: Mesh = figure._head.mesh
	var made := ArrayMesh.new()
	for s: int in from.get_surface_count():
		var arrays: Array = from.surface_get_arrays(s)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var stuff: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
		for i: int in points.size():
			var p: Vector3 = points[i]
			# An eyeball stays round: all of it moves like its middle.
			var asked: Vector3 = Vector3(signf(p.x) * 0.031, 1.682, -0.08) if int(stuff[i].x + 0.05) == 4 else p
			points[i] = middle + (p - middle) * lerpf(1.0, face, _share(asked))
		arrays[Mesh.ARRAY_VERTEX] = points
		@warning_ignore("integer_division")
		var many: int = (arrays[Mesh.ARRAY_BONES] as PackedInt32Array).size() / maxi(points.size(), 1)
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if many == 8 else 0)
	figure._head.mesh = made  # without expressions: enough for a picture


func _share(p: Vector3) -> float:
	var far: float = Vector2((p.x - middle.x) / reach.x, (p.y - middle.y) / reach.y).length()
	return smoothstep(1.6, 0.95, far) * smoothstep(0.0, -0.05, p.z)


func _measure(figure: Figure, woman: bool, how: Array) -> void:
	var bones: Skeleton3D = figure._bones
	var size: float = bones.get_bone_pose_scale(FigureRig.HEAD).x * bones.get_bone_pose_scale(FigureRig.NECK).x * bones.scale.y
	var joint: float = bones.get_bone_global_pose(FigureRig.HEAD).origin.y * bones.scale.y
	var crown: float = joint + ((CROWN.y if woman else CROWN.x) - FigureRig.JOINTS[FigureRig.HEAD].y) * size
	var head: float = ((CROWN.y - CHIN.y) if woman else (CROWN.x - CHIN.x)) * size
	var shoulders: float = (bones.get_bone_global_pose(FigureRig.ARM_L).origin - bones.get_bone_global_pose(FigureRig.ARM_R).origin).length() * bones.scale.x
	var hand: float = bones.get_bone_pose_scale(FigureRig.HAND_L).y
	print("%-6s %-16s crown %.3f m, chin to crown %.3f m, %.2f heads, shoulder joints %.3f m = %.3f of the height, hand scale %.2f" % ["woman" if woman else "man", how[0], crown, head, crown / head, shoulders, shoulders / crown, hand])
