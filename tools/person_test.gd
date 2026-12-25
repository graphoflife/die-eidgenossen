extends Node
## Open tools/person_test.tscn and press F6, works headless. The person and the clothes:
## chosen, kept for each time and gender, shown on the living figure at once.

var _failures: int = 0
var _errors := ErrorCount.new()


func _ready() -> void:
	OS.add_logger(_errors)
	Options.for_tools = true
	HowTo.at_boards = false
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	_data()
	await _first_time()
	Options.person = {}
	Options.outfits = {}
	get_tree().change_scene_to_file(Journey.SCENES[&"lab"])
	while LabLine.hall_of(get_tree()) == null:
		await get_tree().process_frame
	await _wait(60)
	var hall: LabHall = LabLine.hall_of(get_tree())
	var body := _player().get_node(^"Body") as Figure
	_check("the player wears their own look", OwnPerson.wears(body) and body.look.garment == FigureLook.Garment.DOUBLET)
	var bones: Skeleton3D = body.get("_bones")
	Pause.open()
	await _wait(5)
	Pause.menu.open(PersonPage.new())
	await _wait(5)
	var page := Pause.menu.page() as PersonPage
	page._rows[&"woman"].change(1)
	page._rows[&"face"].change(1)
	_check("a woman with another face", OwnPerson.is_woman() and OwnPerson.body()[&"face"] == OwnPerson.FACES[true][1])
	await _settled(page._stage)
	_check("the large figure shows her", page._stage.figure.look.woman)
	Pause.menu.open(ClothesPage.new())
	await _wait(5)
	var clothes := Pause.menu.page() as ClothesPage
	(clothes.column.find_children("*", "MenuValue", true, false)[0] as MenuValue).change(1)
	var worn: StringName = OwnPerson.clothes(&"old")[&"outfit"]
	clothes._rows[&"main_color"].change(1)
	var color: Color = OwnPerson.look(&"old").main_color
	await _settled(clothes._stage)
	await Pause.close()
	await _wait(10)
	_check("the living figure wears it", body.look.woman and body.look.main_color == color, "%s %s" % [worn, body.look.main_color])
	_check("its bones stayed", body.get("_bones") == bones and bones.get_child(0) == body.get("_body"))
	_check("and it still walks", await _walks())
	OwnPerson.put_on(&"late", &"lady")
	OwnPerson.choose_gender(false)
	_check("man and woman keep their own clothes", OwnPerson.clothes(&"old")[&"outfit"] == &"mercenary")
	OwnPerson.choose_gender(true)
	_check("and every time its own", OwnPerson.clothes(&"old")[&"outfit"] == worn and OwnPerson.clothes(&"late")[&"outfit"] == &"lady" and OwnPerson.look().garment != FigureLook.Garment.WINTER_COAT)
	await _on_skis(hall, body)
	var role := FigureLook.new()
	body.wear(role)
	PersonPage.dress_player(get_tree(), FigureStage.new())
	_check("a role of a story stays", body.look == role)
	var errors: Array[String] = _errors.take()
	_check("no errors", errors.is_empty(), str(errors))
	print("person test: %d failure(s)" % _failures)
	get_tree().quit(_failures)


## Before the first game the page comes by itself and then leads on; only once, and
## what was chosen is still there after a new start.
func _first_time() -> void:
	var usual: String = Options.file_path
	Options.file_path = "user://person_test.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Options.file_path))
	Options.person = {}
	Options.outfits = {}
	Options.remembers = true
	var menu := Menu.new()
	add_child(menu)
	var main := MainPage.new()
	menu.open(main)
	var went: Array[int] = [0]
	main._as_somebody(func() -> void: went[0] += 1)
	await _wait(5)
	var page := menu.page() as PersonPage
	_check("the first time one says who one is", page != null and went[0] == 0)
	page._change(true, &"woman")
	page._change(OwnPerson.HAIRS[7], &"hair")
	OwnPerson.put_on(&"old", &"maid")
	page._finish()
	await _wait(30)
	_check("then it goes on to where one wanted", went[0] == 1 and menu.page() == main)
	main._as_somebody(func() -> void: went[0] += 1)
	_check("the second time at once", went[0] == 2)
	Options.person = {}
	Options.outfits = {}
	Options.read()
	_check("a new start remembers it", OwnPerson.is_woman() and OwnPerson.body()[&"hair"] == OwnPerson.HAIRS[7] and OwnPerson.clothes(&"old")[&"outfit"] == &"maid")
	Options.remembers = false
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Options.file_path))
	Options.file_path = usual
	menu.queue_free()


## Every outfit and every face can be made, for both.
func _data() -> void:
	var wrong: Array[String] = []
	for woman: bool in [false, true]:
		OwnPerson.choose_gender(woman)
		for time: StringName in OwnPerson.TIMES:
			if not OwnPerson.outfits(time).any(func(one: Dictionary) -> bool: return StringName(one.time) == time):
				wrong.append("nothing for %s" % time)
			if OwnPerson.outfit(OwnPerson.FIRST_OUTFIT[woman][time]).is_empty():
				wrong.append("first outfit of %s" % time)
		for one: Dictionary in OwnPerson.outfits(&"old"):
			for field: String in one.wear:
				if FigureLook.new().get(field) == null:
					wrong.append("%s: %s" % [one.id, field])
			OwnPerson.put_on(&"old", StringName(one.id))
			var figure := Figure.new()
			figure.look = OwnPerson.look(&"old")
			figure.draw()
			figure.free()
		for face: StringName in OwnPerson.FACES[woman]:
			if FigureParts.face(StringName(face + "_painted")) == null:
				wrong.append(face)
		for style: StringName in OwnPerson.HAIR_STYLES:
			if not FigureParts.shared().hair.has(StringName("painted_" + style)):
				wrong.append(style)
	_check("every outfit, face and hair exists", wrong.is_empty(), str(wrong))


## Changing clothes under a ski suit must not show them.
func _on_skis(hall: LabHall, body: Figure) -> void:
	hall.go_to(&"snow")
	await _wait(20)
	hall.lane(&"snow").call(&"start")
	await _wait(30)
	if _player().other_way == null:
		_check("stands on skis", false)
		return
	OwnPerson.put_on(&"old", &"maid")
	body.wear(OwnPerson.look())
	await _wait(5)
	_check("under the ski suit nothing shows", not (body.get("_body") as MeshInstance3D).visible)
	hall.go_to(hall.lanes[0].id)
	await _wait(20)
	_check("and on foot she wears it", (body.get("_body") as MeshInstance3D).visible and body.look.garment == FigureLook.Garment.KIRTLE)


func _walks() -> bool:
	var from: Vector3 = _player().global_position
	Input.action_press(&"move_forward")
	await _wait(40)
	Input.action_release(&"move_forward")
	return _player().global_position.distance_to(from) > 0.5


func _settled(stage: FigureStage) -> void:
	while stage.is_drawing():
		await get_tree().process_frame


func _player() -> Player:
	return get_tree().get_first_node_in_group(&"player") as Player


func _wait(frames: int) -> void:
	for i: int in frames:
		await get_tree().process_frame


func _check(what: String, good: bool, more: String = "") -> void:
	print("%s  %s   %s" % ["ok  " if good else "FAIL", what, more])
	if not good:
		_failures += 1
