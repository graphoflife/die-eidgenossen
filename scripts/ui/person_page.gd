class_name PersonPage
extends MenuPage
## "Your person": woman or man, face, skin, hair, eyes, age, height, build. Everything
## shows at once on a large figure. From the title and from the pause; whoever walks
## about changes at the same moment when the page closes.

const COLUMN: float = 540.0
## Distance of the small pictures from the right edge and from above.
const PICTURES_AT := Vector2(56.0, 96.0)

## Called after the last line; the title goes on to where one wanted.
var _then: Callable
var _stage := FigureStage.new()
var _rows: Dictionary[StringName, MenuValue] = {}
## Small pictures beside the large figure, for hair and beard.
var _pictures: Dictionary[StringName, PictureGrid] = {}


func _init(then := Callable()) -> void:
	super()
	_then = then
	hints = [[[&"ui_left", &"ui_right"], "hint.change"], [[&"look_left", &"look_right"], "hint.turn"], [&"ui_cancel", "hint.back"]]


func _fill() -> void:
	set_up_stage(self, _stage)
	column.offset_top = 64.0
	column.offset_bottom = -104.0
	column.offset_right = LEFT + COLUMN
	heading("menu.person")
	_row(&"woman", MenuValue.words_of("person.gender", ["person.man", "person.woman"], [false, true], OwnPerson.is_woman()), false)
	_build_rows()
	space(8.0)
	choice("person.by_chance", func() -> void:
		OwnPerson.by_chance()
		_show_all())
	choice("menu.clothes", func() -> void: asked.emit(ClothesPage.new()))
	choice("person.done", _finish, Ink.TEXT)
	_stage.show_look(_look())


## The figure stands right of the column, on a quiet ground.
static func set_up_stage(page: MenuPage, stage: FigureStage) -> void:
	var ground := ColorRect.new()
	ground.color = stage.backdrop
	ground.set_anchors_preset(PRESET_FULL_RECT)
	ground.mouse_filter = MOUSE_FILTER_IGNORE
	page.add_child(ground)
	var glow := TextureRect.new()
	var round_light := GradientTexture2D.new()
	round_light.fill = GradientTexture2D.FILL_RADIAL
	round_light.fill_from = Vector2(0.5, 0.5)
	round_light.fill_to = Vector2(0.5, 0.0)
	round_light.gradient = Gradient.new()
	round_light.gradient.colors = PackedColorArray([stage.glow, Color(stage.glow, 0.0)])
	round_light.gradient.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
	glow.texture = round_light
	glow.stretch_mode = TextureRect.STRETCH_SCALE
	glow.set_anchors_preset(PRESET_FULL_RECT)
	glow.offset_left = LEFT + COLUMN - 160.0
	glow.offset_top = -120.0
	glow.offset_right = 200.0
	glow.mouse_filter = MOUSE_FILTER_IGNORE
	page.add_child(glow)
	stage.set_anchors_preset(PRESET_FULL_RECT)
	stage.offset_left = LEFT + COLUMN + 40.0
	page.add_child(stage)
	page.move_child(ground, 0)
	page.move_child(glow, 1)
	page.move_child(stage, 2)


func _build_rows() -> void:
	var now: Dictionary = OwnPerson.body()
	_row(&"face", PickRow.of("person.face", OwnPerson.FACES[OwnPerson.is_woman()], now[&"face"]), true)
	_row(&"skin", PickRow.of("person.skin", OwnPerson.SKINS, now[&"skin"], OwnPerson.SKINS), true)
	_row(&"eyes", PickRow.of("person.eyes", OwnPerson.EYES, now[&"eyes"], OwnPerson.EYES), true)
	_row(&"hair_style", MenuValue.words_of("person.hair", OwnPerson.HAIR_STYLES.map(func(id: StringName) -> String: return "cut." + id), OwnPerson.HAIR_STYLES, now[&"hair_style"]), true)
	_row(&"hair", PickRow.of("person.hair_color", OwnPerson.HAIRS, now[&"hair"], OwnPerson.HAIRS), true)
	_row(&"beard", MenuValue.words_of("person.beard", OwnPerson.BEARDS.map(func(id: StringName) -> String: return "beard." + id), OwnPerson.BEARDS, now[&"beard"]), true)
	_row(&"age", MenuValue.words_of("person.age", ["age.young", "age.middle", "age.old"], OwnPerson.AGES, now[&"age"]), true)
	_row(&"height", MenuValue.words_of("person.height", ["height.small", "height.middle", "height.tall"], OwnPerson.HEIGHTS, now[&"height"]), false)
	_row(&"build", MenuValue.words_of("person.build", ["build.slim", "build.middle", "build.strong"], OwnPerson.BUILDS, now[&"build"]), false)
	_rows[&"beard"].visible = not OwnPerson.is_woman()
	_add_pictures(&"hair_style", OwnPerson.CUT_PICTURES[OwnPerson.is_woman()])
	_add_pictures(&"beard", OwnPerson.BEARD_PICTURES)


## Seen while one is at this line.
func _add_pictures(what: StringName, path: String) -> void:
	var row: MenuValue = _rows[what]
	var grid := PictureGrid.new(row.values, load(path))
	grid.value = row.value
	grid.set_anchors_preset(PRESET_TOP_RIGHT)
	grid.offset_left = -PICTURES_AT.x - grid.custom_minimum_size.x
	grid.offset_right = -PICTURES_AT.x
	grid.offset_top = PICTURES_AT.y
	grid.visible = false
	add_child(grid)
	_pictures[what] = grid
	grid.picked.connect(row._set_to)
	row.focus_entered.connect(grid.show)
	row.focus_exited.connect(grid.hide)


func _row(what: StringName, row: MenuValue, close: bool) -> void:
	_rows[what] = row
	row.custom_minimum_size.y = 46.0
	row.focus_entered.connect(func() -> void:
		if _stage.near != close:
			_stage.near = close
			_stage.show_look(_look())
		_stage.face_front())
	row.moved.connect(_change.bind(what))
	column.add_child(row)


## Close to the face without a hat: it would cover the hair one is choosing.
func _look() -> FigureLook:
	var look: FigureLook = OwnPerson.look()
	if _stage.near:
		look.headwear = FigureLook.Headwear.NONE
	return look


func _change(value: Variant, what: StringName) -> void:
	if what == &"woman":
		OwnPerson.choose_gender(value)
		_rows[&"face"].words = OwnPerson.FACES[OwnPerson.is_woman()]
		_rows[&"face"].values = OwnPerson.FACES[OwnPerson.is_woman()]
		_show_all()
		return
	OwnPerson.choose(what, value)
	if _pictures.has(what):
		_pictures[what].value = value
	_stage.show_look(_look())


func _show_all() -> void:
	var now: Dictionary = OwnPerson.body()
	for what: StringName in _rows:
		if what != &"woman":
			var row: MenuValue = _rows[what]
			row.value = (row as PickRow).nearest(now[what]) if row is PickRow else now[what]
			row.queue_redraw()
	_pictures[&"hair_style"].sheet = load(OwnPerson.CUT_PICTURES[OwnPerson.is_woman()])
	for what: StringName in _pictures:
		_pictures[what].value = now[what]
	_rows[&"beard"].visible = not OwnPerson.is_woman()
	_stage.show_look(_look())


## Comes back from the clothes, too.
func first_focus() -> Control:
	if last_focus != null:
		_stage.show_look(_look())
	return super()


func _finish() -> void:
	done.emit()
	if _then.is_valid():
		_then.call()


## Whoever only looked has chosen as well: the page does not come again by itself.
func _exit_tree() -> void:
	if not OwnPerson.is_made():
		OwnPerson.choose_gender(OwnPerson.is_woman())
	dress_player(get_tree(), _stage)


## The living figure, unless a story has made somebody else of it. stage: where the same
## look is drawn already, or null.
static func dress_player(tree: SceneTree, stage: FigureStage) -> void:
	var player := tree.get_first_node_in_group(&"player") as Player
	if player == null:
		return
	var body := player.get_node(^"Body") as Figure
	if OwnPerson.wears(body):
		var look: FigureLook = OwnPerson.look()
		var same_hat: bool = stage != null and not stage.is_drawing() and stage.figure.look.headwear == look.headwear
		body.wear(look, stage.figure if same_hat else null)
