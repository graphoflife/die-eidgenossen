class_name FlightSigns
extends Control
## Names of towns and villages over the land during a journey. Only what stood in
## the year. Where two would overlap, the more important one stays.

## So many at once.
const MOST: int = 9
const FADE: float = 0.45           ## seconds
const NEAR_WAY: float = 5000.0     ## villages further from the way stay nameless, metres
const TOWN_REACH: float = 45000.0

## [point on the land, label, importance]
var _signs: Array[Array] = []
## Where names stand now, on the screen.
var taken: Array[Rect2] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	# The heights of the land: this credit must stay visible.
	var credit: Label = Ink.over_picture(Ink.label("©swisstopo", Ink.SMALL, Ink.SOFT))
	credit.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 22)
	add_child(credit)


## line in Swiss coordinates.
func set_up(land: SwissLand, line: PackedVector2Array, zero: Vector2) -> void:
	for one: Array in _signs:
		(one[1] as Label).queue_free()
	_signs.clear()
	for place: Dictionary in Settlements.valid():
		var at: Vector2 = Settlements.middle_of(place)
		var away: float = INF
		for i: int in range(0, line.size(), 5):
			away = minf(away, at.distance_to(line[i]))
		var is_town: bool = place.get("town", false)
		if away > (TOWN_REACH if is_town else NEAR_WAY):
			continue
		var ends: bool = at.distance_to(line[0]) < 2500.0 or at.distance_to(line[-1]) < 2500.0
		var label: Label = Ink.over_picture(Ink.label(place.name, 42 if ends else 34 if is_town else 31, Color(1.0, 0.97, 0.89)))
		label.add_theme_color_override(&"font_shadow_color", Color(Ink.DARK, 0.95))
		label.add_theme_constant_override(&"shadow_outline_size", 16)
		label.modulate.a = 0.0
		add_child(label)
		var worth: float = (1.0e6 if ends else 0.0) + (1.0e5 if is_town else 0.0) - away * 0.5 + Settlements.houses_now(place) * 10.0
		_signs.append([Vector3(at.x - zero.x, land.height_at(at.x, at.y) - TrueShape.SEA_LEVEL_OF_ZERO, zero.y - at.y), label, worth])
	_signs.sort_custom(func(a: Array, b: Array) -> bool: return a[2] > b[2])


func shift(by: Vector3) -> void:
	for one: Array in _signs:
		one[0] += by


## strength 0-1 for all of them.
func follow(camera: Camera3D, strength: float, delta: float) -> void:
	visible = strength > 0.001
	modulate.a = strength
	if not visible:
		return
	var view: Rect2 = get_viewport_rect().grow(-24.0)
	taken.clear()
	for one: Array in _signs:
		var label: Label = one[1]
		var shown: bool = not camera.is_position_behind(one[0])
		if shown:
			var spot: Vector2 = camera.unproject_position(one[0])
			var box := Rect2(spot + Vector2(-label.size.x * 0.5, -label.size.y - 8.0), label.size)
			label.position = box.position.round()
			shown = view.encloses(box) and taken.size() < MOST
			for other: Rect2 in taken:
				shown = shown and not other.intersects(box)
			if shown:
				taken.append(box.grow(16.0))
		label.modulate.a = move_toward(label.modulate.a, 1.0 if shown else 0.0, delta / FADE)
