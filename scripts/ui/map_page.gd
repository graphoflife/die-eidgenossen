class_name MapPage
extends MenuPage
## The map of Switzerland, for four buttons of the menu: everything there is, or
## only walks, missions, landscapes. Left the names, in the middle the land with its pins, right what
## is chosen and the way there.

enum Kind { WALK, MISSIONS, LANDSCAPES, EVERYTHING }

const HEADINGS: Array[String] = ["menu.walk", "menu.missions", "menu.landscapes", "menu.map"]
const NOTHING_YET: Array[String] = ["", "map.no_mission", "map.no_landscape", ""]
const GO: Array[String] = ["menu.go", "menu.begin", "menu.go", "menu.go"]
## Regions so close together are one place in several years, metres.
const SAME_PLACE: float = 600.0
## For places that look alike in every year.
const OPEN_YEARS: Array[int] = [1291, 1478, 1805]
const USUAL_YEAR: int = 1478
## Places that lie nowhere in Switzerland: name, text, place of Journey.SCENES. Always in sight above the others.
const INVENTED: Array[Array] = [["lab.title", "map.lab_text", &"lab"], ["map.valley", "map.valley_text", &"valley"], ["map.dev", "map.dev_text", &"dev"]]
const SEASONS: Array[StringName] = [&"spring", &"summer", &"autumn", &"winter"]
const WEATHERS: Array[StringName] = [&"clear", &"fair", &"overcast", &"rain", &"thunderstorm", &"valley_fog", &"foehn", &"snowfall"]
## The map follows once the choice rests, seconds.
const REST: float = 0.20
## So much land is seen across around the player, metres.
const AROUND: float = 60000.0

## What was chosen last; the next visit begins with it.
static var season: StringName = &"summer"
static var hour: float = 10.0
static var weather: StringName = &"clear"

var kind: Kind
var map: SwissMap
## name, middle (missing = not on the map), versions = [{year, text, go}, ...].
var places: Array[Dictionary] = []
var now: int = -1
var version: int = 0

var _list := VBoxContainer.new()
## One for each of places.
var _lines: Array[MenuChoice] = []
var _panel := VBoxContainer.new()
var _dusk: TextureRect
var _waiting: Label
var _go: MenuChoice
var _also: Label
## Opened while playing: the map begins with the player in the middle, until something is chosen.
var _begins_here: bool = false
var _has_begun: bool = false
var _wish: int = -1
var _wish_in: float = 0.0
var _spot := {}
## The stick moves the map; what lies in its ring is meant.
var _roaming: bool = false
var _below: int = SwissMap.NONE


func _init(what: Kind) -> void:
	super()
	kind = what
	mouse_filter = MOUSE_FILTER_STOP
	hints = [[&"ui_accept", "hint.choose"], [&"map_move", "hint.move_map"], [[&"wider", &"closer"], "hint.zoom"], [&"ui_cancel", "hint.back"]]


func _fill() -> void:
	_waiting = Ink.label("map.waiting", Ink.TEXT, Ink.SOFT, &"light")
	_waiting.set_anchors_and_offsets_preset(PRESET_CENTER)
	add_child(_waiting)
	if kind in [Kind.WALK, Kind.EVERYTHING]:
		places = walks()
	for group: Array in [[Kind.MISSIONS, Cards.MISSIONS], [Kind.LANDSCAPES, Cards.LANDSCAPES]]:
		if kind == group[0]:
			places = cards(Cards.all(group[1]))
		elif kind == Kind.EVERYTHING:
			# What is only planned does not appear here.
			places.append_array(cards(Cards.all(group[1])).filter(func(one: Dictionary) -> bool: return one.versions[0].ready))
	_begins_here = _player_at() != Vector2.INF
	_build_list()
	_build_panel()


func _process(delta: float) -> void:
	if map != null:
		map.covered = map.get_global_transform().affine_inverse() * _panel.get_global_rect() if _panel.modulate.a > 0.0 else Rect2()
	if map == null and LandLoader.is_done():
		SwissLand.warm_up(true)
		if SwissLand.big_now() != null:
			_open_map()
	if map != null and Device.kind == Device.Kind.PAD:
		_roam(delta)
	elif _roaming:
		_stop_roaming()
	if map != null:
		map.closer(Input.get_axis(&"wider", &"closer"), delta)
	if _wish >= 0:
		_wish_in -= delta
		if _wish_in <= 0.0:
			choose(_wish)


# --- Stick --------------------------------------------------------------------------

func _in_panel() -> bool:
	var focus: Control = get_viewport().gui_get_focus_owner()
	return focus != null and _panel.is_ancestor_of(focus)


func uses_stick() -> bool:
	return _roaming


func _roam(delta: float) -> void:
	if _in_panel():
		_stop_roaming()
		return
	var way: Vector2 = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back") \
			+ Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down")
	if way != Vector2.ZERO:
		_roaming = true
		_wish = -1
	if not _roaming:
		return
	map.roam(way.limit_length(1.0), delta)
	var pin: int = map.pin_below()
	if pin != _below and pin != SwissMap.NONE and not places.is_empty():
		_lines[places.find(map.pins[pin])].grab_focus()
		_wish = -1
	_below = pin
	_list.modulate.a = 1.0 if pin != SwissMap.NONE else 0.45
	# What the right side says belongs to another spot.
	if not chosen_place().is_empty():
		_panel.modulate.a = 1.0 if pin != SwissMap.NONE and places.find(map.pins[pin]) == now else 0.3


func _stop_roaming() -> void:
	_roaming = false
	_below = SwissMap.NONE
	if not chosen_place().is_empty():
		_panel.modulate.a = 1.0
	_list.modulate.a = 1.0
	map.ring = false


func _input(event: InputEvent) -> void:
	if map == null or _in_panel():
		return
	if event is InputEventJoypadMotion and (event as InputEventJoypadMotion).axis <= JOY_AXIS_RIGHT_Y:
		# The stick belongs to the map, the cross to the names.
		Device.hear(event)
		get_viewport().set_input_as_handled()
	elif _roaming and event is InputEventJoypadButton and event.is_pressed():
		if event.is_action(&"ui_accept"):
			if _below == SwissMap.NONE:
				get_viewport().set_input_as_handled()
				_choose_land(map.land_below())
		elif event.is_action(&"ui_up") or event.is_action(&"ui_down"):
			_stop_roaming()


# --- What there is ------------------------------------------------------------------

## Every modelled place once, with its years.
static func walks() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for region: Dictionary in Regions.all():
		var home: Dictionary = {}
		for place: Dictionary in found:
			if (place.middle as Vector2).distance_to(region.middle) < SAME_PLACE:
				home = place
		if home.is_empty():
			home = {name = Words.of(region, "name"), middle = region.middle, versions = []}
			found.append(home)
		if Words.of(region, "name").length() < (home.name as String).length():
			home.name = Words.of(region, "name")
		for year: int in years_of(region):
			(home.versions as Array).append({year = year, text = _in_one_line(region), region = region.id, ready = true})
	for place: Dictionary in found:
		(place.versions as Array).sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.year < b.year)
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.name.naturalnocasecmp_to(b.name) < 0)
	for one: Array in INVENTED:
		found.append({name = one[0], versions = [{year = USUAL_YEAR, text = one[1], region = "", scene = one[2], ready = true}]})
	return found


## The year in the name of the region if it has one, else some that are allowed.
static func years_of(region: Dictionary) -> Array[int]:
	var tail: String = (region.id as String).get_slice("_", (region.id as String).get_slice_count("_") - 1)
	if tail.is_valid_int():
		return [int(tail)]
	var fitting: Array[int] = OPEN_YEARS.filter(func(year: int) -> bool: return year >= int(region.get("from", -10000)) and year <= int(region.get("to", 10000)))
	return fitting if not fitting.is_empty() else [int(region.get("from", region.get("to", USUAL_YEAR)))] as Array[int]


static func cards(all: Array[Dictionary]) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for card: Dictionary in all:
		var place: Dictionary = {name = Words.of(card, "name"), card = card,
			versions = [{year = int(card.year), text = Words.of(card, "text"), ready = int(card.get("status", 0)) > 0}]}
		# The practice ground lies nowhere in Switzerland.
		if card.has("middle"):
			place.middle = card.middle
		found.append(place)
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.name.naturalnocasecmp_to(b.name) < 0)
	return found


static func _in_one_line(region: Dictionary) -> String:
	var text: String = Words.of(region, "text" if region.has("text") else "words").replace("\n", " ").strip_edges()
	return text if text == "" or text.right(1) in [".", "!", "?"] else text + "."


# --- Building -----------------------------------------------------------------------

func _open_map() -> void:
	_waiting.queue_free()
	map = SwissMap.new()
	for place: Dictionary in places:
		if place.has("middle"):
			map.pins.append(place)
	_show_player()
	add_child(map)
	move_child(map, 0)
	var dusk: TextureRect = Ink.dusk_from_left(0.46, 0.90)
	add_child(dusk)
	move_child(dusk, 1)
	map.pin_chosen.connect(func(pin: int) -> void:
		choose(places.find(map.pins[pin]))
		_go.grab_focus())
	map.land_chosen.connect(_choose_land)
	map.modulate.a = 0.0
	create_tween().tween_property(map, ^"modulate:a", 1.0, 0.5)
	if _begins_here and now < 0:
		map.begin_at(map.here, AROUND)
	else:
		map.show_all()


## INF = nowhere on this map.
func _player_at() -> Vector2:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	var shape := TerrainShape.shared() as TrueShape if player != null else null
	return shape.to_swiss(player.global_position.x, player.global_position.z) if shape != null else Vector2.INF


## Where one stands or flies just now; not from the title, nor from a place that lies nowhere in Switzerland.
func _show_player() -> void:
	map.here = _player_at()
	if map.here == Vector2.INF:
		return
	var player := get_tree().get_first_node_in_group(&"player") as Player
	var ahead: Vector3 = -(player.get_node(^"Body") as Node3D).global_basis.z
	map.facing = atan2(ahead.x, -ahead.z)
	if player.other_way is Driving:
		# Heading turns to the left from north.
		map.facing = -(player.other_way as Driving).what.heading()


func _build_list() -> void:
	column.offset_top = 96.0
	heading(HEADINGS[kind])
	if places.is_empty():
		text_block(NOTHING_YET[kind], Ink.TEXT, Ink.PAPER)
		space(24.0)
		choice("menu.back", done.emit)
		return
	var invented := VBoxContainer.new()
	invented.add_theme_constant_override(&"separation", 0)
	if places.any(_is_invented):
		column.add_child(Ink.label("map.invented", Ink.SMALL, Ink.GOLD))
		column.add_child(invented)
		space(14.0)
		column.add_child(Ink.label("map.switzerland", Ink.SMALL, Ink.GOLD))
	var scroll := ScrollContainer.new()
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.focus_mode = FOCUS_NONE
	column.add_child(scroll)
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	_list.add_theme_constant_override(&"separation", 0)
	scroll.add_child(_list)
	for i: int in places.size():
		var years: Array = (places[i].versions as Array).map(func(one: Dictionary) -> String: return str(one.year))
		var line := MenuChoice.new(places[i].name, 23, ", ".join(years) if places[i].has("middle") else "")
		line.focus_entered.connect(func() -> void:
			# The mouse chooses with a click, or its way to the button on the right changes the goal.
			if line.is_passed_over:
				return
			# The first name is only where the keys begin, nobody has chosen it.
			if _begins_here and now < 0 and line == last_focus and not _has_begun:
				_has_begun = true
				return
			_wish = i
			_wish_in = REST)
		line.pressed.connect(func() -> void:
			choose(i)
			_go.grab_focus())
		_lines.append(line)
		(invented if _is_invented(places[i]) else _list).add_child(line)
	# One begins on the map, the invented places are just above.
	last_focus = _nearest_line() if _begins_here else _list.get_child(0)
	if kind == Kind.WALK:
		_also = text_block("map.anywhere", Ink.SMALL, Ink.FADED)
		Device.changed.connect(_say_also)
		_say_also(Device.kind)


## The place closest to the player.
func _nearest_line() -> Control:
	var here: Vector2 = _player_at()
	var best: Control = _list.get_child(0)
	var least: float = INF
	for i: int in places.size():
		if places[i].has("middle") and (places[i].middle as Vector2).distance_to(here) < least:
			least = (places[i].middle as Vector2).distance_to(here)
			best = _lines[i]
	return best


static func _is_invented(place: Dictionary) -> bool:
	return place.versions[0].has("scene")


func _say_also(device: Device.Kind) -> void:
	_also.text = "map.anywhere_pad" if device == Device.Kind.PAD else "map.anywhere"


func _build_panel() -> void:
	_dusk = Ink.dusk_from_left(0.42, 0.88)
	_dusk.flip_h = true
	_dusk.anchor_left = 0.58
	_dusk.anchor_right = 1.0
	_dusk.modulate.a = 0.0
	add_child(_dusk)
	_panel.set_anchors_preset(PRESET_RIGHT_WIDE)
	_panel.offset_left = -LEFT + 36.0 - WIDE
	_panel.offset_right = -LEFT + 36.0
	_panel.offset_top = 96.0
	_panel.offset_bottom = -120.0
	_panel.alignment = BoxContainer.ALIGNMENT_CENTER
	_panel.mouse_filter = MOUSE_FILTER_IGNORE
	_panel.modulate.a = 0.0
	add_child(_panel)
	var credit: Label = Ink.over_picture(Ink.label(LandCredit.TEXT, Ink.SMALL, Ink.SOFT))
	credit.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT)
	credit.grow_horizontal = GROW_DIRECTION_BEGIN
	credit.grow_vertical = GROW_DIRECTION_BEGIN
	credit.offset_right = -LEFT + 36.0
	credit.offset_bottom = -56.0
	add_child(credit)


# --- Choosing -----------------------------------------------------------------------

func choose(index: int) -> void:
	_wish = -1
	_spot = {}
	if index == now and _go != null:
		return
	now = index
	_mark()
	version = 0
	var years: Array = places[now].versions
	for i: int in years.size():
		if years[i].year == USUAL_YEAR:
			version = i
	if map != null:
		var pin: int = map.pins.find(places[now])
		map.choose(pin)
		if pin == SwissMap.NONE:
			map.show_all(false)
	_write_panel()


## The chosen name stays gold.
func _mark() -> void:
	for i: int in _lines.size():
		_lines[i].chosen = i == now


## Any spot of the land, where nobody has modelled anything.
func _choose_land(point: Vector2) -> void:
	if kind != Kind.WALK or not Rect2(SwissLand.MIDDLE_CORNER - Vector2(0, 102000), Vector2(102000, 102000)).grow(-3000.0).has_point(point):
		return
	_wish = -1
	now = -1
	_mark()
	version = 0
	map.choose(SwissMap.NONE)
	map.spot = point
	_spot = {name = "map.open_land", middle = point, versions = OPEN_YEARS.map(func(year: int) -> Dictionary: return {year = year, ready = true,
		text = tr("map.open_text") % roundi(SwissLand.shared().height_at(point.x, point.y))})}
	version = OPEN_YEARS.find(USUAL_YEAR)
	_write_panel()
	_go.grab_focus()


func chosen_place() -> Dictionary:
	return _spot if not _spot.is_empty() else (places[now] if now >= 0 else {})


func _write_panel() -> void:
	for old: Node in _panel.get_children():
		_panel.remove_child(old)
		old.queue_free()
	var place: Dictionary = chosen_place()
	var versions: Array = place.versions
	var title: Label = Ink.label(place.name, 34, Ink.PAPER, &"light")
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.custom_minimum_size.x = WIDE
	_panel.add_child(title)
	var about: Label = Ink.label(_facts(place), Ink.TEXT, Ink.GOLD)
	_panel.add_child(about)
	var text: Label = Ink.label(versions[version].text, 20, Ink.SOFT)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size = Vector2(WIDE, 0)
	text.add_theme_constant_override(&"line_spacing", 6)
	_gap(10.0)
	_panel.add_child(text)
	_gap(18.0)
	if not place.has("card"):
		if versions.size() > 1:
			var years: Array = versions.map(func(one: Dictionary) -> int: return one.year)
			_row(MenuValue.words_of("map.year", years, range(years.size()), version), func(index: int) -> void:
				version = index
				text.text = versions[index].text
				about.text = _facts(place))
		if not versions[0].has("scene"):
			_row(MenuValue.words_of("map.season", SEASONS.map(func(id: StringName) -> String: return "season." + id), SEASONS, season), func(id: StringName) -> void: season = id)
			_row(MenuValue.number("map.hour", 0.0, 23.5, 0.5, hour, func(v: float) -> String: return "%d:%02d" % [int(v), roundi(fmod(v, 1.0) * 60.0)]), func(v: float) -> void: hour = v)
			_row(MenuValue.words_of("map.weather", WEATHERS.map(func(id: StringName) -> String: return "weather." + id), WEATHERS, weather), func(id: StringName) -> void: weather = id)
	_gap(16.0)
	_go = MenuChoice.new(GO[kind] if versions[version].ready else "menu.not_ready", 34)
	_go.disabled = not versions[version].ready
	_go.pressed.connect(go)
	_panel.add_child(_go)
	for sheet: Control in [_panel, _dusk]:
		create_tween().tween_property(sheet, ^"modulate:a", 1.0, 0.25)


## Year, season and length in one line.
func _facts(place: Dictionary) -> String:
	if not place.has("card"):
		return str(place.versions[version].year) if place.has("middle") else tr("map.not_real" if _is_invented(place) else "map.any_time")
	var card: Dictionary = place.card
	var parts: PackedStringArray = [str(int(card.year)), tr("season." + card.season)]
	if card.has("kind"):
		parts.insert(0, tr("kind." + card.kind))
	if card.has("minutes"):
		parts.append(tr("map.minutes") % int(card.minutes))
	return "   ·   ".join(parts)


func _gap(tall: float) -> void:
	var gap := Control.new()
	gap.custom_minimum_size.y = tall
	gap.mouse_filter = MOUSE_FILTER_IGNORE
	_panel.add_child(gap)


func _row(row: MenuValue, on_moved: Callable) -> void:
	row.moved.connect(on_moved)
	_panel.add_child(row)


## From the right side one comes back to the names first.
func goes_back() -> bool:
	if not _in_panel():
		return false
	_lines[maxi(now, 0)].grab_focus()
	if not _spot.is_empty() and Device.kind == Device.Kind.PAD:
		_wish = -1
		_roaming = true
	return true


func go() -> void:
	var place: Dictionary = chosen_place()
	if place.is_empty() or not place.versions[version].ready or Journey.is_busy() or not LandLoader.is_done():
		return
	# In the middle of a game: first let it run again, then leave.
	if Pause.menu != null:
		Pause.close()
	if place.has("card"):
		Journey.play(place.card)
		return
	var one: Dictionary = place.versions[version]
	if one.has("scene"):
		Journey.travel(one.scene)
		return
	var where: Dictionary = {name = place.name, middle = place.middle, year = one.year, season = season, hour = hour, weather = weather}
	if one.has("region"):
		where.region = one.region
	Journey.walk(where)
