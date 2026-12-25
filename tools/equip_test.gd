extends Node
## Open tools/equip_test.tscn and press F6, works headless. The strap of things, with
## real keys, mouse and controller, and the page in the pause. Pictures in a window.

const PICTURES: String = "res://.godot/ui_pics/equip_%s.png"

var _failures: int = 0
var _tree: SceneTree
var _strap: EquipStrap


func _ready() -> void:
	_tree = get_tree()
	get_parent().remove_child.call_deferred(self)
	await _tree.process_frame
	_run.call_deferred()


func _run() -> void:
	_tree.root.add_child(self)
	_tree.change_scene_to_file(Journey.SCENES[&"dev"])
	await _wait(2.0)
	_strap = Prompt.find_children("*", "EquipStrap", true, false)[0]
	var player := _tree.get_first_node_in_group(&"player") as Player
	var gear: Gear = player.gear
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var began: StringName = gear.chosen
	await _key(KEY_R, true)
	await _wait(0.4)
	# A window that loses the focus lets go of all keys.
	if not Input.is_action_pressed(&"equip"):
		await _key(KEY_R, true)
		await _wait(0.4)
	_check("holding the button opens the strap, time nearly stands", _strap.is_open and Engine.time_scale < 0.2, "time %.2f, pressed %s, free %s, window has focus %s" % [Engine.time_scale, Input.is_action_pressed(&"equip"), _strap.call(&"_may_choose", gear), get_window().has_focus()])
	await _picture("strap")
	await _key(KEY_D, true)
	await _key(KEY_D, false)
	_check("right goes one further", gear.owned[_strap.selected] == gear.owned[gear.owned.find(began) + 1], gear.owned[_strap.selected])
	await _wheel(MOUSE_BUTTON_WHEEL_DOWN)
	_check("the wheel too", _strap.selected == gear.owned.find(began) + 2, "%d" % _strap.selected)
	var view: float = player.get_node("CameraRig").get(&"yaw")
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(-150, 0)
	motion.screen_relative = motion.relative
	Input.parse_input_event(motion)
	await _frames(3)
	_check("the mouse goes back two, and the view stays", _strap.selected == gear.owned.find(began) and is_equal_approx(view, player.get_node("CameraRig").get(&"yaw")), "%d" % _strap.selected)
	await _key(KEY_D, true)
	await _key(KEY_D, false)
	await _wait(0.3)
	await _picture("strap_next")
	var wanted: StringName = gear.owned[_strap.selected]
	await _key(KEY_R, false)
	await _wait(0.4)
	_check("letting go takes it in hand, time runs again", gear.chosen == wanted and gear.drawn and not _strap.is_open and is_equal_approx(Engine.time_scale, 1.0), "%s, time %.2f" % [gear.chosen, Engine.time_scale])
	await _wheel(MOUSE_BUTTON_WHEEL_UP)
	_check("the wheel alone changes at once", gear.chosen == began, gear.chosen)
	# One push is one step; on a slow computer it would last long enough to repeat.
	_strap.repeat_after = 5.0
	await _pad(JOY_BUTTON_LEFT_SHOULDER, true)
	await _wait(0.2)
	# In frames, not seconds: without a window hundreds of frames pass in a moment.
	await _stick(1.0)
	await _stick(0.0)
	await _pad(JOY_BUTTON_LEFT_SHOULDER, false)
	await _wait(0.3)
	_check("the controller does the same", gear.chosen == wanted and is_equal_approx(Engine.time_scale, 1.0), gear.chosen)
	await _key(KEY_R, true)
	await _wait(0.2)
	await _key(KEY_ESCAPE, true)
	await _key(KEY_ESCAPE, false)
	await _wait(0.3)
	_check("a pause in the middle does not leave time slow", is_equal_approx(Engine.time_scale, 1.0) and Pause.menu != null and not _strap.is_open, "time %.2f" % Engine.time_scale)
	await _key(KEY_R, false)
	Pause.menu.open(GearPage.new(gear))
	await _wait(0.5)
	_check("the page begins at what is in hand", (get_viewport().gui_get_focus_owner() as MenuChoice).text == Gear.info(gear.chosen).name)
	await _picture("page")
	await _key(KEY_DOWN, true)
	await _key(KEY_DOWN, false)
	var next: StringName = gear.owned[gear.owned.find(gear.chosen) + 1]
	await _key(KEY_ENTER, true)
	await _key(KEY_ENTER, false)
	await _wait(0.4)
	_check("and takes another", gear.chosen == next, gear.chosen)
	print("equip test: %d failure(s)" % _failures)
	_tree.quit(_failures)


func _key(key: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = down
	Input.parse_input_event(event)
	await _frames(3)


func _pad(which: JoyButton, down: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = which
	event.pressed = down
	Input.parse_input_event(event)
	await _frames(3)


func _stick(to: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = JOY_AXIS_LEFT_X
	event.axis_value = to
	Input.parse_input_event(event)
	await _frames(3)


func _wheel(which: MouseButton) -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = which
		event.pressed = down
		event.position = get_viewport().get_visible_rect().size * 0.5
		Input.parse_input_event(event)
		await _frames(2)


func _frames(many: int) -> void:
	for i: int in many:
		await _tree.process_frame


## Real seconds, also while time is slow or stands.
func _wait(seconds: float) -> void:
	await _tree.create_timer(seconds, true, false, true).timeout


func _picture(title: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	_tree.root.get_texture().get_image().save_png(PICTURES % title)


func _check(what: String, good: bool, details: String = "") -> void:
	if not good:
		_failures += 1
	print("%s  %s   %s" % ["ok  " if good else "FAIL", what, details])
