class_name WaySheet
extends CanvasLayer
## What the way-finding game writes: above in the middle the direction, small under it how many were found; for a
## moment that one was right; and with the hint button where it lies and how far. Before that nothing tells.

@export var hint_seconds: float = 5.0
@export var praise_seconds: float = 3.0
## Pixels.
@export var from_top: float = 26.0
@export var broad: float = 860.0
@export var from_edge: float = 90.0

const WARM := Color(1.0, 0.80, 0.44)

var _card := PanelContainer.new()
var _praise := Ink.label("", Ink.SMALL, WARM)
var _words := Ink.label("", Ink.TEXT, Ink.PAPER)
var _count := Ink.label("", Ink.SMALL, Ink.SOFT)
var _mark := Control.new()
var _veil := ColorRect.new()
var _hint_for: float = 0.0
var _praise_for: float = 0.0
## Where the goal is in the world, and how far away.
var _goal := Vector3.ZERO
var _away: float = 0.0


func _ready() -> void:
	layer = 6
	_veil.color = Color(0.93, 0.95, 0.97, 0.0)
	_mark.draw.connect(_draw_mark)
	for one: Control in [_veil, _mark]:
		one.set_anchors_preset(Control.PRESET_FULL_RECT)
		one.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(one)
	_card.add_theme_stylebox_override(&"panel", Ink.breath_box(0.55))
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_card.offset_top = from_top
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override(&"separation", 2)
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for one: Label in [_praise, _words, _count]:
		one.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		one.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		rows.add_child(one)
	_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_words.custom_minimum_size.x = broad
	_card.add_child(rows)
	add_child(_card)
	_praise.visible = false


## count "" = none.
func write(words: String, count: String) -> void:
	_words.text = words
	_words.visible = words != ""
	_count.text = count
	_count.visible = count != ""


func praise(words: String) -> void:
	_praise.text = words
	_praise_for = praise_seconds
	_hint_for = 0.0
	_mark.queue_redraw()


func hint() -> void:
	_hint_for = hint_seconds


func is_hinting() -> bool:
	return _hint_for > 0.0


## share: 0 = clear, 1 = nothing but cloud.
func veil(share: float) -> void:
	_veil.color.a = share


func aim(goal: Vector3, away: float) -> void:
	_goal = goal
	_away = away


func _process(delta: float) -> void:
	_praise_for -= delta
	_praise.visible = _praise_for > 0.0
	_praise.modulate.a = smoothstep(0.0, 0.5, _praise_for)
	_card.visible = _praise.visible or _words.visible or _count.visible
	if is_hinting():
		_hint_for -= delta
		_mark.queue_redraw()
		if not is_hinting():
			_mark.queue_redraw()


## A ring around the goal if it is in the picture, else an arrow at the edge where one has to turn to.
func _draw_mark() -> void:
	var eye: Camera3D = get_viewport().get_camera_3d()
	if not is_hinting() or eye == null:
		return
	var seen: float = smoothstep(0.0, 0.6, _hint_for)
	var bright := Color(WARM, seen)
	var dark := Color(Ink.DARK, 0.7 * seen)
	var view: Vector2 = _mark.size
	var local: Vector3 = eye.global_transform.affine_inverse() * _goal
	var room := Rect2(Vector2.ZERO, view).grow(-from_edge)
	var at: Vector2 = eye.unproject_position(_goal) if local.z < 0.0 else Vector2.INF
	if at.is_finite() and room.has_point(at):
		for ring: Array in [[dark, 9.0], [bright, 4.0]]:
			_mark.draw_arc(at, 26.0, 0.0, TAU, 40, ring[0], ring[1], true)
	else:
		# To the side it is on; what lies behind is reached by turning, not by diving.
		var way := Vector2(local.x, -local.y if local.z < 0.0 else 0.0)
		way = way.normalized() if way.length() > 1.0 else Vector2.RIGHT
		if local.z >= 0.0:
			way = Vector2(signf(local.x) if local.x != 0.0 else 1.0, 0.0)
		var half: Vector2 = room.size * 0.5
		at = view * 0.5 + way * minf(half.x / maxf(absf(way.x), 0.001), half.y / maxf(absf(way.y), 0.001))
		for tip: Array in [[dark, 30.0], [bright, 22.0]]:
			var side: Vector2 = way.orthogonal() * float(tip[1]) * 0.75
			var long: Vector2 = way * float(tip[1]) * 1.35
			for half_of: Vector2 in [side, -side]:
				_mark.draw_colored_polygon(PackedVector2Array([at + long, at - long + half_of, at - long * 0.45]), tip[0])
	var text: String = "%.0f km" % maxf(_away / 1000.0, 1.0)
	var big: int = roundi(24 * Options.text_scale())
	var wide: float = Ink.font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x
	var foot := Vector2(clampf(at.x - wide * 0.5, 8.0, view.x - wide - 8.0), at.y + 62.0)
	_mark.draw_string_outline(Ink.font(), foot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, big, 8, dark)
	_mark.draw_string(Ink.font(), foot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, big, bright)
