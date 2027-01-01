class_name PictureGrid
extends Control
## Small pictures of everything one setting can be, side by side; the chosen one has a gold
## frame. Stands beside its MenuValue, which keys and controller change; a click works too.

signal picked(value: Variant)

const IN_A_ROW: int = 4
const CELL := Vector2(76, 84)
const GAP: float = 6.0
const ROUND: int = 8
## Behind the pictures: they stand before the large figure.
const GROUND := Color(0.110, 0.122, 0.135, 0.82)

var values: Array = []
var value: Variant:
	set(now):
		value = now
		queue_redraw()
## One sheet with all pictures in the order of the values, IN_A_ROW in a row.
var sheet: Texture2D:
	set(now):
		sheet = now
		queue_redraw()

var _over: int = -1
var _box := StyleBoxFlat.new()


func _init(all: Array, pictures: Texture2D) -> void:
	values = all
	sheet = pictures
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_box.set_corner_radius_all(ROUND)
	custom_minimum_size = Vector2(IN_A_ROW, ceilf(float(all.size()) / IN_A_ROW)) * (CELL + Vector2.ONE * GAP) - Vector2.ONE * GAP
	mouse_exited.connect(func() -> void: _hover(-1))


func _place(i: int) -> Rect2:
	@warning_ignore("integer_division")
	return Rect2(Vector2(i % IN_A_ROW, i / IN_A_ROW) * (CELL + Vector2.ONE * GAP), CELL)


func _at(point: Vector2) -> int:
	for i: int in values.size():
		if _place(i).has_point(point):
			return i
	return -1


func _hover(i: int) -> void:
	if i != _over:
		_over = i
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_hover(_at((event as InputEventMouseMotion).position))
	elif event is InputEventMouseButton and event.is_pressed() and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var i: int = _at((event as InputEventMouseButton).position)
		if i >= 0:
			picked.emit(values[i])
		accept_event()


func _draw() -> void:
	for i: int in values.size():
		var chosen: bool = values[i] == value
		var place: Rect2 = _place(i)
		_box.bg_color = GROUND.lerp(Color(Ink.PAPER, GROUND.a), 0.16 if chosen or i == _over else 0.04)
		_box.border_color = Ink.GOLD
		_box.set_border_width_all(2 if chosen else 0)
		draw_style_box(_box, place)
		if sheet != null:
			var one := Vector2(sheet.get_width() / float(IN_A_ROW), sheet.get_width() / float(IN_A_ROW) * CELL.y / CELL.x)
			draw_texture_rect_region(sheet, place.grow(-2.0), Rect2(place.position / (CELL + Vector2.ONE * GAP) * one, one), Color.WHITE if chosen or i == _over else Color(0.88, 0.88, 0.88))
