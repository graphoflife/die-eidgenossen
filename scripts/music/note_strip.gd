class_name NoteStrip
extends CanvasLayer
## The quiet help while playing: nine small discs, low to high, with their keys.
## With a gamepad they stand in a circle like the stick. A tune one learns
## glows softly on the next note.

const INK := Color(0.97, 0.93, 0.82)
const SHADOW := Color(0, 0, 0, 0.40)
const GLOW := Color(0.99, 0.74, 0.28)
const APART: float = 46.0
const ABOVE_EDGE: float = 205.0
const RADIUS: float = 13.0
const RING: float = 62.0
## The help steps back once somebody plays, share that stays visible.
const FADED: float = 0.45
const FADES_AFTER: float = 14.0

var names: Array = []
var note: int = -1
var loud: float = 0.6
## 1 = full of air.
var breath: float = 1.0
var with_pad: bool = false
## Notes of the tune to learn and how many of them are done.
var phrase: Array = []
var reached: int = 0
## The teacher plays this note now.
var shown: int = -1

var _sheet := Control.new()
var _age: float = 0.0
var _lit := PackedFloat32Array()


func _ready() -> void:
	_sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.draw.connect(_draw)
	add_child(_sheet)
	_lit.resize(names.size())


func _process(delta: float) -> void:
	_age += delta
	for i: int in _lit.size():
		_lit[i] = 1.0 if i == note else move_toward(_lit[i], 0.0, delta * 3.5)
	_sheet.modulate.a = lerpf(1.0, FADED, smoothstep(FADES_AFTER, FADES_AFTER + 4.0, _age)) if phrase.is_empty() else 1.0
	_sheet.queue_redraw()


func place(i: int) -> Vector2:
	var middle := Vector2(_sheet.size.x * 0.5, _sheet.size.y - ABOVE_EDGE)
	if not with_pad:
		return middle + Vector2((i - (names.size() - 1) * 0.5) * APART, -i * 3.0)
	if i == 0:
		return middle
	return middle + Vector2.from_angle(PI * 0.5 + (i - 1) * TAU / 8.0) * RING


func _draw() -> void:
	var font: Font = ThemeDB.fallback_font
	var next: int = int(phrase[reached]) if reached < phrase.size() else -1
	for i: int in names.size():
		var at: Vector2 = place(i)
		var lit: float = _lit[i]
		_sheet.draw_circle(at, RADIUS + 2.0, SHADOW)
		if i == next or i == shown:
			_sheet.draw_arc(at, RADIUS + 4.5, 0.0, TAU, 32, Color(GLOW, 0.9 if i == shown else 0.55 + 0.25 * sin(_age * 4.0)), 2.5, true)
		if lit > 0.0:
			_sheet.draw_circle(at, RADIUS * lerpf(0.7, 1.25, loud), Color(GLOW, 0.85 * lit))
		_sheet.draw_arc(at, RADIUS, 0.0, TAU, 28, Color(INK, 0.55), 1.2, true)
		if not with_pad:
			_sheet.draw_string(font, at + Vector2(-20, 5), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, 40, 14, Color(INK, 0.9))
		_sheet.draw_string(font, at + Vector2(-20, RADIUS + 15), str(names[i]), HORIZONTAL_ALIGNMENT_CENTER, 40, 10, Color(INK, 0.55))
	if breath < 0.999:
		var from: Vector2 = place(0) if not with_pad else Vector2(_sheet.size.x * 0.5 - 92.0, _sheet.size.y - ABOVE_EDGE + RING)
		var wide: float = APART * 8.0 if not with_pad else 184.0
		_sheet.draw_rect(Rect2(from + Vector2(0, 36), Vector2(wide, 3)), SHADOW)
		_sheet.draw_rect(Rect2(from + Vector2(0, 36), Vector2(wide * breath, 3)), Color(INK, 0.6))
	if not phrase.is_empty():
		var start := Vector2(_sheet.size.x * 0.5 - (phrase.size() - 1) * 9.0, _sheet.size.y - ABOVE_EDGE - 58.0 - (RING if with_pad else 0.0))
		for i: int in phrase.size():
			var spot: Vector2 = start + Vector2(i * 18.0, -float(phrase[i]) * 3.0)
			_sheet.draw_circle(spot, 5.5, SHADOW)
			_sheet.draw_circle(spot, 4.0, GLOW if i < reached else Color(INK, 0.45))
