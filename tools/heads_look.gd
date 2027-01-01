extends "res://tools/body_look.gd"
## Open tools/heads_look.tscn and press F6. Do head, headwear, neck and collar fit? Men and
## women with every headwear, faces that talk, grown-ups beside children, and the plain head
## of the distance beside the near one. Pictures into .godot/body/heads_*.png.

## Outfit of data/outfits.json, headwear, beard, face, hair.
@export var men_with: Array = [["mercenary", "FELT_HAT", 0.0, "player", "wavy"], ["craftsman", "COIF", 0.0, "man_3", ""], ["mercenary", "IRON_HAT", 0.5, "man_1", "short"], ["craftsman", "STRAW_HAT", 1.0, "old_man", "parted"], ["ski_suit", "SKI_HELMET", 0.0, "man_5", ""],
	["hunter", "HOOD", 0.5, "man_2", ""], ["craftsman", "CAP", 0.5, "man_4", "page"], ["craftsman", "CHAPERON", 0.0, "man_6", "page"], ["craftsman", "BOWLER", 0.0, "man_7", "short"], ["craftsman", "KNIT_CAP", 0.5, "man_1", "short"]]
@export var women_with: Array = [["maid", "KERCHIEF", 0.0, "woman_1", "tied"], ["maid", "VEIL", 0.0, "woman_3", ""], ["maid", "NONE", 0.0, "woman_2", "crown"], ["blouse", "LADY_HAT", 0.0, "woman_4", "tied"], ["ski_suit", "SKI_HELMET", 0.0, "woman_5", ""],
	["maid", "STRAW_HAT", 0.0, "woman_6", "tail"], ["maid", "HOOD", 0.0, "old_woman", ""], ["rich_lady", "ROLL_VEIL", 0.0, "woman_1", ""], ["blouse", "HEADSCARF", 0.0, "woman_2", "tied"], ["blouse", "BALL_CAP", 0.0, "woman_3", "tail"]]
@export var shot := Vector2i(360, 440)
## The same face in different states: open mouth, smile, closed eyes, eyes to the side.
@export var faces: Array = [[0.0, 0.0, 0.0, 0.0], [0.7, 0.0, 0.0, 0.0], [0.3, 0.8, 0.0, 0.0], [0.0, 0.3, 1.0, 0.0], [0.4, 0.0, 0.0, 0.45]]


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_folder))
	Season.use(season)
	cell = shot
	_build_stage()
	_camera.fov = 17.0
	await _headwear(men_with, false)
	await _headwear(women_with, true)
	await _talking()
	await _families()
	get_tree().quit()


## Five people beside each other: three quarters, then from the side.
func _headwear(who: Array, woman: bool) -> void:
	var sheet := Image.create_empty(shot.x * 5, shot.y * 4, false, Image.FORMAT_RGB8)
	for i: int in who.size():
		var figure: Figure = _made(who[i], woman)
		@warning_ignore("integer_division")
		var row: int = i / 5 * 2
		await _portrait(figure, -0.55, sheet, Vector2i(i % 5, row))
		await _portrait(figure, -PI * 0.5, sheet, Vector2i(i % 5, row + 1))
		figure.free()
	sheet.save_png(output_folder.path_join("heads_%s.png" % ("women" if woman else "men")))


func _talking() -> void:
	var sheet := Image.create_empty(shot.x * faces.size(), shot.y * 2, false, Image.FORMAT_RGB8)
	for woman: bool in [false, true]:
		var figure: Figure = _made(["maid", "NONE", 0.0, "woman_2", "tail"] if woman else ["mercenary", "NONE", 0.0, "player", "wavy"], woman)
		for i: int in faces.size():
			var how: Array = faces[i]
			figure._head.set(&"blend_shapes/open", how[0])
			figure._head.set(&"blend_shapes/smile", how[1])
			figure._head.set(&"blend_shapes/blink", how[2])
			figure._head.set_instance_shader_parameter(&"gaze", Vector4(how[3], 0.0, how[2], 0.3))
			await _portrait(figure, -0.35, sheet, Vector2i(i, 1 if woman else 0), 1.35)
		figure.free()
	sheet.save_png(output_folder.path_join("heads_talk.png"))


## Man, woman, boy and girl on one floor; below, the plain heads of the distance.
func _families() -> void:
	var sheet := Image.create_empty(shot.x * 4, shot.y * 2, false, Image.FORMAT_RGB8)
	_camera.fov = 25.0
	var dice := RandomNumberGenerator.new()
	for i: int in 4:
		dice.seed = 3
		var kind: TownPeople.Kind = [TownPeople.Kind.CRAFTSMAN, TownPeople.Kind.WIFE, TownPeople.Kind.CHILD, TownPeople.Kind.CHILD][i]
		var look: FigureLook = TownPeople.dress_1478(kind, dice)
		while i > 1 and look.woman != (i == 3):
			dice.seed += 1
			look = TownPeople.dress_1478(kind, dice)
		var figure: Figure = _stand(look)
		for far: int in 2:
			figure.set_near(far == 0)
			figure.rotation.y = -0.4
			_camera.look_at_from_position(Vector3(0, 1.0, -4.9), Vector3(0, 0.90, 0))
			sheet.blit_rect(await _seen(), Rect2i(Vector2i.ZERO, shot), Vector2i(i, far) * shot)
		figure.free()
	sheet.save_png(output_folder.path_join("heads_family.png"))


func _made(who: Array, woman: bool) -> Figure:
	var look: FigureLook = person(StringName(who[0]), woman)
	look.headwear = FigureLook.Headwear[who[1]]
	look.beard = who[2]
	look.face = StringName(who[3])
	look.hair_style = StringName(who[4])
	if look.face in [&"old_man", &"old_woman"]:
		look.age = 0.9
		look.hair = Color(0.300, 0.280, 0.255)
	return _stand(look)


func _stand(look: FigureLook) -> Figure:
	var figure := Figure.new()
	figure.look = look
	figure.exposed = 0.0
	figure.animate_itself = false
	figure.motion_seed = 7
	_view.add_child(figure)
	figure.motion.gestures = false
	_advance(figure, 2.0, 0.0)
	return figure


func _portrait(figure: Figure, turn: float, sheet: Image, at: Vector2i, distance_to: float = 2.1) -> void:
	figure.rotation.y = turn
	var middle: Vector3 = figure._bones.global_transform * figure._bones.get_bone_global_pose(FigureRig.HEAD).origin
	middle.y += 0.03 if distance_to > 1.5 else 0.05
	_camera.look_at_from_position(middle + Vector3(0, 0.02, -distance_to), middle)
	sheet.blit_rect(await _seen(), Rect2i(Vector2i.ZERO, shot), at * shot)


func _seen() -> Image:
	for i: int in 3:
		await RenderingServer.frame_post_draw
	var picture: Image = _view.get_texture().get_image()
	picture.convert(Image.FORMAT_RGB8)
	return picture
