class_name SkillHud
extends CanvasLayer
## The little that a skill shows on the picture: a dot to aim with, one bar,
## or the side of a cut. Everything else should be seen in the world.

const INK := Color(0.97, 0.93, 0.82, 0.85)
const SHADOW := Color(0, 0, 0, 0.45)
const GOOD := Color(0.98, 0.75, 0.30, 0.95)

## Radius of the ring around the dot in pixels, below 0 = no dot.
var spread: float = -1.0
## 0-1, below 0 = no bar; and the stretch that is good.
var bar: float = -1.0
var good := Vector2.ZERO
## Side of the own cut and of the opponent's: -1 = none, 0 above, 1 right, 2 left, 3 thrust.
var side: int = -1
var threat: int = -1
## Hits left: own, opponent's; below 0 = not shown.
var hearts := Vector2i(-1, -1)
var hearts_most := Vector2i(3, 3)
## The sides are drawn around this point of the world, for example the chest of the opponent.
var centre := Vector3.INF
## 0-1: how far the opponent's blow has come.
var threat_near: float = 1.0

var _sheet := Control.new()


func _ready() -> void:
	_sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.draw.connect(_draw)
	add_child(_sheet)


func _process(_delta: float) -> void:
	_sheet.queue_redraw()


func _draw() -> void:
	var middle: Vector2 = _sheet.size * 0.5
	if spread >= 0.0:
		_sheet.draw_circle(middle, 3.0, SHADOW)
		_sheet.draw_circle(middle, 2.0, INK)
		if spread > 4.0:
			_sheet.draw_arc(middle, spread, 0.0, TAU, 48, SHADOW, 3.0, true)
			_sheet.draw_arc(middle, spread, 0.0, TAU, 48, INK, 1.4, true)
	if bar >= 0.0:
		var from := Vector2(middle.x - 130.0, _sheet.size.y - 178.0)
		_sheet.draw_rect(Rect2(from - Vector2(2, 2), Vector2(264, 12)), SHADOW)
		_sheet.draw_rect(Rect2(from + Vector2(260.0 * good.x, 0), Vector2(260.0 * (good.y - good.x), 8)), Color(GOOD, 0.45))
		var x: float = 260.0 * clampf(bar, 0.0, 1.0)
		_sheet.draw_rect(Rect2(from + Vector2(x - 2.0, -4.0), Vector2(4, 16)), INK)
	var around: Vector2 = middle
	var camera: Camera3D = get_viewport().get_camera_3d()
	if centre != Vector3.INF and camera != null and not camera.is_position_behind(centre):
		around = camera.unproject_position(centre)
	if side >= 0:
		_draw_side(around, side, INK, 40.0)
	if threat >= 0:
		_draw_side(around, threat, Color(0.98, 0.40, 0.18, lerpf(0.45, 1.0, threat_near)), lerpf(74.0, 54.0, threat_near))
	if hearts.x >= 0:
		for i: int in hearts_most.x:
			_sheet.draw_circle(Vector2(middle.x - 60.0 - i * 18.0, _sheet.size.y - 172.0), 6.0, INK if i < hearts.x else SHADOW)
		for i: int in hearts_most.y:
			_sheet.draw_circle(Vector2(middle.x + 60.0 + i * 18.0, _sheet.size.y - 172.0), 6.0, Color(0.95, 0.45, 0.28, 0.9) if i < hearts.y else SHADOW)


func _draw_side(middle: Vector2, which: int, color: Color, far: float) -> void:
	if which == 3:
		_sheet.draw_arc(middle, 7.0 + (far - 34.0) * 0.4, 0.0, TAU, 24, color, 3.0, true)
		return
	# Seen from here a cut from their right comes from the left; the caller has turned it already.
	var angle: float = [-PI * 0.5, 0.0, PI][which]
	_sheet.draw_arc(middle, far, angle - 0.55, angle + 0.55, 20, SHADOW, 7.0, true)
	_sheet.draw_arc(middle, far, angle - 0.55, angle + 0.55, 20, color, 3.5, true)
