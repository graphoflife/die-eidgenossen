class_name PlacePage
extends MenuPage
## The large map of the place one is in: the same land as the small round one.
## Stick, keys or mouse move it; one press marks a spot, which then stands at the
## rim of the small map. One step further lies the map of all Switzerland.

## Half the height of the land that is seen, metres.
@export var closest: float = 90.0
@export var begins_with: float = 230.0
## Times the height of the picture per second.
@export var roam_speed: float = 0.7
@export var glide: float = 12.0
## The spot in the middle is marked with this ring, pixels.
@export var ring: float = 20.0

const NAME_SIZE: int = 20
## Names may move so many lines up or down to find room.
const ROWS: int = 6
## Height of the heading with its line on the left, and of the hints below, where no name goes.
const PLATE: float = 110.0
const FOOT: float = 100.0

var _paint := PlacePaint.new(false)
var _land: TerrainShape
var _sheet := ColorRect.new()
var _marks := Control.new()
var _names: Dictionary = {}
var _you := Vector2.ZERO
var _turn: float = 0.0
var _middle := Vector2.ZERO
var _to_middle := Vector2.ZERO
var _half: float = 230.0
var _to_half: float = 230.0
var _pressed_at := Vector2.INF
var _moved: float = 0.0
## The mouse points by itself; stick and keys need the ring.
var _by_mouse: bool = false


static func can_open(player: Player) -> bool:
	return not TerrainShape.is_loading and PlacePaint.land_at(player.global_position).height_texture != null


func _init() -> void:
	super()
	mouse_filter = MOUSE_FILTER_STOP
	hints = [[&"map_move", "hint.move_map"], [[&"wider", &"closer"], "hint.zoom"], [&"ui_accept", "hint.mark"], [&"interact", "hint.all_land"], [&"ui_cancel", "hint.back"]]


func _fill() -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	_land = PlacePaint.land_at(player.global_position if player != null else Vector3.ZERO)
	var shape: TerrainShape = _land
	_names = shape.places()
	if player != null:
		_you = Vector2(player.global_position.x, player.global_position.z)
		var ahead: Vector3 = -(player.get_node(^"Body") as Node3D).global_basis.z
		_turn = atan2(ahead.x, -ahead.z)
	_middle = _you
	_to_middle = _you
	_half = begins_with * 0.8
	_to_half = begins_with
	for sheet: Control in [_sheet, _marks]:
		sheet.set_anchors_preset(PRESET_FULL_RECT)
		sheet.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(sheet)
		move_child(sheet, 0 if sheet == _sheet else 1)
	_sheet.material = _paint.material
	_marks.draw.connect(_draw_marks)
	column.offset_top = 56.0
	if Here.title() != "":
		column.add_child(Ink.over_picture(Ink.label(Here.title(), Ink.HEADING, Ink.PAPER, &"light")))
	_add_way_on()
	var credit: Label = Ink.over_picture(Ink.label(LandCredit.TEXT, Ink.SMALL, Ink.SOFT))
	credit.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT)
	credit.grow_horizontal = GROW_DIRECTION_BEGIN
	credit.grow_vertical = GROW_DIRECTION_BEGIN
	credit.offset_right = -56.0
	credit.offset_bottom = -56.0
	credit.visible = shape is TrueShape
	add_child(credit)


## For the mouse; keys and controller have a button of their own for it, see hints.
func _add_way_on() -> void:
	var line := MenuChoice.new("map.elsewhere", 24)
	line.pressed.connect(_go_on)
	line.focus_mode = FOCUS_CLICK
	line.mouse_exited.connect(line.release_focus)
	line.custom_minimum_size.x = 270.0
	# The land can be as bright as the writing.
	var ground := StyleBoxFlat.new()
	ground.bg_color = Color(Ink.DARK, 0.72)
	ground.set_corner_radius_all(6)
	ground.content_margin_left = 16.0
	ground.content_margin_right = 16.0
	var plate := PanelContainer.new()
	plate.add_theme_stylebox_override(&"panel", ground)
	plate.size_flags_horizontal = SIZE_SHRINK_BEGIN
	plate.add_child(line)
	column.add_child(plate)


## All of Switzerland, the lab and the valley.
func _go_on() -> void:
	asked.emit(MapPage.new(MapPage.Kind.WALK))


func _process(delta: float) -> void:
	_paint.use(_land)
	var way: Vector2 = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back") + Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down")
	if way != Vector2.ZERO:
		_by_mouse = false
		_to_middle += way.limit_length(1.0) * _to_half * 2.0 * roam_speed * delta
	_zoom(exp(-Input.get_axis(&"wider", &"closer") * 1.6 * delta))
	_to_middle = _to_middle.clampf(-TerrainShape.HALF, TerrainShape.HALF)
	var share: float = 1.0 - exp(-glide * delta)
	_middle = _middle.lerp(_to_middle, share)
	_half = lerpf(_half, _to_half, share)
	_paint.show(_middle, Vector2(_half * size.x / maxf(size.y, 1.0), _half))
	_marks.queue_redraw()


func uses_stick() -> bool:
	return true


func _zoom(factor: float) -> void:
	_to_half = clampf(_to_half * factor, closest, TerrainShape.HALF * 1.05)


func to_picture(point: Vector2) -> Vector2:
	return size * 0.5 + (point - _middle) * size.y * 0.5 / _half


func to_land(at: Vector2) -> Vector2:
	return _middle + (at - size * 0.5) * _half / (size.y * 0.5)


## Marks the spot, or takes the marker away if it stands there.
func mark(at: Vector2) -> void:
	var marked: Vector2 = Marker.here()
	if marked != Vector2.INF and to_picture(marked).distance_to(to_picture(at)) < ring * 1.4:
		Marker.take_away()
	elif maxf(absf(at.x), absf(at.y)) < TerrainShape.HALF:
		Marker.put(at)


# --- Hand ---------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_accept"):
		get_viewport().set_input_as_handled()
		_by_mouse = false
		mark(_middle)
	elif event.is_action_pressed(&"interact"):
		get_viewport().set_input_as_handled()
		_go_on()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_by_mouse = true
		var motion := event as InputEventMouseMotion
		if _pressed_at != Vector2.INF:
			_moved += motion.relative.length()
			if _moved > 6.0:
				_to_middle -= motion.relative * _half / (size.y * 0.5)
				_middle = _to_middle
	elif event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.pressed and button.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var before: float = _to_half
			_zoom(0.82 if button.button_index == MOUSE_BUTTON_WHEEL_UP else 1.22)
			# The land under the hand stays there.
			_to_middle += (button.position - size * 0.5) / (size.y * 0.5) * (before - _to_half)
		elif button.button_index == MOUSE_BUTTON_LEFT:
			if button.pressed:
				_pressed_at = button.position
				_moved = 0.0
			elif _pressed_at != Vector2.INF:
				_pressed_at = Vector2.INF
				if _moved <= 6.0:
					mark(to_land(button.position))
	accept_event()


# --- Pen ----------------------------------------------------------------------------

## Where the names stand now: name > its box in the picture. Names that would lie on others move up or
## down, tied to their spot by a thin line; those without any room left wait until one comes closer.
func name_boxes() -> Dictionary[String, Rect2]:
	var font: Font = Ink.font()
	var tall: float = font.get_height(NAME_SIZE)
	var taken: Array[Rect2] = [column.get_rect().grow(8.0), Rect2(0, size.y - FOOT, size.x, FOOT)]
	taken[0].size.y = PLATE
	taken.append(Rect2(to_picture(_you), Vector2.ZERO).grow(16.0))
	var found: Dictionary[String, Rect2] = {}
	for called: String in _names:
		var at: Vector2 = to_picture(_names[called])
		if not Rect2(Vector2.ZERO, size).has_point(at):
			continue
		var wide: float = font.get_string_size(tr(called), HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_SIZE).x
		for row: int in ROWS * 2:
			@warning_ignore("integer_division")
			var away: float = 10.0 + (row / 2) * (tall + 6.0)
			var box := Rect2(clampf(at.x - wide * 0.5, 8.0, maxf(size.x - wide - 8.0, 8.0)), at.y - away - tall if row % 2 == 0 else at.y + away, wide, tall)
			if not taken.any(func(other: Rect2) -> bool: return other.intersects(box.grow_individual(8.0, 1.0, 8.0, 1.0))):
				found[called] = box
				taken.append(box)
				break
	return found


func _draw_names() -> void:
	var font: Font = Ink.font()
	var boxes: Dictionary[String, Rect2] = name_boxes()
	# The lines first, so that none crosses a name.
	for called: String in boxes:
		var at: Vector2 = to_picture(_names[called])
		var box: Rect2 = boxes[called]
		_marks.draw_line(at, Vector2(at.x, box.end.y if box.end.y < at.y else box.position.y), Color(Ink.DARK, 0.55), 1.5, true)
	for called: String in _names:
		var at: Vector2 = to_picture(_names[called])
		_marks.draw_circle(at, 4.5, Ink.DARK, true, -1.0, true)
		_marks.draw_circle(at, 2.5, Ink.PAPER, true, -1.0, true)
	for called: String in boxes:
		var foot: Vector2 = boxes[called].position + Vector2(0, font.get_ascent(NAME_SIZE))
		_marks.draw_string_outline(font, foot, tr(called), HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_SIZE, 8, Color(Ink.DARK, 0.85))
		_marks.draw_string(font, foot, tr(called), HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_SIZE, Ink.PAPER)


func _draw_marks() -> void:
	_draw_names()
	for one: Array in _paint.signs:
		PlacePaint.draw_sign(_marks, one[0], to_picture(one[1]), 1.3)
	PlacePaint.draw_player(_marks, to_picture(_you), _turn, 1.5)
	if Marker.here() != Vector2.INF:
		PlacePaint.draw_sign(_marks, &"marker", to_picture(Marker.here()), 1.6)
	if not _by_mouse:
		_marks.draw_arc(size * 0.5, ring, 0.0, TAU, 48, Color(Ink.DARK, 0.6), 5.0, true)
		_marks.draw_arc(size * 0.5, ring, 0.0, TAU, 48, Ink.PAPER, 2.0, true)
