extends Control
## Lower left, only while it matters: a flame when the cold gets through, a
## breath while a fight or a wrestling bout costs strength. Each with one stroke
## of the pen that gets shorter.
## Switched off for now at the wish of the user (26 December 2026).

@export var is_wanted: bool = false
@export var survival: Survival
@export var stroke := Vector2(210.0, 11.0)
@export var margin := Vector2(64.0, 64.0)
## They appear below these values and leave a little above them.
@export var stamina_from: float = 0.90
@export var warmth_from: float = 0.70
@export var stamina_color := Color(0.957, 0.914, 0.820)
@export var warmth_color := Color(0.965, 0.60, 0.28)
@export var frozen_color := Color(0.55, 0.74, 0.95)

const STAY: float = 0.06

var _breath: float = 0.0
var _warmth: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = is_wanted
	set_process(is_wanted)


func _process(delta: float) -> void:
	if get_tree().paused:
		visible = false
		return
	_breath = _next(_breath, survival.stamina, stamina_from, delta)
	_warmth = _next(_warmth, survival.warmth, warmth_from, delta)
	visible = _breath > 0.0 or _warmth > 0.0
	if visible:
		queue_redraw()


func _next(shown: float, value: float, from: float, delta: float) -> float:
	var wanted: bool = value < from + (STAY if shown > 0.5 else 0.0)
	return move_toward(shown, 1.0 if wanted else 0.0, delta * (2.5 if wanted else 0.8))


func _draw() -> void:
	var by: float = Options.text_scale()
	draw_set_transform(Vector2(0, size.y), 0.0, Vector2(by, by))
	var both: float = 34.0 * minf(_warmth, _breath)
	draw_style_box(Ink.breath_box(0.60 * maxf(_warmth, _breath)), Rect2(margin.x - 34.0, -margin.y - both - 10.0, stroke.x + 48.0, both + 30.0).grow(46.0))
	var at := Vector2(margin.x, -margin.y)
	if _warmth > 0.0:
		var color: Color = frozen_color.lerp(warmth_color, smoothstep(0.15, 0.6, survival.warmth))
		_stroke(at, survival.warmth, color, _warmth)
		_flame(at + Vector2(-20, 3), color, _warmth)
		at.y -= 34.0 * _warmth
	if _breath > 0.0:
		_stroke(at, survival.stamina, stamina_color, _breath)
		_air(at + Vector2(-20, 3), stamina_color, _breath)


## Thick where the pen begins, thin where it leaves the paper.
func _stroke(at: Vector2, share: float, color: Color, shown: float) -> void:
	draw_colored_polygon(_pen(at, stroke.x, stroke.y + 5.0, 2.5), Color(Ink.DARK, 0.62 * shown))
	if share > 0.02:
		draw_colored_polygon(_pen(at, stroke.x * share, stroke.y, 0.0), Color(color, 0.95 * shown))


func _pen(at: Vector2, long: float, thick: float, wider: float) -> PackedVector2Array:
	var middle: float = at.y + stroke.y * 0.5
	return PackedVector2Array([Vector2(at.x - wider, middle - thick * 0.36), Vector2(at.x + long * 0.12, middle - thick * 0.5), Vector2(at.x + long + wider, middle - thick * 0.12),
		Vector2(at.x + long + wider, middle + thick * 0.12), Vector2(at.x + long * 0.12, middle + thick * 0.5), Vector2(at.x - wider, middle + thick * 0.36)])


func _flame(at: Vector2, color: Color, shown: float) -> void:
	var shape := PackedVector2Array()
	for p: Vector2 in [Vector2(0, -12), Vector2(4, -5), Vector2(7, 1), Vector2(6, 7), Vector2(2, 10), Vector2(-2, 10), Vector2(-6, 7), Vector2(-7, 2), Vector2(-4, -2), Vector2(-2, -6)]:
		shape.append(at + p)
	draw_colored_polygon(shape, Color(color, shown))
	draw_polyline(shape + PackedVector2Array([shape[0]]), Color(Ink.DARK, 0.5 * shown), 1.5, true)


## Two curls of breath.
func _air(at: Vector2, color: Color, shown: float) -> void:
	for i: int in 2:
		var y: float = at.y - 3.0 + i * 7.0
		draw_line(Vector2(at.x - 8, y), Vector2(at.x + 3, y), Color(color, shown), 2.2, true)
		draw_arc(Vector2(at.x + 3, y - 3.5 * (1 - 2 * i)), 3.5, PI * 0.5 * (1 - 2 * i), -PI * 0.75 * (1 - 2 * i), 12, Color(color, shown), 2.2, true)
