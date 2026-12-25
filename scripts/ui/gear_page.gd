class_name GearPage
extends MenuPage
## Everything one carries, in the pause. What has the focus is shown large on the
## right; the button takes it in hand.

var _gear: Gear
var _pictures := GearPictures.new()
var _picture := Control.new()
var _sheet := Control.new()
var _shown: StringName


func _init(gear: Gear) -> void:
	super()
	_gear = gear


func _fill() -> void:
	add_child(_pictures)
	var veil := ColorRect.new()
	veil.color = Color(Ink.DARK, 0.55)
	veil.set_anchors_preset(PRESET_FULL_RECT)
	veil.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(veil)
	move_child(veil, 0)
	_sheet.set_anchors_preset(PRESET_FULL_RECT)
	_sheet.offset_left = LEFT + WIDE + 60.0
	_sheet.mouse_filter = MOUSE_FILTER_IGNORE
	_sheet.draw.connect(_draw_thing)
	add_child(_sheet)
	var edge: ShaderMaterial = GearDrawing.light_edge()
	# Here a thing is shown about as large as its picture is.
	edge.set_shader_parameter(&"wide", 2.4)
	edge.set_shader_parameter(&"reach", 1.0)
	_picture.material = edge
	_picture.mouse_filter = MOUSE_FILTER_IGNORE
	_picture.draw.connect(func() -> void: GearDrawing.thing(_picture, _pictures, _shown, _middle(), 560.0))
	_sheet.add_child(_picture)
	column.offset_top = 84.0
	column.offset_bottom = -104.0
	heading("menu.gear")
	for id: StringName in _gear.owned:
		var line: MenuChoice = choice(Gear.info(id).name, _take.bind(id), Ink.TEXT)
		line.focus_entered.connect(func() -> void:
			_shown = id
			_sheet.queue_redraw()
			_picture.queue_redraw())
		if id == _gear.chosen:
			last_focus = line
			_shown = id


func _take(id: StringName) -> void:
	_gear.choose(id)
	done.emit()


func _draw_thing() -> void:
	GearDrawing.facts(_sheet, _shown, _middle() + Vector2(0, 340))
	_picture.queue_redraw()


func _middle() -> Vector2:
	return _sheet.size * Vector2(0.5, 0.42)
