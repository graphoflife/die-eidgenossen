class_name LandMap
extends ColorRect
## The big map in the F1 panel. A click travels to any spot. Modelled regions
## show with their status, settlements as small dots. Wheel = zoom, right
## button = drag.

@export var side: float = 640.0
@export var closest: float = 0.06          ## share of the map that fills the window

const STATUS_COLORS: Array[Color] = [Color(0.7, 0.7, 0.7), Color(0.98, 0.75, 0.25), Color(0.35, 0.85, 0.45), Color(0.35, 0.75, 1.0)]
const WIDTH: float = 4096.0 * SwissLand.MIDDLE_STEP

var _window := Rect2(0.36, 0.28, 0.42, 0.42)
var _hint := ""


func _ready() -> void:
	custom_minimum_size = Vector2(side, side)
	size = custom_minimum_size
	clip_contents = true
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/land_map.gdshader")
	var land: SwissLand = SwissLand.shared()
	paint.set_shader_parameter(&"heights", land.middle_heights)
	paint.set_shader_parameter(&"lakes", land.middle_lakes)
	material = paint
	# Names and dots must not go through the shader of the map.
	var marks := Control.new()
	marks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marks.draw.connect(_draw_marks.bind(marks))
	add_child(marks)
	_show_window()


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	var motion := event as InputEventMouseMotion
	if button != null and button.pressed:
		match button.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				_zoom(0.8, button.position)
			MOUSE_BUTTON_WHEEL_DOWN:
				_zoom(1.25, button.position)
			MOUSE_BUTTON_LEFT:
				_travel(button.position)
	elif motion != null:
		if motion.button_mask & MOUSE_BUTTON_MASK_RIGHT:
			_window.position -= motion.relative / size * _window.size
		_hint = _describe(motion.position)
		_show_window()


func _zoom(factor: float, about: Vector2) -> void:
	var share: Vector2 = about / size
	var fixed: Vector2 = _window.position + share * _window.size
	_window.size = Vector2.ONE * clampf(_window.size.x * factor, closest, 1.0)
	_window.position = fixed - share * _window.size
	_show_window()


## Brings the traveller into the middle; away from the big map nothing moves.
func show_player() -> void:
	var player: Node3D = get_tree().get_first_node_in_group(&"player")
	var shape: TrueShape = TerrainShape.shared() as TrueShape
	if player == null or shape == null:
		return
	var here: Vector2 = shape.to_swiss(player.global_position.x, player.global_position.z)
	_window.position += to_window(here) / size * _window.size - _window.size * 0.5
	_show_window()


func _show_window() -> void:
	_window.position = _window.position.clamp(Vector2.ZERO, Vector2.ONE - _window.size)
	(material as ShaderMaterial).set_shader_parameter(&"window", Vector4(_window.position.x, _window.position.y, _window.size.x, _window.size.y))
	(get_child(0) as Control).queue_redraw()


func to_swiss(at: Vector2) -> Vector2:
	var share: Vector2 = _window.position + at / size * _window.size
	return SwissLand.MIDDLE_CORNER + Vector2(share.x, -share.y) * WIDTH


func to_window(point: Vector2) -> Vector2:
	var share := Vector2(point.x - SwissLand.MIDDLE_CORNER.x, SwissLand.MIDDLE_CORNER.y - point.y) / WIDTH
	return (share - _window.position) / _window.size * size


func _travel(at: Vector2) -> void:
	var region: Dictionary = _region_near(at)
	if region.is_empty():
		Journey.visit(to_swiss(at), "Across the land")
	else:
		Journey.travel(StringName(region.id))


func _region_near(at: Vector2) -> Dictionary:
	for region: Dictionary in Regions.valid():
		if to_window(region.middle).distance_to(at) < 11.0:
			return region
	return {}


func _describe(at: Vector2) -> String:
	var region: Dictionary = _region_near(at)
	if not region.is_empty():
		return "%s, %s" % [region.name, Regions.STATUS[region.status]]
	var point: Vector2 = to_swiss(at)
	return "%d / %d, %d m" % [point.x, point.y, SwissLand.shared().height_at(point.x, point.y)]


func _draw_marks(on: Control) -> void:
	var font: Font = get_theme_default_font()
	for place: Dictionary in Settlements.valid():
		var at: Vector2 = to_window(Settlements.middle_of(place))
		if not Rect2(Vector2.ZERO, size).has_point(at):
			continue
		var town: bool = place.get("town", false)
		on.draw_circle(at, 3.5 if town else 2.2, Color(0.45, 0.10, 0.06) if town else Color(0.18, 0.12, 0.08))
		if town or _window.size.x < 0.3:
			_write(on, font, at + Vector2(6, 4), place.name, 11, Color(0.95, 0.93, 0.88))
	for region: Dictionary in Regions.valid():
		var at: Vector2 = to_window(region.middle)
		on.draw_circle(at, 8.0, Color(0.08, 0.08, 0.08))
		on.draw_circle(at, 6.0, STATUS_COLORS[region.status])
		_write(on, font, at + Vector2(11, 5), region.name, 14, Color.WHITE)
	var player: Node3D = get_tree().get_first_node_in_group(&"player")
	if player != null and TerrainShape.shared() is TrueShape:
		var here: Vector2 = to_window((TerrainShape.shared() as TrueShape).to_swiss(player.global_position.x, player.global_position.z))
		on.draw_arc(here, 11.0, 0.0, TAU, 24, Color(1, 0.2, 0.1), 2.5, true)
	var line: String = "%d     %s" % [WorldTime.year, _hint]
	on.draw_rect(Rect2(0, size.y - 24, size.x, 24), Color(0, 0, 0, 0.55))
	_write(on, font, Vector2(10, size.y - 7), line, 13, Color.WHITE)


func _write(on: Control, font: Font, at: Vector2, text: String, big: int, tint: Color) -> void:
	on.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, big, 4, Color(0.05, 0.05, 0.05, 0.9))
	on.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, big, tint)
