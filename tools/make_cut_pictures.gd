extends Node
## Open tools/make_cut_pictures.tscn and press F6 (needs a real window). Takes the small pictures
## of all haircuts and beards for the page "Your person", each kind on one sheet in the order
## of OwnPerson.HAIR_STYLES and BEARDS. Run again after changing a cut or the order, then import.

## Drawn twice as large as on the page.
@export var cell := Vector2i(152, 168)
## Whose heads: man, woman.
@export var heads: Dictionary[bool, StringName] = {false: &"man_1", true: &"woman_2"}
@export var hair := Color(0.170, 0.092, 0.048)
@export var skin := Color(0.560, 0.405, 0.320)
## A little from the side: cut and face are both to be seen.
@export var turned: float = -0.62
## Distance of the camera and height it looks at, metres.
@export var frame := Vector2(0.72, 1.675)
@export var frame_long := Vector2(0.80, 1.655)
## Pictures to wait until hair and camera stand still.
@export var settle: int = 60

var _stage := FigureStage.new()


func _ready() -> void:
	Options.remembers = false
	_stage.stretch = false
	_stage.near = true
	_stage.close = frame_long
	_stage.first_turn = turned
	_stage.face_front()
	add_child(_stage)
	(_stage.get_child(0) as SubViewport).size = cell
	for woman: bool in heads:
		await _take(OwnPerson.CUT_PICTURES[woman], OwnPerson.HAIR_STYLES, func(id: StringName) -> FigureLook: return _look(woman, id))
	_stage.close = frame
	await _take(OwnPerson.BEARD_PICTURES, OwnPerson.BEARDS, func(id: StringName) -> FigureLook:
		var look: FigureLook = _look(false, &"swept")
		look.beard_style = id if id != &"none" else &""
		return look)
	get_tree().quit()


func _look(woman: bool, cut: StringName) -> FigureLook:
	var look := FigureLook.new()
	look.woman = woman
	look.garment = FigureLook.Garment.T_SHIRT
	look.headwear = FigureLook.Headwear.NONE
	look.has_cloak = false
	look.armed = false
	look.own_face = 0.0
	look.stubble = 0.0
	look.beard = 0.0
	look.face = heads[woman]
	look.hair = hair
	look.skin = skin
	look.hair_style = cut
	return look


func _take(path: String, what: Array[StringName], look_of: Callable) -> void:
	var wide: int = PictureGrid.IN_A_ROW
	var sheet := Image.create_empty(cell.x * wide, cell.y * ceili(float(what.size()) / wide), false, Image.FORMAT_RGBA8)
	for i: int in what.size():
		_stage.show_look(look_of.call(what[i]))
		while _stage.is_drawing():
			await get_tree().process_frame
		for k: int in settle:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var image: Image = (_stage.get_child(0) as SubViewport).get_texture().get_image()
		image.convert(Image.FORMAT_RGBA8)
		@warning_ignore("integer_division")
		sheet.blit_rect(image, Rect2i(Vector2i.ZERO, cell), Vector2i(i % wide, i / wide) * cell)
	sheet.save_png(path)
	print("made ", path)
