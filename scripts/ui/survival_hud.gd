extends Control
## Two thin lines at the lower left: stamina above, warmth below. They only
## appear while something is missing.

@export var survival: Survival
@export var line_size := Vector2(150.0, 4.0)
@export var margin := Vector2(48.0, 52.0)
@export var stamina_color := Color(0.86, 0.82, 0.68)
@export var warmth_color := Color(0.93, 0.56, 0.27)
@export var frozen_color := Color(0.55, 0.72, 0.92)

var _shown: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	var missing: bool = survival.stamina < 0.97 or survival.warmth < 0.95
	_shown = move_toward(_shown, 1.0 if missing else 0.0, delta * (2.0 if missing else 0.5))
	visible = _shown > 0.0
	if visible:
		queue_redraw()


func _draw() -> void:
	var at := Vector2(margin.x, size.y - margin.y)
	_draw_line(at, survival.stamina, stamina_color)
	_draw_line(at + Vector2(0, 12), survival.warmth, frozen_color.lerp(warmth_color, smoothstep(0.15, 0.6, survival.warmth)))
	# The part of stamina that the cold has taken away.
	var most: float = survival.most_stamina()
	if most < 0.98:
		draw_rect(Rect2(at + Vector2(line_size.x * most, 0), Vector2(line_size.x * (1.0 - most), line_size.y)), Color(frozen_color, 0.35 * _shown))


func _draw_line(at: Vector2, share: float, color: Color) -> void:
	draw_rect(Rect2(at - Vector2.ONE, line_size + Vector2.ONE * 2.0), Color(0, 0, 0, 0.35 * _shown))
	draw_rect(Rect2(at, Vector2(line_size.x * share, line_size.y)), Color(color, 0.85 * _shown))
