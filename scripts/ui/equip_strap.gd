class_name EquipStrap
extends CanvasLayer
## Quick choice while playing: hold `equip`, and everything one carries hangs on a
## strap across the picture while time nearly stands still. Stick, mouse, wheel or
## the keys for left and right choose; letting go takes the thing in hand. The wheel
## alone goes to the next thing at once. Reads player.gear, see Gear.

## Time runs at this share meanwhile.
@export var slow: float = 0.08
@export var fade_seconds: float = 0.12
## The mouse goes one thing further after so many pixels.
@export var mouse_step: float = 70.0
@export var repeat_after: float = 0.30
@export var repeat: float = 0.11
## After the wheel alone the strap stays for a moment, seconds.
@export var glance_seconds: float = 0.9
## Between two things, pixels.
@export var gap: float = 184.0
## Edge of the picture of a thing: beside the chosen one, and the chosen one itself.
@export var small: float = 172.0
@export var large: float = 262.0

## The strap hangs along the upper edge, away from the figure, pixels.
const TOP: float = 34.0

var is_open: bool = false
var selected: int = 0

var _pictures: GearPictures
var _sheet := Control.new()
var _things := Control.new()
var _gear: Gear
var _at: float = 0.0
var _mouse: float = 0.0
var _held: float = 0.0
var _side: int = 0
var _glance: float = 0.0
var _last: int = 0
## This press of the button has had its turn.
var _spent: bool = false


func _ready() -> void:
	layer = 12
	_sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.modulate.a = 0.0
	_sheet.visible = false
	_sheet.draw.connect(_draw_strap)
	add_child(_sheet)
	_things.set_anchors_preset(Control.PRESET_FULL_RECT)
	_things.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_things.material = GearDrawing.light_edge()
	_things.draw.connect(_draw_things)
	_sheet.add_child(_things)


## Also when the game stops in the middle of it.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED or what == NOTIFICATION_EXIT_TREE:
		_close(false)
		_glance = 0.0
		_sheet.visible = false
		_sheet.modulate.a = 0.0


func _find_gear() -> Gear:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	return player.gear if player != null and Pause.can_open() and not DebugPanel.is_open else null


## Not in the middle of a jump over a wall, on a horse, or with a fishing rod in hand.
func _may_choose(gear: Gear) -> bool:
	return gear != null and gear.allowed and (gear.drawn or gear.get_parent().skill == null and gear.get_parent().other_way == null)


func _process(_delta: float) -> void:
	# Time stands nearly still, the hand does not.
	var now: int = Time.get_ticks_msec()
	var real: float = minf((now - _last) / 1000.0, 0.1)
	_last = now
	_gear = _find_gear()
	var pressed: bool = Input.is_action_pressed(&"equip")
	_spent = _spent and pressed
	if is_open:
		if not _may_choose(_gear):
			_close(false)
		elif not pressed:
			_close(true)
		else:
			_walk(real)
	elif pressed and not _spent and _may_choose(_gear):
		_open()
	_glance = maxf(_glance - real, 0.0)
	var shown: float = 1.0 if is_open or _glance > 0.0 else 0.0
	_sheet.modulate.a = move_toward(_sheet.modulate.a, shown, real / fade_seconds)
	_sheet.visible = _sheet.modulate.a > 0.0
	if _sheet.visible:
		if _gear != null:
			_at += _around(selected - _at) * (1.0 - exp(-18.0 * real))
		_sheet.queue_redraw()
		_things.queue_redraw()


## It covers the lower edge as well.
func is_shown() -> bool:
	return _sheet.visible


func _open() -> void:
	_show_chosen()
	is_open = true
	_spent = true
	_mouse = 0.0
	_side = 0
	Engine.time_scale *= slow


func _close(takes: bool) -> void:
	if not is_open:
		return
	is_open = false
	Engine.time_scale /= slow
	if takes:
		_gear.choose(_gear.owned[selected])
		if not _gear.drawn:
			_gear.draw()


func _show_chosen() -> void:
	if _pictures == null:
		_pictures = GearPictures.new()
		add_child(_pictures)
	selected = maxi(_gear.owned.find(_gear.chosen), 0)
	if not _sheet.visible:
		_at = selected


func step(by: int) -> void:
	selected = posmod(selected + by, _gear.owned.size())


func _walk(real: float) -> void:
	var push: float = Input.get_axis(&"move_left", &"move_right") + Input.get_axis(&"look_left", &"look_right")
	var side: int = signi(roundi(push * 1.2))
	if side != _side:
		_side = side
		_held = repeat_after
		if side != 0:
			step(side)
	elif side != 0:
		_held -= real
		if _held <= 0.0:
			_held = repeat
			step(side)


func _input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	var turned: int = 0
	if button != null and button.is_pressed():
		turned = {MOUSE_BUTTON_WHEEL_UP: -1, MOUSE_BUTTON_WHEEL_DOWN: 1}.get(button.button_index, 0)
	if is_open:
		if turned != 0:
			step(turned)
			get_viewport().set_input_as_handled()
		elif event is InputEventMouseMotion:
			_mouse += (event as InputEventMouseMotion).screen_relative.x
			while absf(_mouse) >= mouse_step:
				step(signi(int(_mouse)))
				_mouse -= signf(_mouse) * mouse_step
			# The view stays where it is.
			get_viewport().set_input_as_handled()


## The wheel alone; whoever needs it for something else takes it before.
func _unhandled_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if is_open or button == null or not button.is_pressed() or button.button_index not in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		return
	if Gear.listens() and _may_choose(_gear):
		_gear.next(1 if button.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
		_show_chosen()
		_glance = glance_seconds
		get_viewport().set_input_as_handled()


func _draw_strap() -> void:
	if _gear == null or _pictures == null:
		return
	var view: Vector2 = _sheet.size
	var middle: float = view.x * 0.5
	_shade(0.0, 240.0, 0.86, 0.66)
	_shade(240.0, 420.0, 0.66, 0.0)
	_shade(view.y - 330.0, view.y - 200.0, 0.0, 0.80)
	_shade(view.y - 200.0, view.y - 110.0, 0.80, 0.96)
	_shade(view.y - 110.0, view.y, 0.96, 0.98)
	var strap: PackedVector2Array = []
	for i: int in 41:
		var x: float = lerpf(-20.0, view.x + 20.0, i / 40.0)
		strap.append(Vector2(x, TOP + _sag(x - middle)))
	_sheet.draw_polyline(strap, Color(0.20, 0.12, 0.07), 14.0, true)
	_sheet.draw_polyline(strap, Color(0.50, 0.31, 0.17), 9.0, true)
	for i: int in _gear.owned.size():
		var hangs: Vector2 = _hook(i)
		_sheet.draw_circle(hangs, 6.0, Ink.GOLD if i == selected else Color(0.72, 0.62, 0.42), true, -1.0, true)
		_sheet.draw_line(hangs, hangs + Vector2(0, 30.0), Color(0.50, 0.31, 0.17), 3.0, true)
	GearDrawing.facts(_sheet, _gear.owned[selected], Vector2(middle, view.y - 158.0))


func _draw_things() -> void:
	if _gear == null or _pictures == null:
		return
	for i: int in _gear.owned.size():
		var away: float = absf(_around(i - _at))
		var near: float = clampf(1.0 - away, 0.0, 1.0)
		var light: float = lerpf(0.84, 1.0, near)
		GearDrawing.thing(_things, _pictures, _gear.owned[i], _hook(i) + Vector2(0, 100.0 + 38.0 * near), lerpf(small, large, near), Color(light, light, light, clampf(_gear.owned.size() * 0.5 + 0.3 - away, 0.0, 1.0)))


## The strap has no end: as much hangs left of the chosen thing as right of it.
func _around(steps: float) -> float:
	var half: float = _gear.owned.size() * 0.5
	return wrapf(steps, -half, half)


func _hook(i: int) -> Vector2:
	var steps: float = _around(i - _at)
	# The chosen thing is broad and pushes the others away a little.
	var aside: float = steps * gap + clampf(steps, -1.0, 1.0) * (large - small) * 0.4
	return Vector2(_sheet.size.x * 0.5 + aside, TOP + _sag(aside))


## A dark band across the picture, from one strength to the other.
func _shade(from: float, to: float, strong: float, then: float) -> void:
	var wide: float = _sheet.size.x
	var above := Color(Ink.DARK, strong)
	var below := Color(Ink.DARK, then)
	_sheet.draw_polygon([Vector2(0, from), Vector2(wide, from), Vector2(wide, to), Vector2(0, to)], [above, above, below, below])


## A strap hangs through a little in the middle.
func _sag(from_middle: float) -> float:
	return 22.0 - 0.00003 * from_middle * from_middle
