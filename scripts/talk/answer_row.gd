class_name AnswerRow
extends CanvasLayer
## Up to three things the wanderer can do as an answer, below one another, beside
## the person spoken to and never over one of the two. Forward and back or the
## wheel choose, the button for using things takes.

signal chosen(which: int)

@export var letters: int = 28
## Between a figure and the list, and to the edges of the picture, pixels.
@export var gap: float = 26.0
@export var edge: float = 60.0
## Room at the lower edge for what is being said, pixels.
@export var below: float = 230.0
## A figure is so wide to each side, metres.
@export var figure_half: float = 0.42
@export var pale: float = 0.88
## The button that ended the line before is not yet an answer, seconds.
@export var wait: float = 0.25

var selected: int = 0

var _words: Array[String] = []
var _rows: Array[HintRow] = []
var _box := VBoxContainer.new()
var _open_for: float = 0.0
var _panel := PanelContainer.new()
## 1 = right of the figures, -1 = left, 0 = not decided yet.
var _side: int = 0


func _init(words: Array[String]) -> void:
	_words = words
	layer = 20


func _ready() -> void:
	_panel.add_theme_stylebox_override(&"panel", StyleBoxEmpty.new())
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(Ink.shade(0.6))
	var margin := MarginContainer.new()
	for side: StringName in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
		margin.add_theme_constant_override(side, 36)
	_panel.add_child(margin)
	margin.add_child(_box)
	add_child(_panel)
	_box.add_theme_constant_override(&"separation", 10)
	var size: float = letters * Options.text_scale()
	for i: int in _words.size():
		var row := HintRow.new([], size * 1.35, roundi(size))
		row.custom_minimum_size.y = size * 1.45
		_rows.append(row)
		_box.add_child(row)
	_show()
	_find_place()


func _process(delta: float) -> void:
	_open_for += delta
	_find_place()
	if Input.is_action_just_pressed(&"move_forward"):
		_step(-1)
	elif Input.is_action_just_pressed(&"move_back"):
		_step(1)
	if _open_for > wait and Input.is_action_just_pressed(&"interact"):
		pick(selected)


func _input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.pressed and button.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_step(-1 if button.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
		get_viewport().set_input_as_handled()


func _step(by: int) -> void:
	selected = posmod(selected + by, _rows.size())
	_show()


func pick(which: int) -> void:
	set_process(false)
	set_process_input(false)
	chosen.emit(which)
	queue_free()


## Only the chosen one carries the button.
func _show() -> void:
	for i: int in _rows.size():
		var button: Variant = []
		if i == selected:
			button = &"interact"
		_rows[i].show_pairs([[button, _words[i]]])
		_rows[i].modulate.a = 1.0 if i == selected else pale


## Outside of both figures, on the side of the one spoken to if there is room.
func _find_place() -> void:
	var view: Vector2 = _panel.get_viewport_rect().size
	var wide: Vector2 = _panel.get_combined_minimum_size()
	_panel.size = wide
	var talking := get_parent() as Talking
	var camera: Camera3D = get_viewport().get_camera_3d()
	if talking == null or talking.who == null or camera == null:
		_panel.position = (view - wide) * Vector2(0.5, 0.6)
		return
	var other: Vector3 = talking.who.mouth()
	var own: Vector3 = (talking.get_parent() as Node3D).global_position + Vector3.UP * 1.5
	var left: float = view.x
	var right: float = 0.0
	for figure: Vector3 in [other, own]:
		if camera.is_position_behind(figure):
			continue
		left = minf(left, camera.unproject_position(figure - camera.global_basis.x * figure_half).x)
		right = maxf(right, camera.unproject_position(figure + camera.global_basis.x * figure_half).x)
	var room_right: float = view.x - edge - right - gap
	var room_left: float = left - edge - gap
	if _side == 0:
		_side = 1 if camera.unproject_position(other).x >= camera.unproject_position(own).x else -1
		if (room_right if _side > 0 else room_left) < wide.x:
			_side = 1 if room_right >= room_left else -1
		for row: HintRow in _rows:
			row.alignment = BoxContainer.ALIGNMENT_BEGIN if _side > 0 else BoxContainer.ALIGNMENT_END
	var x: float = right + gap if _side > 0 else left - gap - wide.x
	var y: float = camera.unproject_position(other).y - wide.y * 0.3
	_panel.position = Vector2(clampf(x, edge, maxf(edge, view.x - edge - wide.x)), clampf(y, edge, maxf(edge, view.y - below - wide.y)))
