class_name SwissMap
extends Control
## Switzerland and the Alps around it, painted from our own height data, with pins. Shows and tells
## what is chosen; what a pin means is up to the page.
##
## A pin: middle = Swiss coordinates (LV03), name, anything else.

signal pin_chosen(index: int)
## Open land: where one has clicked beside all pins, Swiss coordinates.
signal land_chosen(point: Vector2)

const NONE: int = -1
## The whole country, and all there is.
const COUNTRY: float = 330000.0
const WIDEST: float = 1050000.0
const PIN_REACH: float = 26.0
## The ring in the middle while the stick moves the map, pixels.
const RING: float = 24.0
const HOME := Vector2(660000, 185000)
## The middle of the picture stays in here.
const ROOM := Rect2(360000, -190000, 940000, 580000)

@export var glide: float = 3.4
## So much land is seen at least across the picture, metres.
@export var closest: float = 14000.0
## Shares of the picture per second.
@export var roam_speed: float = 0.55
@export var town_color := Color(0.957, 0.914, 0.820, 0.80)
## The middle of what one looks at lies here, as a share of the picture: the
## left side belongs to the menu.
@export var eye := Vector2(0.50, 0.48)

## Here something is written over the map: no names of lakes and towns.
var covered := Rect2()
var pins: Array[Dictionary] = []
var chosen: int = NONE
## A free spot instead of a pin; INF = none.
var spot := Vector2.INF

## Where the player stands, Swiss coordinates; INF = is not shown.
var here := Vector2.INF
## The way they look, radians, 0 = north, to the right; NAN = a ring instead of an arrow.
var facing: float = NAN
## Somebody moves over the map with the stick.
var ring: bool = false
var _middle := HOME
var _wide: float = COUNTRY
var _to_middle := HOME
var _to_wide: float = COUNTRY
var _hovered: int = NONE
var _pressed_at := Vector2.INF
var _moved: float = 0.0
var _marks := Control.new()
var _paint := ShaderMaterial.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	clip_contents = true
	# Also where a place has a small square of its own.
	var land: SwissLand = SwissLand.big()
	_paint.shader = preload("res://shaders/painted_map.gdshader")
	_paint.set_shader_parameter(&"measured", preload("res://data/land/measured.png"))
	for part: Array in [[&"middle", land.middle_heights, land.middle_lakes, SwissLand.MIDDLE_CORNER, SwissLand.MIDDLE_STEP],
			[&"wide", land.wide_heights, land.wide_lakes, SwissLand.WIDE_CORNER, SwissLand.WIDE_STEP],
			[&"alps", AlpsLand.heights, AlpsLand.lakes, AlpsLand.CORNER, AlpsLand.STEP]]:
		_paint.set_shader_parameter("%s_heights" % part[0], part[1])
		_paint.set_shader_parameter("%s_lakes" % part[0], part[2])
		_paint.set_shader_parameter("%s_frame" % part[0], Vector3(part[3].x, part[3].y, part[4]))
		_paint.set_shader_parameter("%s_points" % part[0], (part[1] as Texture2D).get_size())
	var sheet := ColorRect.new()
	sheet.material = _paint
	sheet.set_anchors_preset(PRESET_FULL_RECT)
	sheet.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(sheet)
	_marks.set_anchors_preset(PRESET_FULL_RECT)
	_marks.mouse_filter = MOUSE_FILTER_IGNORE
	_marks.draw.connect(_draw_marks)
	add_child(_marks)


func choose(index: int) -> void:
	chosen = index
	spot = Vector2.INF
	if index != NONE:
		look_at_land(pins[index].middle, minf(_to_wide, 62000.0))


func look_at_land(point: Vector2, wide: float) -> void:
	_to_middle = point
	_to_wide = clampf(wide, closest, WIDEST)


## At once, without gliding there.
func begin_at(point: Vector2, wide: float) -> void:
	look_at_land(point, wide)
	_middle = _to_middle
	_wide = _to_wide


## All pins in view, seen from above first.
func show_all(from_above: bool = true) -> void:
	if from_above:
		_middle = HOME
		_wide = COUNTRY
	if pins.is_empty():
		look_at_land(HOME, COUNTRY * 0.92)
		return
	var box := Rect2(pins[0].middle, Vector2.ZERO)
	for pin: Dictionary in pins:
		box = box.expand(pin.middle)
	look_at_land(box.get_center(), maxf(maxf(box.size.x, box.size.y * 1.6) * 2.6, 90000.0))


## The land is pushed along below the ring in the middle; near a place it stops
## there by itself as soon as the stick rests. way: 0-1 long, right and down.
func roam(way: Vector2, delta: float) -> void:
	ring = true
	if way != Vector2.ZERO:
		_to_middle = (_to_middle + Vector2(way.x, -way.y) * _wide * roam_speed * delta).clamp(ROOM.position, ROOM.end)
		return
	var pin: int = pin_below()
	if pin != NONE:
		_to_middle = _to_middle.lerp(pins[pin].middle, 1.0 - exp(-7.0 * delta))


## Which place lies in the ring.
func pin_below() -> int:
	var best: int = NONE
	var least: float = RING * 1.6
	for i: int in pins.size():
		var far: float = (Vector2(pins[i].middle) - _to_middle).length() * size.x / _wide
		if far < least:
			least = far
			best = i
	return best


func land_below() -> Vector2:
	return _to_middle


func closer(way: float, delta: float) -> void:
	_to_wide = clampf(_to_wide * exp(-way * 1.3 * delta), closest, WIDEST)


func _process(delta: float) -> void:
	var share: float = 1.0 - exp(-glide * delta)
	_middle = _middle.lerp(_to_middle, share)
	_wide = lerpf(_wide, _to_wide, share)
	var extent := Vector2(_wide, _wide * size.y / maxf(size.x, 1.0))
	_paint.set_shader_parameter(&"extent", extent)
	_paint.set_shader_parameter(&"corner", _middle + Vector2(-extent.x * eye.x, extent.y * eye.y))
	_paint.set_shader_parameter(&"pixels", get_viewport_rect().size)
	_marks.queue_redraw()


func to_picture(point: Vector2) -> Vector2:
	return Vector2(point.x - _middle.x, _middle.y - point.y) * size.x / _wide + size * eye


func to_swiss(at: Vector2) -> Vector2:
	var off: Vector2 = (at - size * eye) * _wide / size.x
	return _middle + Vector2(off.x, -off.y)


# --- Hand ---------------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		if _pressed_at != Vector2.INF:
			_moved += motion.relative.length()
			var way: Vector2 = motion.relative * _wide / size.x
			_to_middle = (_to_middle - Vector2(way.x, -way.y)).clamp(ROOM.position, ROOM.end)
			_middle = _to_middle if _moved > 6.0 else _middle
			accept_event()
		_hovered = _pin_at(motion.position)
		mouse_default_cursor_shape = CURSOR_POINTING_HAND if _hovered != NONE else CURSOR_ARROW
	elif event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		match button.button_index:
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if button.pressed:
					zoom(0.80 if button.button_index == MOUSE_BUTTON_WHEEL_UP else 1.25, button.position)
			MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT:
				if button.pressed:
					_pressed_at = button.position
					_moved = 0.0
				elif _pressed_at != Vector2.INF:
					_pressed_at = Vector2.INF
					if _moved < 6.0 and button.button_index == MOUSE_BUTTON_LEFT:
						_click(button.position)
		accept_event()


## The land under the hand stays there.
func zoom(factor: float, about: Vector2) -> void:
	var before: float = _to_wide
	_to_wide = clampf(_to_wide * factor, closest, WIDEST)
	var off: Vector2 = (about - size * eye) / size.x * (before - _to_wide)
	_to_middle = (_to_middle + Vector2(off.x, -off.y)).clamp(ROOM.position, ROOM.end)


func _click(at: Vector2) -> void:
	var pin: int = _pin_at(at)
	if pin != NONE:
		pin_chosen.emit(pin)
	else:
		land_chosen.emit(to_swiss(at))


func _pin_at(at: Vector2) -> int:
	var best: int = NONE
	var least: float = PIN_REACH
	for i: int in pins.size():
		var far: float = to_picture(pins[i].middle).distance_to(at)
		if far < least:
			least = far
			best = i
	return best


# --- Pen ----------------------------------------------------------------------------

func _draw_marks() -> void:
	if ring:
		_marks.draw_arc(size * eye, RING, 0.0, TAU, 48, Color(Ink.DARK, 0.5), 5.0, true)
		_marks.draw_arc(size * eye, RING, 0.0, TAU, 48, Ink.GOLD if pin_below() != NONE else Ink.PAPER, 2.0, true)
	var taken: Array[Rect2] = []
	for pin: Dictionary in pins:
		taken.append(Rect2(to_picture(pin.middle) - Vector2(13, 13), Vector2(26, 26)))
	# The chosen name first: it always finds a place.
	var order: Array = range(pins.size())
	order.sort_custom(func(a: int, b: int) -> bool: return a == chosen or (b != chosen and a == _hovered) or (b != chosen and b != _hovered and a < b))
	for i: int in order:
		var bright: bool = i == chosen or i == _hovered
		_name_beside(to_picture(pins[i].middle), pins[i].name, 21 if bright else 18, Ink.PAPER, taken, bright, 18.0)
	if here != Vector2.INF:
		taken.append(Rect2(to_picture(here) - Vector2(17, 17), Vector2(34, 34)))
		_name_beside(to_picture(here), tr("map.you"), 21, Ink.PAPER, taken, true, 24.0)
	taken.append(covered)
	_draw_lakes(taken)
	_draw_towns(taken)
	for i: int in pins.size():
		if i != chosen:
			_draw_pin(to_picture(pins[i].middle), i == _hovered, false)
	if chosen != NONE and chosen < pins.size():
		_draw_pin(to_picture(pins[chosen].middle), true, true)
	if spot != Vector2.INF:
		_draw_pin(to_picture(spot), true, true)
	if here != Vector2.INF:
		_draw_here(to_picture(here))


## Larger than every pin, and a slow ring goes out from it: one finds it at once.
func _draw_here(at: Vector2) -> void:
	var out: float = fposmod(Time.get_ticks_msec() * 0.0005, 1.0)
	_marks.draw_arc(at, 16.0 + 26.0 * out, 0.0, TAU, 48, Color(Ink.MADDER.lightened(0.35), 0.9 * (1.0 - out)), 3.0, true)
	if is_nan(facing):
		_marks.draw_arc(at, 9.0, 0.0, TAU, 32, Color(Ink.DARK, 0.8), 6.0, true)
		_marks.draw_arc(at, 9.0, 0.0, TAU, 32, Ink.MADDER.lightened(0.25), 3.0, true)
		return
	for part: Array in [[1.45, Color(Ink.DARK, 0.75)], [1.22, Ink.PAPER], [0.9, Ink.MADDER.lightened(0.12)]]:
		var arrow := PackedVector2Array()
		for corner: Vector2 in [Vector2(0, -15), Vector2(11, 12), Vector2(0, 6), Vector2(-11, 12)]:
			arrow.append(at + (corner * float(part[0])).rotated(facing))
		_marks.draw_colored_polygon(arrow, part[1])


func _draw_pin(at: Vector2, bright: bool, is_chosen: bool) -> void:
	var beat: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.0035)
	if is_chosen:
		_marks.draw_arc(at, 17.0 + 3.0 * beat, 0.0, TAU, 48, Color(Ink.GOLD, 0.85 - 0.45 * beat), 2.0, true)
	var big: float = 9.0 if bright else 7.0
	_marks.draw_circle(at, big + 3.0, Color(Ink.DARK, 0.75), true, -1.0, true)
	_marks.draw_circle(at, big, Ink.GOLD if is_chosen else Ink.PAPER, true, -1.0, true)
	_marks.draw_circle(at, big * 0.38, Ink.DARK, true, -1.0, true)


func _draw_towns(taken: Array[Rect2]) -> void:
	# As wide as it would be in a picture of the usual size.
	var wide: float = _wide * 1920.0 / maxf(size.x, 1.0)
	if wide > 190000.0 and size.x > 1000.0 or _wide > 60000.0 and size.x <= 1000.0:
		return
	for town: Dictionary in Settlements.valid():
		var large: bool = town.get("town", false)
		var at: Vector2 = to_picture(Settlements.middle_of(town))
		if not get_rect().has_point(at) or not large and wide > 60000.0:
			continue
		# A pin already says it.
		if taken.any(func(box: Rect2) -> bool: return box.has_point(at)):
			continue
		_marks.draw_rect(Rect2(at - Vector2(2.5, 2.5), Vector2(5, 5)), Color(Ink.DARK, 0.8))
		_marks.draw_rect(Rect2(at - Vector2(1.5, 1.5), Vector2(3, 3)), town_color)
		_name_beside(at, town.name, 15 if large else 13, town_color, taken, false, 8.0)


func _draw_lakes(taken: Array[Rect2]) -> void:
	var font: Font = Ink.font(&"light")
	for lake: Dictionary in _lakes():
		var box: Array = lake.box
		if (box[2] - box[0]) / _wide * size.x < 90.0 or not StandingWater.stands(lake):
			continue
		var at: Vector2 = to_picture(Vector2(lake.middle[0], lake.middle[1]))
		var called: String = tr(lake.name)
		var wide: float = font.get_string_size(called, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		var place := Rect2(at - Vector2(wide * 0.5, 10), Vector2(wide, 20))
		if not get_rect().encloses(place) or taken.any(func(other: Rect2) -> bool: return other.intersects(place)):
			continue
		taken.append(place)
		_marks.draw_string(font, at + Vector2(-wide * 0.5, 5), called, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.72, 0.85, 0.88, 0.85))


static var _read_lakes: Array = []


static func _lakes() -> Array:
	if _read_lakes.is_empty():
		_read_lakes = JSON.parse_string(FileAccess.get_file_as_string("res://data/land/lakes.json"))
		# The lakes that only the measured heights know, if one sees them on the map at all.
		_read_lakes += StandingWater.lakes().filter(func(lake: Dictionary) -> bool: return (lake.has("wide") or lake.has("abroad")) and lake.get("name", "") != "")
	return _read_lakes


## Right, left, above or below, wherever nothing else is written yet.
func _name_beside(at: Vector2, text: String, big: int, color: Color, taken: Array[Rect2], always: bool, off: float) -> void:
	var font: Font = Ink.font()
	var wide: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, big)
	var tall: float = font.get_ascent(big)
	var seats: Array[Vector2] = [Vector2(off, tall * 0.38), Vector2(-off - wide.x, tall * 0.38), Vector2(-wide.x * 0.5, -off), Vector2(-wide.x * 0.5, off + tall)]
	for seat: Vector2 in seats:
		var box := Rect2(at + seat - Vector2(0, tall * 0.85), Vector2(wide.x, tall))
		if (always and seat == seats[0]) or not taken.any(func(other: Rect2) -> bool: return other.intersects(box)):
			taken.append(box.grow(3.0))
			_marks.draw_string_outline(font, at + seat, text, HORIZONTAL_ALIGNMENT_LEFT, -1, big, 7, Color(Ink.DARK, 0.55 * color.a))
			_marks.draw_string(font, at + seat, text, HORIZONTAL_ALIGNMENT_LEFT, -1, big, color)
			return
