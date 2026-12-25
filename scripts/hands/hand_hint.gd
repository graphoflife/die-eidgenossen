class_name HandHint
extends CanvasLayer
## Which button is which hand: a small mouse with one dark half, or the trigger of
## a gamepad, on the side of that hand. Quiet: only for a moment after taking, and
## where the thing can be set on something, and only the first few times. A ring
## closes while the button is held; when it is full, the hand opens.
## Stands in until the button icons of the interface are here.

const PAPER := Color(0.93, 0.87, 0.73, 0.92)
const INK := Color(0.17, 0.11, 0.07, 0.95)
const WARM := Color(0.78, 0.36, 0.12, 0.95)

## So long after taking something, and so often in one run.
@export var seconds: float = 2.5
@export var times: int = 4
## Pixels from the middle and from the lower edge.
@export var apart: float = 90.0
@export var from_below: float = 92.0

var hands: TwoHands
var _left: Array[float] = [0.0, 0.0]
var _shown: Array[int] = [0, 0]
var _strong: Array[float] = [0.0, 0.0]
var _place: Array[bool] = [false, false]
var _look_in: float = 0.0
var _pad: bool = false
var _sheet := Control.new()


func _ready() -> void:
	_sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.draw.connect(_draw)
	add_child(_sheet)
	hands.took.connect(func(_thing: Carried, hand: int) -> void:
		_shown[hand] += 1
		if _shown[hand] <= times:
			_left[hand] = seconds)


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.4:
		_pad = true
	elif event is InputEventKey or event is InputEventMouseButton:
		_pad = false


func _process(delta: float) -> void:
	_look_in -= delta
	if _look_in <= 0.0:
		_look_in = 0.15
		for hand: int in 2:
			_place[hand] = _shown[hand] <= times and hands.place_ahead(hand)
	var needed: bool = false
	for hand: int in 2:
		_left[hand] = maxf(_left[hand] - delta, 0.0)
		var wanted: bool = not hands.is_free(hand) and hands.things[hand].shows_button() and (_left[hand] > 0.0 or _place[hand] or hands.opening(hand) > 0.05)
		_strong[hand] = move_toward(_strong[hand], 1.0 if wanted else 0.0, delta * 5.0)
		needed = needed or _strong[hand] > 0.0
	if needed or _sheet.visible:
		_sheet.visible = needed
		_sheet.queue_redraw()


## At the lower edge, left of the middle for the left hand and right for the
## right one, away from the figure and from what it carries.
func _draw() -> void:
	var high: float = _sheet.size.y
	for hand: int in 2:
		var strong: float = _strong[hand]
		if strong <= 0.0:
			continue
		_sheet.draw_set_transform(Vector2(_sheet.size.x * 0.5 + (apart if hand == 1 else -apart), high - from_below))
		if _pad:
			_trigger(hand, strong)
		else:
			_mouse(hand, strong)
		var share: float = hands.opening(hand)
		if share > 0.05:
			_sheet.draw_arc(Vector2.ZERO, 27.0, -PI * 0.5, -PI * 0.5 + TAU * share, 40, Color(WARM, WARM.a * strong), 3.0, true)
	_sheet.draw_set_transform(Vector2.ZERO)


## The right hand is the left button: the hand that strikes.
func _mouse(hand: int, strong: float) -> void:
	var ink := Color(INK, INK.a * strong)
	var body := StyleBoxFlat.new()
	body.bg_color = Color(PAPER, PAPER.a * strong)
	body.border_color = ink
	body.set_border_width_all(2)
	body.set_corner_radius_all(11)
	_sheet.draw_style_box(body, Rect2(-11, -16, 22, 32))
	var key := StyleBoxFlat.new()
	key.bg_color = Color(WARM, WARM.a * strong)
	if hand == 1:
		key.corner_radius_top_left = 10
		_sheet.draw_style_box(key, Rect2(-9, -14, 8, 14))
	else:
		key.corner_radius_top_right = 10
		_sheet.draw_style_box(key, Rect2(1, -14, 8, 14))
	_sheet.draw_line(Vector2(-10, 1), Vector2(10, 1), ink, 1.5)
	_sheet.draw_line(Vector2(0, -15), Vector2(0, 1), ink, 1.5)


func _trigger(hand: int, strong: float) -> void:
	var key := StyleBoxFlat.new()
	key.bg_color = Color(PAPER, PAPER.a * strong)
	key.border_color = Color(INK, INK.a * strong)
	key.set_border_width_all(2)
	key.set_corner_radius_all(5)
	key.corner_radius_top_left = 14 if hand == 0 else 5
	key.corner_radius_top_right = 5 if hand == 0 else 14
	_sheet.draw_style_box(key, Rect2(-15, -12, 30, 24))
	var font: Font = ThemeDB.fallback_font
	_sheet.draw_string(font, Vector2(-15, 6), "LT" if hand == 0 else "RT", HORIZONTAL_ALIGNMENT_CENTER, 30, 15, Color(INK, INK.a * strong))
