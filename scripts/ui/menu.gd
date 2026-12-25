class_name Menu
extends CanvasLayer
## Shows menu pages, one at a time, and leads back through them. Used by the
## title and by the pause. Keys, mouse and gamepad all work through the focus.

## The first page was left with "back".
signal left

const FADE: float = 0.22
const REPEAT_AFTER: float = 0.42
const REPEAT: float = 0.09

var _pages: Array[MenuPage] = []
var _ground: Control
var _foot := HintRow.new([], 28.0, 18)
var _closed: bool = false
## A held stick or cross goes on by itself, as a held key does.
var _held: StringName
var _next: float = 0.0


func _init(ground: Control = null) -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ground = ground


func _ready() -> void:
	_foot.alignment = BoxContainer.ALIGNMENT_BEGIN
	if _ground != null:
		_ground.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(_ground)
	_foot.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_foot.position = Vector2(MenuPage.LEFT, get_viewport().get_visible_rect().size.y - 82.0)
	_foot.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(_foot)


func page() -> MenuPage:
	return _pages.back() if not _pages.is_empty() else null


func open(new_page: MenuPage) -> void:
	if page() != null:
		page().last_focus = get_viewport().gui_get_focus_owner()
		_fade_away(page(), false)
	_pages.append(new_page)
	new_page.asked.connect(open)
	new_page.done.connect(back)
	new_page.modulate.a = 0.0
	add_child(new_page)
	move_child(_foot, -1)
	new_page.build()
	_show(new_page)


func back() -> void:
	if _closed or page() == null or page().goes_back():
		return
	if _pages.size() == 1:
		left.emit()
		return
	_fade_away(_pages.pop_back(), true)
	_show(page())


## No more input: something else begins.
func close() -> void:
	_closed = true
	var owner_now: Control = get_viewport().gui_get_focus_owner()
	if owner_now != null:
		owner_now.release_focus()
	for one: MenuPage in _pages:
		_quiet(one, true)


func _show(what: MenuPage) -> void:
	what.visible = true
	_quiet(what, false)
	_foot.show_pairs(what.hints if _pages.size() > 1 or left.has_connections() else what.hints.slice(0, 1))
	create_tween().tween_property(what, ^"modulate:a", 1.0, FADE)
	var target: Control = what.first_focus()
	if target != null:
		target.grab_focus()


func _fade_away(what: MenuPage, for_good: bool) -> void:
	_quiet(what, true)
	var fade: Tween = create_tween()
	fade.tween_property(what, ^"modulate:a", 0.0, FADE * 0.7)
	fade.tween_callback(what.queue_free if for_good else what.hide)


## A page that fades must not take clicks any more.
func _quiet(what: MenuPage, on: bool) -> void:
	what.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT
	what.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED if on else Control.MOUSE_BEHAVIOR_INHERITED
	what.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED if on else Control.FOCUS_BEHAVIOR_INHERITED


func _process(delta: float) -> void:
	_repeat(delta)
	_foot.position.y = get_viewport().get_visible_rect().size.y - 82.0
	# After a click beside everything the keys must still work.
	if not _closed and page() != null and get_viewport().gui_get_focus_owner() == null and Device.kind == Device.Kind.PAD:
		var target: Control = page().first_focus()
		if target != null:
			target.grab_focus()


func _repeat(delta: float) -> void:
	var now: StringName = &""
	if Device.kind == Device.Kind.PAD and not _closed:
		for action: StringName in [&"ui_up", &"ui_down", &"ui_left", &"ui_right"]:
			if Input.is_action_pressed(action):
				now = action
	if now != _held:
		_held = now
		_next = REPEAT_AFTER
	if now == &"" or page() == null or page().uses_stick():
		return
	_next -= delta
	if _next <= 0.0:
		_next = REPEAT
		var step := InputEventAction.new()
		step.action = now
		step.pressed = true
		get_viewport().push_input(step)


func _unhandled_input(event: InputEvent) -> void:
	if _closed or page() == null:
		return
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		back()
	elif get_viewport().gui_get_focus_owner() == null and event is InputEventKey and event.is_pressed():
		var target: Control = page().first_focus()
		if target != null:
			target.grab_focus()
			get_viewport().set_input_as_handled()
