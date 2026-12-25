extends Node
## Open tools/panel_test.tscn in a real window. The F1 panel with real events of the
## mouse, sent through the window as the system does: wheel over menu and map,
## dragging, a click that travels, and the mouse stays free.

@export_file("*.tscn") var scene: String = "res://scenes/ruetli_1291.tscn"
var _failures: int = 0
var _tree: SceneTree


func _ready() -> void:
	Options.for_tools = true
	_tree = get_tree()
	get_window().size = Vector2i(1920, 1080)
	get_parent().remove_child.call_deferred(self)
	await _tree.process_frame
	_run.call_deferred()


func _run() -> void:
	_tree.root.add_child(self)
	_tree.change_scene_to_file(scene)
	await _tree.process_frame
	await _tree.process_frame
	await _frames(20)
	var panel: DebugPanel = _tree.current_scene.get_node(^"DebugPanel")
	var press := InputEventKey.new()
	press.physical_keycode = KEY_F1
	press.pressed = true
	Input.parse_input_event(press)
	await _frames(10)
	var map: SwissMap = panel._map
	var scroll := panel._rows.get_parent() as ScrollContainer
	var box: Rect2 = panel._panel.get_global_rect()
	var screen: Vector2 = get_viewport().get_visible_rect().size
	_check("one column on the left, map on top, menu below", box.end.x < screen.x * 0.27 and box.end.y <= screen.y and map.get_global_rect().end.y <= scroll.get_global_rect().position.y, str(box))
	_check("the mouse is free", _is_free(), "")
	var slider: HSlider = panel._live.keys()[0]
	# Over everything the menu consists of, also over sliders and buttons.
	for spot: Array in [["a slider", slider], ["a button", panel._rows.find_children("*", "Button", true, false)[0]], ["the background", scroll]]:
		scroll.scroll_vertical = 0
		await _frames(2)
		if spot[1] is HSlider:
			scroll.ensure_control_visible(slider)
			await _frames(2)
		var before: int = scroll.scroll_vertical
		var value: float = slider.value
		var pitch: float = map._to_wide
		await _wheel((spot[1] as Control).get_global_rect().get_center(), MOUSE_BUTTON_WHEEL_DOWN, 4)
		_check("the wheel over %s scrolls the menu" % spot[0], scroll.scroll_vertical > before + 40 and absf(slider.value - value) < 0.2 and map._to_wide == pitch, "%d -> %d" % [before, scroll.scroll_vertical])
	_check("the mouse is still free", _is_free(), "")
	# The end of the menu: the wheel must not reach the camera either.
	scroll.scroll_vertical = 100000
	await _wheel(scroll.get_global_rect().get_center(), MOUSE_BUTTON_WHEEL_DOWN, 3)
	_check("free at the end of the menu too", _is_free(), "")
	# Map.
	var hand: Vector2 = map.get_global_rect().position + map.size * Vector2(0.7, 0.3)
	await _frames(60)
	var land: Vector2 = map.to_swiss(map.size * Vector2(0.7, 0.3))
	var wide: float = map._wide
	await _wheel(hand, MOUSE_BUTTON_WHEEL_UP, 5)
	await _seconds(2.5)
	_check("the wheel over the map zooms", map._wide < wide * 0.5, "%.0f -> %.0f m" % [wide, map._wide])
	_check("the land under the pointer stays there", map.to_picture(land).distance_to(map.size * Vector2(0.7, 0.3)) < 4.0, str(map.to_picture(land)))
	var middle: Vector2 = map.to_swiss(map.size * 0.5)
	var place: StringName = TerrainShape.place
	await _drag(hand, hand + Vector2(-80, 40))
	await _seconds(1.0)
	var moved: Vector2 = map.to_picture(middle) - map.size * 0.5
	_check("dragging moves the map with the hand", moved.distance_to(Vector2(-80, 40)) < 6.0, str(moved))
	_check("dragging does not travel", not Journey.is_busy() and TerrainShape.place == place, "")
	# A click beside the panel: the mouse must stay free, else one looks around by accident.
	await _click(Vector2(screen.x * 0.7, screen.y * 0.5))
	_check("a click beside the panel leaves the mouse free", _is_free(), "")
	map.look_at_land(map.here, 60000.0)
	await _seconds(2.5)
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://.godot/ui_pics")
	_tree.root.get_texture().get_image().save_png("res://.godot/ui_pics/panel.png")
	# Open land about eleven kilometres to the west.
	await _click(map.get_global_rect().position + map.to_picture(map.here + Vector2(-11000, 0)))
	_check("a click on the map travels", Journey.is_busy(), "")
	print("panel_test: %d failed" % _failures if _failures > 0 else "panel_test: all ok")
	_tree.quit(1 if _failures > 0 else 0)


func _is_free() -> bool:
	return Input.mouse_mode == Input.MOUSE_MODE_VISIBLE


func _send(event: InputEventMouse, at: Vector2) -> void:
	# In pixels of the window, as from the system.
	event.position = get_viewport().get_screen_transform() * at
	event.global_position = event.position
	Input.parse_input_event(event)


func _button(at: Vector2, index: MouseButton, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = index
	event.pressed = down
	event.factor = 1.0
	_send(event, at)


func _wheel(at: Vector2, index: MouseButton, times: int) -> void:
	for i: int in times:
		_button(at, index, true)
		_button(at, index, false)
		await _frames(2)


func _click(at: Vector2) -> void:
	_button(at, MOUSE_BUTTON_LEFT, true)
	await _frames(2)
	_button(at, MOUSE_BUTTON_LEFT, false)
	await _frames(3)


func _drag(from: Vector2, to: Vector2) -> void:
	_button(from, MOUSE_BUTTON_LEFT, true)
	for i: int in 10:
		await _frames(1)
		var event := InputEventMouseMotion.new()
		event.relative = (to - from) / 10.0
		event.screen_relative = event.relative
		event.button_mask = MOUSE_BUTTON_MASK_LEFT
		_send(event, from.lerp(to, (i + 1) / 10.0))
	await _frames(2)
	_button(to, MOUSE_BUTTON_LEFT, false)


func _frames(count: int) -> void:
	for i: int in count:
		await _tree.process_frame


func _seconds(count: float) -> void:
	await _tree.create_timer(count).timeout


func _check(what: String, good: bool, seen: String) -> void:
	print("%s  %s%s" % ["ok  " if good else "FAIL", what, "" if good or seen == "" else ": " + seen])
	if not good:
		_failures += 1
