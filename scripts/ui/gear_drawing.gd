class_name GearDrawing
extends RefCounted
## Draws a thing of Gear and what it is good for; for the strap and the page.

const BARS: Array[Array] = [["gear.reach", "reach"], ["gear.power", "power"], ["gear.quickness", "quickness"]]
const BAR: float = 120.0


## For the Control the things are drawn on, without writing: a light edge and more
## light, so that dark iron stands out from a dark ground.
static func light_edge() -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/light_edge.gdshader")
	return paint


static func thing(on: Control, pictures: GearPictures, id: StringName, middle: Vector2, big: float, color := Color.WHITE) -> void:
	if id == &"fist":
		_fist(on, middle, big * 0.30, color)
		return
	on.draw_texture_rect_region(pictures.get_texture(), Rect2(middle - Vector2.ONE * big * 0.5, Vector2.ONE * big), pictures.region(Gear.ALL.find(id)), color)


## Name, one sentence and three bars around the middle x, from y down.
static func facts(on: Control, id: StringName, top: Vector2) -> void:
	var info: Dictionary = Gear.info(id)
	_centred(on, on.tr(info.name), top, 36, Ink.PAPER, &"light")
	_centred(on, on.tr(info.text), top + Vector2(0, 38), Ink.TEXT, Ink.SOFT)
	var step: float = 250.0
	for i: int in BARS.size():
		var x: float = top.x + (i - 1) * step
		var y: float = top.y + 82.0
		_centred(on, on.tr(BARS[i][0]), Vector2(x, y), Ink.SMALL, Ink.FADED)
		on.draw_line(Vector2(x - BAR * 0.5, y + 16), Vector2(x + BAR * 0.5, y + 16), Ink.FAINT, 3.0, true)
		on.draw_line(Vector2(x - BAR * 0.5, y + 16), Vector2(x - BAR * 0.5 + BAR * float(info[BARS[i][1]]), y + 16), Ink.GOLD, 3.0, true)


static func _centred(on: Control, text: String, at: Vector2, size: int, color: Color, cut: StringName = &"plain") -> void:
	var font: Font = Ink.font(cut)
	var wide: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	on.draw_string(font, at - Vector2(wide * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


## The bare hand has no model: a closed fist seen from the front.
static func _fist(on: Control, middle: Vector2, r: float, color: Color) -> void:
	var skin := Color(0.93, 0.74, 0.58) * color
	var edge := Color(0.36, 0.22, 0.16) * color
	for wide: float in [0.12, 0.0]:
		var paint: Color = edge if wide > 0.0 else skin
		_rod(on, middle + Vector2(-0.34, 0.52) * r, middle + Vector2(0.42, 0.52) * r, (0.40 + wide * 0.5) * r, paint)
	for i: int in 4:
		var top: Vector2 = middle + Vector2((i - 1.5) * 0.45, -0.52 + absf(i - 1.3) * 0.07) * r
		var low: Vector2 = Vector2(top.x, middle.y + 0.22 * r)
		_rod(on, top, low, 0.27 * r, edge)
		_rod(on, top, low, 0.21 * r, skin)
	_rod(on, middle + Vector2(-0.78, 0.50) * r, middle + Vector2(0.30, 0.34) * r, 0.27 * r, edge)
	_rod(on, middle + Vector2(-0.78, 0.50) * r, middle + Vector2(0.30, 0.34) * r, 0.21 * r, skin)


## A stroke with round ends.
static func _rod(on: Control, from: Vector2, to: Vector2, half: float, color: Color) -> void:
	on.draw_line(from, to, color, half * 2.0, true)
	on.draw_circle(from, half, color, true, -1.0, true)
	on.draw_circle(to, half, color, true, -1.0, true)
