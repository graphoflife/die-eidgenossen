class_name ButtonIcon
extends Control
## Draws one button: a key, a part of the mouse, a button of the gamepad.
## Everything is drawn in code, in parchment with ink on it.

const LINE: float = 2.0

var mark: Dictionary = {}
var tall: float = 34.0


func _init(what: Dictionary, height: float = 34.0) -> void:
	mark = what
	tall = height
	custom_minimum_size = Vector2(_wide(), tall)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _wide() -> float:
	match mark.shape:
		&"key":
			return maxf(tall, _text_wide(mark.text) + tall * 0.55)
		&"mouse":
			return tall * (1.5 if mark.part == &"move" else 0.72)
		&"shoulder", &"trigger":
			return tall * 1.25
		&"stick":
			return tall * (1.0 if (mark.ways as Array).is_empty() else 1.45)
	return tall


func _letter() -> int:
	return roundi(tall * (0.56 if (mark.get("text", "") as String).length() == 1 else 0.45))


func _text_wide(text: String) -> float:
	return Ink.font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, _letter()).x


func _draw() -> void:
	var middle: Vector2 = size * 0.5
	# A dark rim, so that it also stands out on snow.
	match mark.shape:
		&"key":
			_plate(Rect2(Vector2.ZERO, size), tall * 0.2)
			_write(mark.text, middle - Vector2(0, tall * 0.03))
		&"mouse":
			_mouse(middle + Vector2(tall * 0.0, 0))
		&"face":
			_disc(middle, tall * 0.47)
			if Device.face == Device.Face.SHAPES:
				_shape(middle)
			elif Device.face == Device.Face.PLACES:
				_place(middle)
			else:
				_write(mark.text, middle)
		&"shoulder":
			_plate(Rect2(0, tall * 0.18, size.x, tall * 0.64), tall * 0.16)
			_write(_shoulder_name(), middle)
		&"trigger":
			_plate(Rect2(0, tall * 0.08, size.x, tall * 0.84), tall * 0.38)
			_write(_shoulder_name(), middle + Vector2(0, tall * 0.04))
		&"stick":
			_stick(middle)
		&"cross":
			_cross(middle)
		&"middle":
			_plate(Rect2(tall * 0.08, tall * 0.2, tall * 0.84, tall * 0.6), tall * 0.3)
			if mark.text == "back":
				for i: int in 2:
					draw_rect(Rect2(middle + Vector2(-0.16 + 0.10 * i, -0.13 + 0.08 * i) * tall, Vector2(0.22, 0.18) * tall), Ink.PAPER if i == 1 else Ink.DARK)
					draw_rect(Rect2(middle + Vector2(-0.16 + 0.10 * i, -0.13 + 0.08 * i) * tall, Vector2(0.22, 0.18) * tall), Ink.DARK, false, 1.5)
				return
			for i: int in 3:
				var y: float = middle.y + (i - 1) * tall * 0.13
				draw_line(Vector2(middle.x - tall * 0.17, y), Vector2(middle.x + tall * 0.17, y), Ink.DARK, LINE)


func _shoulder_name() -> String:
	return mark.text if Device.face == Device.Face.LETTERS else ({"LB": "L1", "RB": "R1", "LT": "L2", "RT": "R2"}[mark.text] as String)


func _plate(rect: Rect2, corner: float) -> void:
	var box := StyleBoxFlat.new()
	box.set_corner_radius_all(roundi(corner))
	box.corner_detail = 6
	box.bg_color = Ink.PAPER
	box.border_color = Ink.PAPER.darkened(0.42)
	box.border_width_bottom = roundi(tall * 0.085)
	box.shadow_color = Color(Ink.DARK, 0.45)
	box.shadow_size = 3
	draw_style_box(box, rect)


func _disc(at: Vector2, radius: float) -> void:
	draw_circle(at, radius + 2.5, Color(Ink.DARK, 0.4), true, -1.0, true)
	draw_circle(at, radius, Ink.PAPER, true, -1.0, true)


func _write(text: String, middle: Vector2, color: Color = Ink.DARK) -> void:
	var font: Font = ThemeDB.fallback_font
	var big: int = _letter()
	var wide: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x
	draw_string(font, middle + Vector2(-wide * 0.5, (font.get_ascent(big) - font.get_descent(big)) * 0.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, big, color)


func _mouse(middle: Vector2) -> void:
	var body := Rect2(middle - Vector2(tall * 0.32, tall * 0.47), Vector2(tall * 0.64, tall * 0.94))
	var part: StringName = mark.part
	var box := StyleBoxFlat.new()
	box.set_corner_radius_all(roundi(tall * 0.3))
	box.corner_detail = 10
	box.bg_color = Ink.DARK
	box.bg_color.a = 0.72
	box.border_color = Ink.PAPER
	box.set_border_width_all(2)
	box.shadow_color = Color(Ink.DARK, 0.4)
	box.shadow_size = 3
	draw_style_box(box, body)
	if part == &"left" or part == &"right":
		var half := StyleBoxFlat.new()
		half.bg_color = Ink.PAPER
		half.corner_detail = 10
		var rect := Rect2(body.position + Vector2(2, 2), Vector2(body.size.x * 0.5 - 3.0, tall * 0.40))
		if part == &"left":
			half.corner_radius_top_left = roundi(tall * 0.27)
		else:
			half.corner_radius_top_right = roundi(tall * 0.27)
			rect.position.x = middle.x + 1.0
		draw_style_box(half, rect)
	else:
		draw_line(Vector2(middle.x, body.position.y + tall * 0.14), Vector2(middle.x, body.position.y + tall * 0.34), Ink.PAPER, tall * (0.15 if part == &"wheel" else 0.08), true)
	draw_line(Vector2(body.position.x + 1, body.position.y + tall * 0.44), Vector2(body.end.x - 1, body.position.y + tall * 0.44), Ink.PAPER, 1.5)
	if part == &"move":
		for side: float in [-1.0, 1.0]:
			_arrow(middle + Vector2(side * tall * 0.56, 0), Vector2(side, 0), tall * 0.13, Ink.PAPER)


func _arrow(at: Vector2, way: Vector2, big: float, color: Color) -> void:
	var across: Vector2 = way.orthogonal()
	draw_colored_polygon(PackedVector2Array([at + way * big, at - way * big * 0.5 + across * big, at - way * big * 0.5 - across * big]), color)


func _stick(middle: Vector2) -> void:
	var ways: Array = mark.ways
	_disc(middle, tall * (0.31 if not ways.is_empty() else 0.45))
	_write(mark.text, middle)
	if ways.is_empty():
		draw_arc(middle, tall * 0.37, 0.0, TAU, 28, Ink.DARK, 1.5, true)
	for way: Vector2i in ways:
		_arrow(middle + Vector2(way) * tall * (0.54 if way.y == 0 else 0.42), Vector2(way), tall * (0.13 if way.y == 0 else 0.10), Ink.PAPER)


func _cross(middle: Vector2) -> void:
	var arm: float = tall * 0.30
	draw_circle(middle, tall * 0.5, Color(Ink.DARK, 0.4), true, -1.0, true)
	for lying: bool in [true, false]:
		var half := Vector2(tall * 0.46, arm * 0.5) if lying else Vector2(arm * 0.5, tall * 0.46)
		draw_rect(Rect2(middle - half, half * 2.0), Ink.PAPER.darkened(0.45))
	var way := Vector2(mark.part as Vector2i)
	var reach: Vector2 = way * tall * 0.46 + way.orthogonal() * arm * 0.5
	draw_rect(Rect2(middle - way.orthogonal() * arm * 0.5, reach + way.orthogonal() * arm * 0.5).abs(), Ink.PAPER)


## Four small buttons, the one that is meant is full.
func _place(at: Vector2) -> void:
	const WAYS: Dictionary = {"A": Vector2.DOWN, "B": Vector2.RIGHT, "X": Vector2.LEFT, "Y": Vector2.UP}
	for letter: String in WAYS:
		var spot: Vector2 = at + (WAYS[letter] as Vector2) * tall * 0.25
		if letter == mark.text:
			draw_circle(spot, tall * 0.13, Ink.DARK, true, -1.0, true)
		else:
			draw_arc(spot, tall * 0.09, 0.0, TAU, 20, Color(Ink.DARK, 0.45), 1.5, true)


## The four shapes instead of letters.
func _shape(at: Vector2) -> void:
	var r: float = tall * 0.21
	match mark.text:
		"A":
			draw_line(at - Vector2(r, r), at + Vector2(r, r), Ink.DARK, 2.5, true)
			draw_line(at - Vector2(r, -r), at + Vector2(r, -r), Ink.DARK, 2.5, true)
		"B":
			draw_arc(at, r * 1.1, 0.0, TAU, 28, Ink.DARK, 2.5, true)
		"X":
			draw_rect(Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), Ink.DARK, false, 2.5)
		"Y":
			draw_polyline(PackedVector2Array([at + Vector2(0, -r * 1.2), at + Vector2(r * 1.1, r * 0.8), at + Vector2(-r * 1.1, r * 0.8), at + Vector2(0, -r * 1.2)]), Ink.DARK, 2.5, true)
