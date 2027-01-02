class_name DebugPanel
extends CanvasLayer
## F1: one column on the left. On top the map of Switzerland: wheel = zoom at the
## pointer, drag = move, click = travel there. Below it sliders for time, every
## weather state and wind, plus live values; the wheel scrolls them.
## With a controller (map button held) the cross goes through the lines, left and right move a
## slider, A presses, B closes; the map above moves with the stick, the shoulders zoom it and X
## travels to its middle. The body stands still meanwhile: its buttons are the same ones.

const PANEL_WIDTH: float = 400.0
const MAP_HEIGHT: float = 300.0
const EDGE: float = 16.0
## One push of the cross moves a slider by so much of its length; held, it goes on after the first time.
const PUSH: float = 0.04
const PUSH_AGAIN := Vector2(0.4, 0.07)
## While it is open the mouse belongs to it and not to the camera or the hands.
static var is_open: bool = false
## Years that can be chosen: the oath of legend, before the chapel bridge, the story, a year nobody has
## modelled, round the rockslide of Goldau, the promenade of Lucerne, the fire of the bridge.
const YEARS: Array[StringName] = [&"1291", &"1355", &"1478", &"1700", &"1805", &"1807", &"1950", &"1993"]

var _info: Label
var _panel: PanelContainer
var _rows: VBoxContainer
var _column := VBoxContainer.new()
var _map: SwissMap
var _regions: Array[Dictionary] = []
var _under := Label.new()
## Slider -> function that returns the live value.
var _live: Dictionary = {}
## Buttons that show a choice, each with the question whether it is the chosen one.
var _choices: Dictionary = {}
var _by_pad: bool = false
var _push_in: float = 0.0
## Who was stopped while the controller works here.
var _still: Array[Node] = []


func _ready() -> void:
	_build_panel()
	_panel.visible = false
	Device.changed.connect(func(_kind: Device.Kind) -> void:
		if _panel.visible:
			_give_to_pad(Device.kind == Device.Kind.PAD))


## Before the lines of the panel: a slider itself would creep by hundredths.
func _input(event: InputEvent) -> void:
	if not _by_pad or not event is InputEventJoypadButton and not event is InputEventJoypadMotion:
		return
	var is_stick: bool = event is InputEventJoypadMotion
	var aside: bool = event.is_action(&"ui_left") or event.is_action(&"ui_right")
	if is_stick or aside and get_viewport().gui_get_focus_owner() is HSlider:
		Device.hear(event)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_open(false)
	elif event.is_action_pressed(&"interact"):
		get_viewport().set_input_as_handled()
		var pin: int = _map.pin_below()
		await _open(false)
		if pin != SwissMap.NONE:
			_map.pin_chosen.emit(pin)
		else:
			_map.land_chosen.emit(_map.land_below())


func _unhandled_input(event: InputEvent) -> void:
	if _by_pad and event is InputEventJoypadButton:
		return
	if event.is_action_pressed(&"fly") and (Landscape.running() == null or Device.kind == Device.Kind.KEYS):
		var player := get_tree().get_first_node_in_group(&"player") as Player
		# On the cross it lies beside the hint and the names: no slip of the thumb throws one out of an aircraft.
		if player != null and not (Device.kind == Device.Kind.PAD and player.other_way is Piloting):
			Flying.toggle(player)
	if event.is_action_pressed(&"debug_panel"):
		_open(not _panel.visible)


func _open(on: bool) -> void:
	_panel.visible = on
	is_open = on
	_show_map()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED
	await _give_to_pad(on and Device.kind == Device.Kind.PAD)


func _exit_tree() -> void:
	is_open = false


# --- Controller ---------------------------------------------------------------------

func _give_to_pad(on: bool) -> void:
	if on == _by_pad:
		return
	_by_pad = on
	var lines: Array[Node] = _rows.find_children("*", "BaseButton", true, false) + _rows.find_children("*", "HSlider", true, false)
	for line: Control in lines:
		line.focus_mode = Control.FOCUS_ALL if on else Control.FOCUS_NONE
	(_rows.get_parent() as ScrollContainer).follow_focus = on
	_map.ring = on
	if on:
		(_rows.find_children("*", "BaseButton", true, false)[0] as Control).grab_focus()
		var player := get_tree().get_first_node_in_group(&"player") as Player
		_still.clear()
		if player != null:
			_still.append(player)
		if player != null and player.other_way is Driving:
			_still.append((player.other_way as Driving).what)
		for one: Node in _still:
			one.process_mode = Node.PROCESS_MODE_DISABLED
		return
	# The button that closes it must not make him roll as well.
	var let_go: Array[Node] = _still
	_still = []
	await get_tree().physics_frame
	await get_tree().physics_frame
	for one: Node in let_go:
		if is_instance_valid(one):
			one.process_mode = Node.PROCESS_MODE_INHERIT


func _work_with_pad(delta: float) -> void:
	_map.roam(Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back").limit_length(1.0), delta)
	_map.closer(Input.get_axis(&"wider", &"closer"), delta)
	var slider := get_viewport().gui_get_focus_owner() as HSlider
	var way: float = (1.0 if Input.is_action_pressed(&"ui_right") else 0.0) - (1.0 if Input.is_action_pressed(&"ui_left") else 0.0)
	# The stick moves the map and no slider.
	if slider == null or way == 0.0 or Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back") != Vector2.ZERO:
		_push_in = 0.0
		return
	_push_in -= delta
	if _push_in <= 0.0:
		_push_in = PUSH_AGAIN.x if Input.is_action_just_pressed(&"ui_right") or Input.is_action_just_pressed(&"ui_left") else PUSH_AGAIN.y
		slider.value += way * (slider.max_value - slider.min_value) * PUSH


func _process(delta: float) -> void:
	if not _panel.visible:
		return
	if _by_pad:
		_work_with_pad(delta)
	_show_land_below()
	for button: Button in _choices:
		button.set_pressed_no_signal((_choices[button] as Callable).call())
	for slider: HSlider in _live:
		slider.set_value_no_signal((_live[slider] as Callable).call())
	var camera: Camera3D = get_viewport().get_camera_3d()
	var height: float = camera.global_position.y if camera != null else 0.0
	_info.text = tr("%d fps    %s, %s, sun %.0f°    %.1f °C at %d m\nwind %.1f m/s    wetness %d %%") % [
		Engine.get_frames_per_second(), Season.date_text(), DayClock.as_text(), DayClock.sun_height(), Weather.temperature_at(height),
		int(height), Weather.wind.length(), int(Weather.wetness * 100.0)] + _body_text()


func _build_panel() -> void:
	_panel = PanelContainer.new()
	_panel.custom_minimum_size.x = PANEL_WIDTH
	add_child(_panel)
	_panel.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	_panel.offset_left = EDGE
	_panel.offset_top = EDGE
	_panel.offset_bottom = -EDGE
	_panel.offset_right = EDGE + PANEL_WIDTH
	var margin := MarginContainer.new()
	for side: StringName in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
		margin.add_theme_constant_override(side, 10)
	_panel.add_child(margin)
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Longer than the screen, so it scrolls with the mouse wheel.
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = false
	scroll.add_child(_rows)
	_column.add_theme_constant_override(&"separation", 6)
	_under.add_theme_font_size_override(&"font_size", 13)
	_under.clip_text = true
	_column.add_child(_under)
	_column.add_child(scroll)
	margin.add_child(_column)
	_info = Label.new()
	_rows.add_child(_info)

	_add_heading("Go to")
	_add_places()
	_add_check("Fly (F2) across the country without loading", Journey.stream.is_on, func(on: bool) -> void: Journey.stream.is_on = on)
	_add_check("The mouse flies the Alpine Swift", Jet.mouse_flies, func(on: bool) -> void: Jet.mouse_flies = on)
	_add_check("The mouse flies the small aeroplane too", Aeroplane.by_mouse, func(on: bool) -> void: Aeroplane.by_mouse = on)
	_add_check("The Alpine Swift pulls up by itself before mountains", Jet.minds_mountains, func(on: bool) -> void: Jet.minds_mountains = on)
	_add_heading("Year (the map shows what exists then)")
	_add_choice(YEARS, func() -> StringName: return StringName(str(WorldTime.year)), _choose_year)
	_add_times()
	_add_heading("Time")
	_add_slider("Hour", 0.0, 23.99, func() -> float: return DayClock.hours, DayClock.set_hours)
	_add_slider("Minutes per day", 1.0, 60.0, func() -> float: return DayClock.minutes_per_day,
			func(v: float) -> void: DayClock.minutes_per_day = v)
	_add_check("Time runs", DayClock.running, func(on: bool) -> void: DayClock.running = on)

	_add_slider("Burning sky", 0.0, 1.0, func() -> float: return Weather.burning.strength,
			func(v: float) -> void: Weather.burning.override = v)
	var burn := HBoxContainer.new()
	_rows.add_child(burn)
	for choice: Array in [["Red evening now", _show_burning_sky.bind(false)], ["Red morning now", _show_burning_sky.bind(true)],
			["By itself", func() -> void: Weather.burning.override = -1.0]]:
		var button := Button.new()
		button.text = choice[0]
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(choice[1])
		burn.add_child(button)

	_add_heading("Season")
	_add_choice(Season.SHARES.keys(), func() -> StringName: return Season.current, Season.choose)

	_add_slider("Day in the season", 0.0, 1.0, func() -> float: return inverse_lerp(Season.DAYS[Season.current].x, Season.DAYS[Season.current].z, Season.day),
			func(v: float) -> void: Season.day = roundi(lerpf(Season.DAYS[Season.current].x, Season.DAYS[Season.current].z, v)))

	_add_heading("Graphics")
	_add_choice(Quality.LEVELS.keys(), func() -> StringName: return Quality.level, Quality.choose)
	_add_slider("Render scale", 0.5, 1.0, func() -> float: return get_viewport().scaling_3d_scale,
			func(v: float) -> void: get_viewport().scaling_3d_scale = v)

	var lab := get_tree().get_first_node_in_group(LabLight.GROUP) as LabLight
	if lab != null:
		var back := Button.new()
		back.text = "Back to lab light"
		back.focus_mode = Control.FOCUS_NONE
		back.pressed.connect(lab.to_lab)
		_rows.add_child(back)
	_add_heading("Weather: blend to")
	var buttons := GridContainer.new()
	buttons.columns = 3
	_rows.add_child(buttons)
	for id: StringName in Weather.states:
		var button := Button.new()
		button.text = _readable(id)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(Weather.change_to.bind(id))
		buttons.add_child(button)
	_add_slider("Blend seconds", 1.0, 120.0, func() -> float: return Weather.blend_seconds,
			func(v: float) -> void: Weather.blend_seconds = v)
	var auto: CheckBox = _add_check("Weather changes by itself", Weather.auto_change, _set_auto)

	_add_heading("Weather: mix by hand")
	for id: StringName in Weather.states:
		_add_slider(_readable(id), 0.0, 1.0, func() -> float: return Weather.weights[id],
				func(v: float) -> void:
					Weather.set_weight(id, v)
					auto.set_pressed_no_signal(false))

	_add_heading("Fighting")
	_add_slider("Quickness", 0.0, 1.25, func() -> float: return FightStyle.now.quickness, func(v: float) -> void: FightStyle.now.quickness = v)
	_add_slider("Stop at a hit", 0.0, 2.0, func() -> float: return FightStyle.now.stop, func(v: float) -> void: FightStyle.now.stop = v)
	_add_slider("Camera push", 0.0, 2.0, func() -> float: return FightStyle.now.push, func(v: float) -> void: FightStyle.now.push = v)
	_add_slider("Help with aim", 0.0, 1.5, func() -> float: return FightStyle.now.help, func(v: float) -> void: FightStyle.now.help = v)
	_add_slider("Opponents bear", 0.5, 3.0, func() -> float: return FightStyle.now.toughness, func(v: float) -> void: FightStyle.now.toughness = v)
	_add_heading("Wind")
	_add_slider("Speed (m/s)", 0.0, 20.0, func() -> float: return Weather.wind.length(),
			func(v: float) -> void: Weather.wind_override = v)
	_add_slider("Blows to (°)", 0.0, 360.0, func() -> float: return Weather.wind_direction_deg,
			func(v: float) -> void: Weather.wind_direction_deg = v)
	var reset := Button.new()
	reset.text = "Wind follows the weather"
	reset.focus_mode = Control.FOCUS_NONE
	reset.pressed.connect(func() -> void: Weather.wind_override = -1.0)
	_rows.add_child(reset)
	# The licence of the height data asks for this credit.
	var credit := Label.new()
	credit.text = "Mountains: height data ©swisstopo"
	credit.add_theme_font_size_override(&"font_size", 11)
	_rows.add_child(credit)


func _body_text() -> String:
	var player: Node = get_tree().get_first_node_in_group(&"player")
	if player == null:
		return ""
	var body: Survival = player.get_node("Survival")
	return "\n" + tr("feels like %.0f °C    warm %d %%    damp %d %%    stamina %d %%") % [
		body.felt_temperature, int(body.warmth * 100.0), int(body.dampness * 100.0), int(body.stamina * 100.0)]


## Shortcuts for playtesting.
func _add_places() -> void:
	var places: Dictionary = TerrainShape.shared().places()
	var row := HFlowContainer.new()
	for text: String in places:
		var button := Button.new()
		button.text = text
		button.focus_mode = Control.FOCUS_NONE
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_go_to.bind(places[text]))
		row.add_child(button)
	_rows.add_child(row)
	var journeys := HFlowContainer.new()
	for other: StringName in Journey.SCENES.keys() + [&"lucerne_1478", &"ranft_1478"]:
		if other == TerrainShape.place:
			continue
		var travel := Button.new()
		travel.text = tr("Travel to %s") % tr(_readable(other))
		travel.focus_mode = Control.FOCUS_NONE
		travel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		travel.pressed.connect(Journey.travel.bind(other))
		journeys.add_child(travel)
	_rows.add_child(journeys)


## A building of this place in other years, if it has one.
func _add_times() -> void:
	var times: Dictionary = TerrainShape.shared().times()
	if times.is_empty():
		return
	_add_heading("Chapel Bridge")
	var row := HFlowContainer.new()
	for text: String in times:
		var button := Button.new()
		button.text = text
		button.focus_mode = Control.FOCUS_NONE
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(times[text])
		row.add_child(button)
	_rows.add_child(row)


## Reading the whole land takes a moment, so only when somebody looks.
func _show_map() -> void:
	if _map == null:
		_map = SwissMap.new()
		_map.closest = 5000.0
		_map.custom_minimum_size.y = MAP_HEIGHT
		_map.pin_chosen.connect(func(i: int) -> void: Journey.travel(StringName(_regions[i].id)))
		_map.land_chosen.connect(func(point: Vector2) -> void: Journey.visit(point, "Across the land"))
		_column.add_child(_map)
		_column.move_child(_map, 0)
		_list_regions()
	_map.set_process(_panel.visible)
	_find_player()
	if _panel.visible:
		_map.look_at_land(_map.here if _map.here != Vector2.INF else SwissMap.HOME, 60000.0)


## What is modelled in this year.
func _list_regions() -> void:
	_regions.assign(Regions.valid())
	_map.pins.clear()
	for region: Dictionary in _regions:
		_map.pins.append({middle = region.middle, name = Words.of(region, "name")})


func _find_player() -> void:
	var player: Node3D = get_tree().get_first_node_in_group(&"player")
	var shape: TrueShape = TerrainShape.shared() as TrueShape
	_map.here = shape.to_swiss(player.global_position.x, player.global_position.z) if player != null and shape != null else Vector2.INF


## Under the map: what the pointer shows, else where one stands.
func _show_land_below() -> void:
	if _map == null or Journey.is_busy():
		return
	_find_player()
	var hand: Vector2 = _map.get_local_mouse_position()
	var over: bool = Rect2(Vector2.ZERO, _map.size).has_point(hand)
	var point: Vector2 = _map.to_swiss(hand) if over else _map.here
	if point == Vector2.INF:
		_under.text = ""
		return
	_under.text = "%d    %d / %d, %d m" % [WorldTime.year, point.x, point.y, SwissLand.shared().height_at(point.x, point.y)]


## The same spot in another year.
func _choose_year(year: StringName) -> void:
	if TerrainShape.shared() is TrueShape:
		Journey.change_year(int(String(year)))
	else:
		WorldTime.use(int(String(year)))
		_list_regions()


func _go_to(place: Vector2) -> void:
	(get_tree().get_first_node_in_group(&"player") as Player).put_at(Vector3(place.x, TerrainShape.shared().height_at(place.x, place.y) + 0.2, place.y))


## A row of buttons of which one is pressed.
func _add_choice(ids: Array, now: Callable, choose: Callable) -> void:
	var row := HBoxContainer.new()
	var group := ButtonGroup.new()
	for id: StringName in ids:
		var button := Button.new()
		button.text = _readable(id)
		button.toggle_mode = true
		button.button_group = group
		_choices[button] = func() -> bool: return now.call() == id
		button.focus_mode = Control.FOCUS_NONE
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(choose.bind(id))
		row.add_child(button)
	_rows.add_child(row)


## Fleecy clouds and the moment just before they start to glow.
func _show_burning_sky(morning: bool) -> void:
	Weather.jump_to(&"fleecy_rows")
	Weather.burning.override = 1.0
	DayClock.set_hours(DayClock.sunrise() - 0.45 if morning else DayClock.sunset() - 0.2)


func _set_auto(on: bool) -> void:
	Weather.auto_change = on
	if on and Weather.target_state == &"":
		Weather.change_to(&"clear")


func _readable(id: StringName) -> String:
	return String(id).capitalize()


func _add_heading(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override(&"font_color", Color(0.95, 0.78, 0.5))
	_rows.add_child(label)


func _add_slider(text: String, low: float, high: float, read: Callable, write: Callable) -> void:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = text
	label.custom_minimum_size.x = 140.0
	row.add_child(label)
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = 0.01
	slider.focus_mode = Control.FOCUS_NONE
	# The chosen one has a frame like the buttons; its own brighter knob is hardly seen.
	slider.draw.connect(func() -> void:
		if slider.has_focus():
			slider.draw_rect(Rect2(Vector2(-3, -3), slider.size + Vector2(6, 6)), Color.WHITE, false, 2.0))
	# Else the wheel turns the slider under the pointer instead of scrolling the menu.
	slider.scrollable = false
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value = read.call()
	slider.value_changed.connect(write)
	row.add_child(slider)
	_rows.add_child(row)
	_live[slider] = read


func _add_check(text: String, on: bool, write: Callable) -> CheckBox:
	var box := CheckBox.new()
	box.text = text
	box.button_pressed = on
	box.focus_mode = Control.FOCUS_NONE
	box.toggled.connect(write)
	_rows.add_child(box)
	return box
