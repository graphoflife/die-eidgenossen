class_name SkillHud
extends CanvasLayer
## The little that a skill shows on the picture: a dot to aim with, one bar,
## or the side of a cut. Everything else should be seen in the world.

const INK := Color(Ink.PAPER, 0.92)
const SHADOW := Color(Ink.DARK, 0.60)
const GOOD := Color(Ink.GOLD, 0.95)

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

## A small mark above whoever is held in view, INF = none; it fills while their blow comes.
var mark := Vector3.INF
var mark_filled: float = 0.0
## Above whoever strikes next: rings that close, and a flash just before the blow.
var warn := Vector3.INF
var warn_near: float = 0.0
## Set to 1 when a shot has met: four short strokes around the dot.
var hit_flash: float = 0.0
## Dots in the world: how an arrow will fly; the last one is where it meets.
var arc := PackedVector3Array()

## A ring around a point of the world: here something would hold. INF = none.
var ring := Vector3.INF
## Goals that are marked, in their order.
var marks := PackedVector3Array()

var _sheet := Control.new()


func _ready() -> void:
	_sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.draw.connect(_draw)
	add_child(_sheet)


func _process(delta: float) -> void:
	hit_flash = maxf(hit_flash - delta * 3.0, 0.0)
	_sheet.queue_redraw()


func _draw() -> void:
	var middle: Vector2 = _sheet.size * 0.5
	if hit_flash > 0.0:
		for way: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
			_sheet.draw_line(middle + way * (9.0 + 5.0 * hit_flash), middle + way * (17.0 + 5.0 * hit_flash), Color(INK, hit_flash), 2.5, true)
	if arc.size() > 1:
		_draw_arc()
	if ring != Vector3.INF and not get_viewport().get_camera_3d().is_position_behind(ring):
		var at: Vector2 = get_viewport().get_camera_3d().unproject_position(ring)
		_sheet.draw_circle(at, 19.0, SHADOW, false, 9.0, true)
		_sheet.draw_circle(at, 19.0, GOOD, false, 5.0, true)
	for place: Vector3 in marks:
		if not get_viewport().get_camera_3d().is_position_behind(place):
			var on: Vector2 = get_viewport().get_camera_3d().unproject_position(place)
			_sheet.draw_circle(on, 15.0, SHADOW, false, 8.0, true)
			_sheet.draw_circle(on, 15.0, GOOD, false, 4.0, true)
			_sheet.draw_circle(on, 4.0, GOOD)
	if spread >= 0.0:
		_sheet.draw_circle(middle, 6.5, SHADOW)
		_sheet.draw_circle(middle, 4.0, INK)
		if spread > 4.0:
			_sheet.draw_arc(middle, spread, 0.0, TAU, 48, SHADOW, 6.0, true)
			_sheet.draw_arc(middle, spread, 0.0, TAU, 48, INK, 2.8, true)
	if bar >= 0.0:
		var from: Vector2 = _measure() - Vector2(150.0, 5.0)
		_sheet.draw_style_box(Ink.breath_box(0.45), Rect2(from, Vector2(300, 10)).grow(56.0))
		_sheet.draw_rect(Rect2(from - Vector2(2, 2), Vector2(304, 14)), SHADOW)
		_sheet.draw_rect(Rect2(from + Vector2(300.0 * good.x, 0), Vector2(300.0 * (good.y - good.x), 10)), Color(GOOD, 0.65))
		var x: float = 300.0 * clampf(bar, 0.0, 1.0)
		_sheet.draw_rect(Rect2(from + Vector2(x - 2.5, -5.0), Vector2(5, 20)), INK)
		_sheet.draw_set_transform(Vector2.ZERO)
	var around: Vector2 = middle
	var camera: Camera3D = get_viewport().get_camera_3d()
	if centre != Vector3.INF and camera != null and not camera.is_position_behind(centre):
		around = camera.unproject_position(centre)
	if mark != Vector3.INF and camera != null and not camera.is_position_behind(mark):
		_draw_mark(camera.unproject_position(mark))
	if warn != Vector3.INF and camera != null and not camera.is_position_behind(warn):
		_draw_warn(camera.unproject_position(warn))
	if side >= 0:
		_draw_side(around, side, INK, 40.0)
	if threat >= 0:
		_draw_side(around, threat, Color(0.98, 0.40, 0.18, lerpf(0.45, 1.0, threat_near)), lerpf(74.0, 54.0, threat_near))
	if hearts.x >= 0:
		var line: Vector2 = _measure()
		# The own ones alone stand in the middle; with an opponent's there is a gap between both.
		var gap: float = 100.0 if hearts_most.y > 0 else 0.0
		var wide: float = (hearts_most.x + hearts_most.y - (1 if gap == 0.0 else 2)) * 22.0 + gap
		var left: float = -wide * 0.5
		_sheet.draw_style_box(Ink.breath_box(0.45), Rect2(line + Vector2(left, -4), Vector2(wide, 8)).grow(34.0))
		for i: int in hearts_most.x:
			_sheet.draw_circle(line + Vector2(left + (hearts_most.x - 1 - i) * 22.0, 0), 7.5, INK if i < hearts.x else SHADOW)
		for i: int in hearts_most.y:
			_sheet.draw_circle(line + Vector2(left + (hearts_most.x - 1 + i) * 22.0 + gap, 0), 7.5, Color(0.95, 0.45, 0.28, 0.95) if i < hearts.y else SHADOW)
		_sheet.draw_set_transform(Vector2.ZERO)


## From here on everything is drawn around the one line that all skills share,
## in the size the player has chosen.
func _measure() -> Vector2:
	var by: float = Options.text_scale()
	_sheet.draw_set_transform(Vector2(_sheet.size.x * 0.5, _sheet.size.y - Ink.MEASURE), 0.0, Vector2(by, by))
	return Vector2.ZERO


func _draw_arc() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	for i: int in arc.size():
		if camera.is_position_behind(arc[i]):
			continue
		var at: Vector2 = camera.unproject_position(arc[i])
		if i == arc.size() - 1:
			_sheet.draw_arc(at, 17.0, 0.0, TAU, 32, SHADOW, 8.0, true)
			_sheet.draw_arc(at, 17.0, 0.0, TAU, 32, INK, 4.0, true)
		else:
			_sheet.draw_circle(at, 7.5, SHADOW)
			_sheet.draw_circle(at, 5.0, Color(INK, 0.9))


func _draw_warn(at: Vector2) -> void:
	var red := Color(1.0, 0.36, 0.14)
	var flash: float = smoothstep(0.62, 0.72, warn_near)
	if flash <= 0.0:
		_sheet.draw_arc(at, lerpf(26.0, 9.0, warn_near / 0.62), 0.0, TAU, 32, Color(red, 0.35 + 0.6 * warn_near), 3.0, true)
		return
	# A star with four long points.
	var points := PackedVector2Array()
	var glow := PackedVector2Array()
	for i: int in 16:
		var far: float = [30.0, 6.5, 13.0, 6.5][i % 4] * lerpf(0.4, 1.0, flash)
		var way := Vector2.UP.rotated(i * TAU / 16.0)
		points.append(at + way * far)
		glow.append(at + way * (far * 1.25 + 3.0))
	_sheet.draw_colored_polygon(glow, red)
	_sheet.draw_colored_polygon(points, Color(1.0, 0.96, 0.82))


func _draw_mark(at: Vector2) -> void:
	var big: float = 13.0 + 4.0 * mark_filled
	var points := PackedVector2Array([at + Vector2(-big, -big * 1.3), at + Vector2(big, -big * 1.3), at])
	_sheet.draw_colored_polygon(PackedVector2Array([at + Vector2(-big - 4.0, -big * 1.3 - 2.5), at + Vector2(big + 4.0, -big * 1.3 - 2.5), at + Vector2(0, 5)]), SHADOW)
	_sheet.draw_colored_polygon(points, INK.lerp(Color(0.98, 0.40, 0.18), mark_filled))


func _draw_side(middle: Vector2, which: int, color: Color, far: float) -> void:
	if which == 3:
		_sheet.draw_arc(middle, 7.0 + (far - 34.0) * 0.4, 0.0, TAU, 24, color, 3.0, true)
		return
	# Seen from here a cut from their right comes from the left; the caller has turned it already.
	var angle: float = [-PI * 0.5, 0.0, PI][which]
	_sheet.draw_arc(middle, far, angle - 0.55, angle + 0.55, 20, SHADOW, 7.0, true)
	_sheet.draw_arc(middle, far, angle - 0.55, angle + 0.55, 20, color, 3.5, true)
