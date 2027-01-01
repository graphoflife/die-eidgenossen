class_name PickRow
extends MenuValue
## A setting without words or numbers: a row of small discs, the chosen one ringed.
## With colours each disc shows its own. Left, right, mouse and controller as in MenuValue.

const APART: float = 27.0
## Closer together when the row is long.
const LONGEST: float = 300.0
const DISC: float = 7.5

var colors: Array = []


static func of(name_of: String, means: Array, now: Variant, shown: Array = []) -> PickRow:
	var made := PickRow.new()
	made.title = name_of
	made.words = means
	made.values = means
	made.colors = shown
	made.value = made.nearest(now)
	return made


## A colour that is not in the row counts as the one most like it.
func nearest(to: Variant) -> Variant:
	if to is not Color or values.has(to):
		return to
	var best: Color = values[0]
	for one: Color in values:
		if _apart(one, to) < _apart(best, to):
			best = one
	return best


static func _apart(a: Color, b: Color) -> float:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()


func show_value(now: Variant) -> void:
	value = nearest(now)
	queue_redraw()


func _step() -> float:
	return minf(APART, LONGEST / maxf(values.size() - 1, 1))


func _spot(i: int) -> Vector2:
	return Vector2(size.x - 12.0 - (values.size() - 1 - i) * _step(), size.y * 0.5)


func _touch(x: float) -> void:
	var i: int = roundi((x - _spot(0).x) / _step())
	if i >= 0 and i < values.size():
		_set_to(values[i])


func _draw() -> void:
	var font: Font = Ink.font()
	var line: float = (size.y + font.get_ascent(Ink.TEXT) - font.get_descent(Ink.TEXT)) * 0.5
	draw_string(font, Vector2(0, line), tr(title), HORIZONTAL_ALIGNMENT_LEFT, -1, Ink.TEXT, Ink.PAPER.lerp(Ink.GOLD, _in))
	draw_line(Vector2(0, size.y - 1), Vector2(size.x, size.y - 1), Ink.FAINT.lerp(Color(Ink.GOLD, 0.5), _in), 1.0)
	for i: int in values.size():
		var chosen: bool = values[i] == value
		if colors.is_empty():
			draw_circle(_spot(i), DISC * (0.95 if chosen else 0.5), Ink.PAPER.lerp(Ink.GOLD, _in) if chosen else Ink.FADED, true, -1.0, true)
			continue
		draw_circle(_spot(i), DISC + 1.5, Color(Ink.PAPER, 0.30), true, -1.0, true)
		draw_circle(_spot(i), DISC, (colors[i] as Color).linear_to_srgb(), true, -1.0, true)
		if chosen:
			draw_arc(_spot(i), DISC + 4.5, 0.0, TAU, 32, Ink.PAPER.lerp(Ink.GOLD, _in), 2.0, true)
