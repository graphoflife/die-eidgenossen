class_name ButtonSign
extends RefCounted
## Which button belongs to an action, as something that can be drawn. Read from
## the real bindings of the InputMap, so an icon can never lie.
##
## A sign is a small dictionary: shape = &"key", &"mouse", &"face", &"shoulder",
## &"trigger", &"stick", &"cross" or &"middle"; text = what stands on it;
## part = what of it is meant; ways = directions of a stick, Vector2i.

## Things one does with the hand that are no action of the InputMap.
const GESTURES: Dictionary = {
	&"mouse_move": [{shape = &"mouse", part = &"move"}, {shape = &"stick", text = "R", ways = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]}],
	&"mouse_wheel": [{shape = &"mouse", part = &"wheel"}, {shape = &"mouse", part = &"wheel"}],
	&"map_move": [{shape = &"mouse", part = &"left"}, {shape = &"stick", text = "L", ways = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]}],
	&"numbers": [{shape = &"key", text = "1 – 9"}, {shape = &"stick", text = "L", ways = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]}],
}
const KEY_NAMES: Dictionary = {"Escape": "Esc", "Left": "←", "Right": "→", "Up": "↑", "Down": "↓"}
const MOUSE_PARTS: Dictionary = {MOUSE_BUTTON_LEFT: &"left", MOUSE_BUTTON_RIGHT: &"right", MOUSE_BUTTON_MIDDLE: &"wheel",
	MOUSE_BUTTON_WHEEL_UP: &"wheel", MOUSE_BUTTON_WHEEL_DOWN: &"wheel"}
const FACES: Dictionary = {JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y"}
const SHOULDERS: Dictionary = {JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB"}
const CROSS: Dictionary = {JOY_BUTTON_DPAD_UP: Vector2i.UP, JOY_BUTTON_DPAD_DOWN: Vector2i.DOWN, JOY_BUTTON_DPAD_LEFT: Vector2i.LEFT, JOY_BUTTON_DPAD_RIGHT: Vector2i.RIGHT}


## All signs for one action or several that belong together ("lean": left and
## right). Directions of the same stick become one sign. Empty = no such button.
static func of(what: Variant, kind: Device.Kind) -> Array[Dictionary]:
	var signs: Array[Dictionary] = []
	for action: Variant in (what if what is Array else [what]):
		var mark: Dictionary = _one(StringName(str(action)), kind)
		if mark.is_empty():
			continue
		var same: Array[Dictionary] = signs.filter(func(other: Dictionary) -> bool:
			return mark.shape == &"stick" and other.shape == &"stick" and other.text == mark.text)
		if same.is_empty():
			signs.append(mark)
		else:
			(same[0].ways as Array).append_array(mark.ways)
	return signs


static func exists(action: StringName) -> bool:
	return GESTURES.has(action) or InputMap.has_action(action)


## The other device if this one has no button for it.
static func _one(action: StringName, kind: Device.Kind) -> Dictionary:
	if GESTURES.has(action):
		return (GESTURES[action][kind] as Dictionary).duplicate(true)
	if not InputMap.has_action(action):
		return {}
	var other: Dictionary = {}
	for event: InputEvent in InputMap.action_get_events(action):
		var is_pad: bool = event is InputEventJoypadButton or event is InputEventJoypadMotion
		var mark: Dictionary = from_event(event)
		if mark.is_empty():
			continue
		if is_pad == (kind == Device.Kind.PAD):
			return mark
		if other.is_empty():
			other = mark
	return other


static func from_event(event: InputEvent) -> Dictionary:
	if event is InputEventKey:
		return {shape = &"key", text = key_name(event as InputEventKey)}
	if event is InputEventMouseButton:
		return {shape = &"mouse", part = MOUSE_PARTS.get((event as InputEventMouseButton).button_index, &"left")}
	if event is InputEventJoypadMotion:
		var motion := event as InputEventJoypadMotion
		var way: int = 1 if motion.axis_value > 0.0 else -1
		match motion.axis:
			JOY_AXIS_TRIGGER_LEFT:
				return {shape = &"trigger", text = "LT"}
			JOY_AXIS_TRIGGER_RIGHT:
				return {shape = &"trigger", text = "RT"}
			JOY_AXIS_LEFT_X, JOY_AXIS_RIGHT_X:
				return {shape = &"stick", text = "L" if motion.axis == JOY_AXIS_LEFT_X else "R", ways = [Vector2i(way, 0)]}
		return {shape = &"stick", text = "L" if motion.axis == JOY_AXIS_LEFT_Y else "R", ways = [Vector2i(0, way)]}
	if event is InputEventJoypadButton:
		var button: JoyButton = (event as InputEventJoypadButton).button_index
		if FACES.has(button):
			return {shape = &"face", text = FACES[button]}
		if SHOULDERS.has(button):
			return {shape = &"shoulder", text = SHOULDERS[button]}
		if CROSS.has(button):
			return {shape = &"cross", part = CROSS[button]}
		if button == JOY_BUTTON_LEFT_STICK or button == JOY_BUTTON_RIGHT_STICK:
			return {shape = &"stick", text = "L" if button == JOY_BUTTON_LEFT_STICK else "R", ways = [], pressed = true}
		return {shape = &"middle", text = "start" if button == JOY_BUTTON_START else "back"}
	return {}


## The letter that is printed on the key of this keyboard, Swiss ones too.
static func key_name(event: InputEventKey) -> String:
	var code: Key = event.keycode
	if code == KEY_NONE:
		code = event.physical_keycode
		if DisplayServer.get_name() != "headless":
			var printed: Key = DisplayServer.keyboard_get_label_from_physical(code)
			code = printed if printed != KEY_NONE else code
	var text: String = OS.get_keycode_string(code)
	return KEY_NAMES.get(text, text)
