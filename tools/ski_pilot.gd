class_name SkiPilot
extends Node
## Steers AlpineSkiing down any line by the pad's own events, for tests and
## pictures. Not part of the game.

## func(metres down) -> Vector2, and the inverse.
var middle: Callable = PisteSlope.middle
var way: AlpineSkiing
var tuck: float = 1.0
## Metres down where it taps the pre-jump.
var taps: Array[float] = []
## Aims for these places [down, aside]; empty = the middle.
var gates: Array[Vector2] = []
var on: bool = true

var _tapped: float = -1.0


func _process(_delta: float) -> void:
	if not on or not is_instance_valid(way) or way.state != AlpineSkiing.State.RIDE:
		return
	var r: SkiRun = way.run
	var down: float = r.body.z - PisteSlope.TOP.y
	var fast: float = r.speed()
	var goal: Vector2 = _aim_at(down + 7.0 + fast * 0.62)
	var to := Vector2(goal.x - r.body.x, goal.y - r.body.z)
	var v := Vector2(r.velocity.x, r.velocity.z)
	if v.length() < 1.0:
		v = Vector2(-sin(r.yaw), -cos(r.yaw))
	var need: float = 2.0 * fast * fast * sin(v.angle_to(to)) / to.length()
	var pull: Vector3 = Vector3.DOWN * SkiRun.G - r.normal * Vector3.DOWN.dot(r.normal) * SkiRun.G
	var want: float = atan(need / 9.2) / (r.most_edge * lerpf(1.0, 0.72, r.tuck))
	if pull == Vector3.ZERO:
		want = 0.0
	send(JOY_AXIS_LEFT_X, clampf(signf(want) * pow(absf(want), 0.8), -1.0, 1.0))
	send(JOY_AXIS_TRIGGER_RIGHT, tuck if absf(want) < 0.75 else 0.0)
	for at: float in taps:
		if _tapped != at and down > at and down < at + 4.0:
			_tapped = at
			button(JOY_BUTTON_A, true)
			get_tree().create_timer(0.1).timeout.connect(button.bind(JOY_BUTTON_A, false))


func _aim_at(down: float) -> Vector2:
	var aside: float = 0.0
	for i: int in gates.size() - 1:
		if down >= gates[i].x and down < gates[i + 1].x:
			var t: float = inverse_lerp(gates[i].x, gates[i + 1].x, down)
			aside = lerpf(gates[i].y, gates[i + 1].y, t * t * (3.0 - 2.0 * t))
	return (middle.call(down) as Vector2) + PisteRibbon.side_at(middle, down) * aside


static func send(axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	Input.parse_input_event(event)


static func button(which: JoyButton, pressed: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = which
	event.pressed = pressed
	Input.parse_input_event(event)


static func let_go() -> void:
	for axis: JoyAxis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
		send(axis, 0.0)
	button(JOY_BUTTON_A, false)
