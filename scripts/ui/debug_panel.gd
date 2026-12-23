extends CanvasLayer
## F1: sliders for time, every weather state and wind, plus live values.

const PANEL_WIDTH: float = 380.0
## Years that can be chosen: the oath of legend, the story, and round the rockslide of Goldau.
const YEARS: Array[StringName] = [&"1291", &"1478", &"1700", &"1805", &"1807"]

var _info: Label
var _hint: Label
var _panel: PanelContainer
var _rows: VBoxContainer
var _map: LandMap
## Slider -> function that returns the live value.
var _live: Dictionary = {}
## Buttons that show a choice, each with the question whether it is the chosen one.
var _choices: Dictionary = {}
var _hint_seconds: float = 9.0


func _ready() -> void:
	_build_hint()
	_build_panel()
	_panel.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"fly"):
		var player := get_tree().get_first_node_in_group(&"player") as Player
		if player != null:
			Flying.toggle(player)
	if event.is_action_pressed(&"debug_panel"):
		_panel.visible = not _panel.visible
		_hint.visible = false
		_show_map()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if _panel.visible else Input.MOUSE_MODE_CAPTURED


func _process(delta: float) -> void:
	_hint_seconds -= delta
	_hint.modulate.a = clampf(_hint_seconds, 0.0, 1.0)
	if not _panel.visible:
		return
	if _map != null:
		_map.position = _panel.position + Vector2(_panel.size.x + 20, 0)
	for button: Button in _choices:
		button.set_pressed_no_signal((_choices[button] as Callable).call())
	for slider: HSlider in _live:
		slider.set_value_no_signal((_live[slider] as Callable).call())
	var camera: Camera3D = get_viewport().get_camera_3d()
	var height: float = camera.global_position.y if camera != null else 0.0
	_info.text = "%d fps    %s, %s, sun %.0f°    %.1f °C at %d m\nwind %.1f m/s    wetness %d %%" % [
		Engine.get_frames_per_second(), Season.date_text(), DayClock.as_text(), DayClock.sun_height(), Weather.temperature_at(height),
		int(height), Weather.wind.length(), int(Weather.wetness * 100.0)] + _body_text()


func _build_hint() -> void:
	_hint = Label.new()
	_hint.text = "WASD  walk     Shift  run     Space  jump     E  use     F1  weather and time     Esc  free the mouse"
	_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, 36)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_color_override(&"font_shadow_color", Color(0, 0, 0, 0.7))
	add_child(_hint)


func _build_panel() -> void:
	_panel = PanelContainer.new()
	_panel.position = Vector2(20, 20)
	_panel.custom_minimum_size.x = PANEL_WIDTH
	add_child(_panel)
	var margin := MarginContainer.new()
	for side: StringName in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
		margin.add_theme_constant_override(side, 14)
	_panel.add_child(margin)
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Longer than the screen, so it scrolls with the mouse wheel.
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y = get_viewport().get_visible_rect().size.y - 80.0
	scroll.add_child(_rows)
	margin.add_child(scroll)
	_info = Label.new()
	_rows.add_child(_info)

	_add_heading("Go to")
	_add_places()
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
	return "\nfeels like %.0f °C    warm %d %%    damp %d %%    stamina %d %%" % [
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
	for other: StringName in Journey.SCENES.keys() + [&"lucerne_1478"]:
		if other == TerrainShape.place or other in Journey.RETIRED:
			continue
		var travel := Button.new()
		travel.text = "Travel to " + _readable(other)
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
		_map = LandMap.new()
		add_child(_map)
	_map.visible = _panel.visible
	_map.show_player()


## The same spot in another year.
func _choose_year(year: StringName) -> void:
	var shape: TrueShape = TerrainShape.shared() as TrueShape
	var player: Node3D = get_tree().get_first_node_in_group(&"player")
	if shape != null:
		Journey.visit(shape.to_swiss(player.global_position.x, player.global_position.z), String(year), int(String(year)))
	else:
		WorldTime.use(int(String(year)))
		_map.queue_free()
		_map = null
		_show_map.call_deferred()


func _go_to(place: Vector2) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as CharacterBody3D
	player.velocity = Vector3.ZERO
	player.global_position = Vector3(place.x, TerrainShape.shared().height_at(place.x, place.y) + 0.2, place.y)
	player.get_node("CameraRig").call("snap")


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
