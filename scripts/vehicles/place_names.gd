class_name PlaceNames
extends CanvasLayer
## Names of towns, mountains, lakes and rivers over the land below, for whoever flies. The button "names" turns
## them on and off, the button "peaks" those of all mountains, and it stays so. Never on top of each other, and not for what lies behind a mountain.

@export var most: int = 42
## So many more with all mountains.
@export var more_peaks: int = 60
@export var choices_per_second: float = 4.0
## With the button for the mountains their names stand in so many rows above each other.
@export var floors: int = 6
## Milliseconds of each picture for choosing.
@export var budget_ms: float = 0.6
## A name comes and goes in so many seconds.
@export var fades: float = 0.35
## Lower over the ground than this there are none, metres; from the second number on all.
@export var from_height := Vector2(25.0, 70.0)
## Low down one sees less far: share of the reach there, and the height with the full reach.
@export var low_share: float = 0.45
@export var full_reach_from: float = 1500.0
## Pixels between two names.
@export var gap := Vector2(16.0, 9.0)
## A name that is shown keeps its place against others: its distance counts so much.
@export var stays: float = 0.7
## A name stands so high over the houses, pixels, with a thin line down to them.
@export var stem: float = 26.0
## Ground hides a name if it reaches so far over the line of sight, metres.
@export var hides_from: float = 30.0

const SIZES: Array[int] = [30, 26, 23, 20, 17, 15]
const COLORS: Dictionary[LandNames.Kind, Color] = {
	LandNames.Kind.TOWN: Ink.PAPER, LandNames.Kind.PEAK: Color(0.98, 0.86, 0.66), LandNames.Kind.PASS: Color(0.90, 0.80, 0.64),
	LandNames.Kind.RIVER: Color(0.70, 0.88, 0.96), LandNames.Kind.LAKE: Color(0.70, 0.88, 0.96), LandNames.Kind.HOUSE: Ink.SOFT}
const LOOKS: int = 24            ## points on the line of sight
const HIGHER: float = 25.0       ## the line ends so high over a place, metres

## The way-finding game keeps still about names until one asks for them, and its net brings them along.
static var is_quiet: bool = false
static var is_forced: bool = false
## The net lies over the land: its knots have names of their own.
static var has_net: bool = false
## In its hard game no button brings them.
static var is_locked: bool = false
## The knots of that net get their room before all others.
const KNOTS_FIRST: float = 0.25

var _sheet := Control.new()
## Name -> how much of it is seen, 0-1. Those not in _wanted fade away.
var _shown: Dictionary[LandNames.Name, float] = {}
var _wanted: Dictionary[LandNames.Name, float] = {}
var _wait: float = 0.0
## The choice being made: names still to measure; [importance, name, spot, place in the picture] still to seat;
## rooms taken; names seated.
var _is_choosing: bool = false
var _open: Array[LandNames.Name] = []
var _lists: Array[int] = []
var _order: Array[Array] = []
## Importance and number in _order, the best first; so many of them have been looked at.
var _queue := PackedVector2Array()
var _served: int = 0
var _taken: Array[Rect2] = []
var _next: Dictionary[LandNames.Name, float] = {}
## Pixels a mountain's name stands higher than usual, to find room above the others; it glides there.
var _raised: Dictionary[LandNames.Name, float] = {}
var _of: TrueShape
var _from := Vector3.ZERO
var _here := Vector2.ZERO
var _share: float = 0.0
## What to say as soon as the names are known, "" = nothing.
var _tells: String = ""


func _ready() -> void:
	# Below the words and the small map.
	layer = 0
	_sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.draw.connect(_draw_names)
	add_child(_sheet)
	LandNames.warm_up()


func _unhandled_input(event: InputEvent) -> void:
	if is_locked:
		if (event.is_action_pressed(&"names") or event.is_action_pressed(&"peaks")) and Pause.can_open():
			Prompt.tell("ways.not_in_hard", 1.5)
		return
	if event.is_action_pressed(&"names") and Pause.can_open():
		# Over the net the button hides them as well.
		Options.keep(&"place_names", not (is_forced or Options.place_names and not is_quiet))
		is_quiet = false
		is_forced = false
		_tells = "Names on" if Options.place_names else "Names off"
		_wait = 0.0
	elif event.is_action_pressed(&"peaks") and Pause.can_open():
		Options.keep(&"peak_names", is_quiet or not Options.peak_names)
		is_quiet = false
		_tells = "All mountains" if Options.peak_names else "No longer all mountains"
		_wait = 0.0


## What is written right now, for tests: name -> middle of the writing.
func written() -> Dictionary[String, Vector2]:
	var found: Dictionary[String, Vector2] = {}
	var eye: Camera3D = get_viewport().get_camera_3d()
	var shape := TerrainShape.shared() as TrueShape
	if eye != null and shape != null:
		for one: LandNames.Name in _wanted:
			found[one.text] = _box(one, eye.unproject_position(_spot(one, shape, eye.global_position)), _wanted[one]).get_center()
	return found


func _process(delta: float) -> void:
	var eye: Camera3D = get_viewport().get_camera_3d()
	var shape := TerrainShape.shared() as TrueShape
	_wait -= delta
	if eye == null or shape == null:
		_wanted.clear()
		_is_choosing = false
	elif _is_choosing and is_same(shape, _of):
		_go_on(eye, shape)
	elif _wait <= 0.0 or _is_choosing:
		# Zero may have moved: then what was measured is worth nothing.
		_of = shape
		_begin(eye, shape)
	if _wait <= 0.0:
		_wait = 1.0 / choices_per_second
		if _tells != "" and (shape == null or LandNames.is_read()):
			Prompt.tell("No names here" if shape == null else _tells, 1.2)
			_tells = ""
	for one: LandNames.Name in _wanted:
		if not _shown.has(one):
			_shown[one] = 0.0
			_raised[one] = _wanted[one]
		_raised[one] = lerpf(_raised[one], _wanted[one], 1.0 - exp(-7.0 * delta))
	for one: LandNames.Name in _shown.keys():
		_shown[one] = move_toward(_shown[one], 1.0 if _wanted.has(one) else 0.0, delta / fades)
		if _shown[one] <= 0.0 and not _wanted.has(one):
			_shown.erase(one)
			_raised.erase(one)
	_sheet.visible = not _shown.is_empty()
	if _sheet.visible:
		_sheet.queue_redraw()


## Where the name points to, in the world as it is drawn: far away it sinks behind the round earth.
func _spot(one: LandNames.Name, shape: TrueShape, eye: Vector3) -> Vector3:
	var flat: Vector2 = shape.from_swiss(one.at)
	return Vector3(flat.x, one.height - TrueShape.SEA_LEVEL_OF_ZERO - flat.distance_squared_to(Vector2(eye.x, eye.z)) * TrueShape.DROP, flat.y)


## Begins a new choice. It is worked off in small pieces, or the picture would jerk each time.
func _begin(eye: Camera3D, shape: TrueShape) -> void:
	_open.clear()
	_lists.clear()
	_order.clear()
	_queue.clear()
	_served = 0
	_next.clear()
	_is_choosing = true
	_from = eye.global_position
	_here = shape.to_swiss(_from.x, _from.z)
	var over: float = _from.y - (shape.land.height_at(_here.x, _here.y) - TrueShape.SEA_LEVEL_OF_ZERO)
	_share = lerpf(low_share, 1.0, smoothstep(0.0, full_reach_from, over)) * smoothstep(from_height.x, from_height.y, over)
	_taken = _kept_free(_sheet.size)
	var towns: bool = is_forced or Options.place_names and not is_quiet
	var peaks: bool = Options.peak_names and (is_forced or not is_quiet)
	if _share > 0.0 and (towns or peaks):
		_lists = LandNames.lists(peaks, towns)
	if has_net and towns and _share > 0.0:
		_open = FlightNet.names.filter(func(one: LandNames.Name) -> bool: return one.at.distance_to(_here) < LandNames.REACH[one.rank] * _share)


## First where each name lies in the picture, then the nearest and most important ones get their room.
func _go_on(eye: Camera3D, shape: TrueShape) -> void:
	var until: int = Time.get_ticks_usec() + int(budget_ms * 1000.0)
	while not _open.is_empty() or not _lists.is_empty():
		if _open.is_empty():
			_open = LandNames.near(_lists.pop_back(), _here, _share, Options.peak_names)
		else:
			_measure(_open.pop_back(), eye, shape)
		if _open.is_empty() and _lists.is_empty():
			_queue.clear()
			for i: int in _order.size():
				_queue.append(Vector2(_order[i][0], i))
			_queue.sort()
			_served = 0
		if Time.get_ticks_usec() > until:
			return
	while _served < _queue.size() and _next.size() < most + (more_peaks if Options.peak_names else 0):
		_seat(_order[int(_queue[_served].y)], shape)
		_served += 1
		if Time.get_ticks_usec() > until:
			return
	_wanted = _next.duplicate()
	_is_choosing = false


func _measure(one: LandNames.Name, eye: Camera3D, shape: TrueShape) -> void:
	var is_knot: bool = has_net and FlightNet.is_knot.has(one)
	if has_net and not is_knot and FlightNet.spots.has(one.at):
		return
	var spot: Vector3 = _spot(one, shape, _from)
	if eye.is_position_behind(spot):
		return
	var at: Vector2 = eye.unproject_position(spot)
	if Rect2(Vector2.ZERO, _sheet.size).has_point(at):
		_order.append([one.at.distance_to(_here) / (_reach(one) * _share) * (stays if _shown.has(one) else 1.0) * (KNOTS_FIRST if is_knot else 1.0), one, spot, at])


func _seat(entry: Array, shape: TrueShape) -> void:
	var one: LandNames.Name = entry[1]
	var box: Rect2 = _box(one, entry[3], 0.0)
	if box.position.x < 8.0 or box.end.x > _sheet.size.x - 8.0:
		return
	var rows: int = floors if Options.peak_names and one.kind == LandNames.Kind.PEAK else 1
	for row: int in rows:
		var higher: float = row * (box.size.y + gap.y)
		var there := Rect2(box.position - Vector2(0, higher), box.size)
		if there.position.y < 8.0:
			return
		if _taken.any(func(other: Rect2) -> bool: return other.intersects(there)):
			continue
		if not _is_hidden(_from, entry[2], shape):
			_taken.append(there.grow_individual(gap.x, gap.y, gap.x, gap.y))
			_next[one] = higher
		return


func _reach(one: LandNames.Name) -> float:
	# All of them are read from equally far, but the high ones get their room first.
	return LandNames.ALL_PEAKS * (1.3 - 0.15 * one.rank) if Options.peak_names and one.kind == LandNames.Kind.PEAK else LandNames.REACH[one.rank]


## The small map with the speed below on the right, the hints below in the middle.
func _kept_free(view: Vector2) -> Array[Rect2]:
	return [Rect2(view - Vector2(330, 420), Vector2(330, 420)), Rect2(view.x * 0.5 - 420.0, view.y - 100.0, 840.0, 100.0)]


func _is_hidden(from: Vector3, to: Vector3, shape: TrueShape) -> bool:
	var goal: Vector3 = to + Vector3.UP * HIGHER
	for i: int in range(1, LOOKS):
		var at: Vector3 = from.lerp(goal, i / float(LOOKS))
		var swiss: Vector2 = shape.to_swiss(at.x, at.z)
		var sinks: float = Vector2(at.x - from.x, at.z - from.z).length_squared() * TrueShape.DROP
		if shape.land.height_at(swiss.x, swiss.y) - TrueShape.SEA_LEVEL_OF_ZERO - sinks > at.y + hides_from:
			return true
	return false


func _letters(one: LandNames.Name) -> int:
	return roundi(SIZES[one.rank] * Options.text_scale())


## Mountains and houses have their name above them, water and passes on the spot.
func _lift(one: LandNames.Name) -> float:
	match one.kind:
		LandNames.Kind.TOWN: return stem
		LandNames.Kind.PEAK, LandNames.Kind.HOUSE: return stem * 0.55
	return 0.0


func _box(one: LandNames.Name, at: Vector2, raised: float) -> Rect2:
	var big: int = _letters(one)
	var wide: float = Ink.font().get_string_size(one.text, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x
	var foot: float = at.y - _lift(one) - raised
	return Rect2(at.x - wide * 0.5, foot - big, wide, big * 1.15)


func _draw_names() -> void:
	var eye: Camera3D = get_viewport().get_camera_3d()
	var shape := TerrainShape.shared() as TrueShape
	if eye == null or shape == null:
		return
	var font: Font = Ink.font()
	for one: LandNames.Name in _shown:
		var spot: Vector3 = _spot(one, shape, eye.global_position)
		if eye.is_position_behind(spot):
			continue
		var at: Vector2 = eye.unproject_position(spot)
		var seen: float = smoothstep(0.0, 1.0, _shown[one])
		var color := Color(COLORS[one.kind], seen)
		var dark := Color(Ink.DARK, 0.6 * seen)
		var raised: float = _raised.get(one, 0.0)
		var box: Rect2 = _box(one, at, raised)
		var big: int = _letters(one)
		if one.kind == LandNames.Kind.TOWN:
			_sheet.draw_line(at, Vector2(at.x, box.end.y + 1.0), dark, 4.0, true)
			_sheet.draw_line(at, Vector2(at.x, box.end.y + 1.0), Color(color, seen * 0.8), 1.5, true)
			_sheet.draw_circle(at, 4.5, dark, true, -1.0, true)
			_sheet.draw_circle(at, 2.8, color, true, -1.0, true)
		elif one.kind == LandNames.Kind.PEAK:
			if raised > 4.0:
				_sheet.draw_line(at, Vector2(at.x, box.end.y + 1.0), dark, 3.0, true)
				_sheet.draw_line(at, Vector2(at.x, box.end.y + 1.0), Color(color, seen * 0.6), 1.0, true)
			_sheet.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -9), at + Vector2(6.5, 2), at + Vector2(-6.5, 2)]), dark)
			_sheet.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -6.5), at + Vector2(4.5, 1), at + Vector2(-4.5, 1)]), color)
		var foot := Vector2(box.position.x, box.position.y + big * 0.95)
		_sheet.draw_string_outline(font, foot, one.text, HORIZONTAL_ALIGNMENT_LEFT, -1, big, 7, dark)
		_sheet.draw_string(font, foot, one.text, HORIZONTAL_ALIGNMENT_LEFT, -1, big, color)
