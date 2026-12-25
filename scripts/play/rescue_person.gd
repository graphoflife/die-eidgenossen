class_name RescuePerson
extends Node3D
## Somebody who sits hurt where nobody can climb, waves when help comes near,
## hangs on the rope of a Winch, sits in the cabin and walks off at the end.

enum State {WAITS, HANGS, INSIDE, WALKS}

## From here on they see the helicopter, metres.
@export var sees: float = 90.0
@export var walks: float = 1.3

var figure := Figure.new()
var state: State = State.WAITS

var _at: Transform3D
var _seat := Callable()
var _to := Vector3.ZERO
var _clock: float = 0.0
var _smoke := CPUParticles3D.new()


func _init() -> void:
	var look := FigureLook.new()
	look.armed = false
	look.feather = false
	look.has_cloak = false
	look.slashed_sleeves = false
	look.garment = FigureLook.Garment.JACKET
	look.headwear = FigureLook.Headwear.KNIT_CAP
	look.main_color = Color(0.62, 0.10, 0.06)
	look.hat_color = Color(0.70, 0.45, 0.05)
	look.hose_left = Color(0.10, 0.12, 0.16)
	look.hose_right = look.hose_left
	look.face = &"man_3"
	figure.look = look
	add_child(figure)


func _ready() -> void:
	figure.motion.has_sword = false
	_at = global_transform
	_signal_smoke()
	wait()


## Back to where they fell.
func wait() -> void:
	state = State.WAITS
	global_transform = _at
	visible = true
	_smoke.emitting = true
	add_to_group(Winch.WAITING)


## The rope says where, every frame; the hook sits at the breast.
func hang(at: Vector3, yaw: float) -> void:
	if state != State.HANGS:
		state = State.HANGS
		_smoke.emitting = false
	global_position = at + Vector3.DOWN * 1.32
	rotation = Vector3(0, yaw + 0.5 * sin(_clock * 0.7), 0)


## seat: Callable that gives the place on the bench, Transform3D.
func sit_in(seat: Callable) -> void:
	state = State.INSIDE
	_seat = seat


func walk_to(from: Vector3, to: Vector3) -> void:
	state = State.WALKS
	global_position = from
	_to = to
	figure.motion.act = &""


func _process(delta: float) -> void:
	_clock += delta
	match state:
		State.WAITS:
			_wait_there()
		State.HANGS:
			_dangle()
		State.INSIDE:
			if _seat.is_valid():
				global_transform = _seat.call()
				_sit_there()
		State.WALKS:
			_walk(delta)


func _pose() -> GivenPose:
	figure.motion.act = &"given"
	var pose: GivenPose = figure.motion.given
	pose.plain()
	return pose


## On the ground, one leg stretched, holding the knee; one arm waves.
func _wait_there() -> void:
	var pose: GivenPose = _pose()
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	var far: float = player.global_position.distance_to(global_position) if player != null else INF
	var waves: float = smoothstep(sees, sees * 0.7, far)
	pose.hips = Vector3(0, 0.15, 0.1)
	pose.turn = Quaternion(Vector3.RIGHT, 0.22)
	pose.curl = 8.0
	pose.head = -14.0 * waves
	pose.ankles[0] = Vector3(-0.16, 0.09, -0.78)
	pose.tilts[0] = 1.1
	pose.ankles[1] = Vector3(0.17, 0.09, -0.36)
	pose.hands[0] = Vector3(-0.15, 0.24, -0.34)
	var swing: float = sin(_clock * 6.5)
	pose.hands[1] = Vector3(0.24, 0.30, -0.30).lerp(Vector3(0.34 + 0.20 * swing, 1.14 - 0.05 * absf(swing), -0.12), waves)
	pose.closed = lerpf(0.4, 0.05, waves)
	if waves < 0.1:
		figure.feel(&"pain", 0.45)


func _dangle() -> void:
	var pose: GivenPose = _pose()
	var sways: float = sin(_clock * 1.9)
	pose.hips = Vector3(0, 0.92, 0.06)
	pose.turn = Quaternion(Vector3.RIGHT, 0.12)
	pose.curl = 10.0
	pose.head = 12.0
	pose.ankles[0] = Vector3(-0.10, 0.18, -0.06 + 0.05 * sways)
	pose.ankles[1] = Vector3(0.10, 0.22, 0.04 - 0.05 * sways)
	pose.tilts[0] = -0.5
	pose.tilts[1] = -0.5
	pose.hands[0] = Vector3(-0.05, 1.46, -0.16)
	pose.hands[1] = Vector3(0.05, 1.38, -0.16)
	pose.closed = 0.95


func _sit_there() -> void:
	var pose: GivenPose = _pose()
	pose.hips = Vector3(0, 1.08, 0.0)
	pose.turn = Quaternion(Vector3.RIGHT, 0.12)
	pose.ankles[0] = Vector3(-0.12, 0.84, -0.48)
	pose.ankles[1] = Vector3(0.12, 0.84, -0.48)
	pose.hands[0] = Vector3(-0.14, 1.18, -0.36)
	pose.hands[1] = Vector3(0.14, 1.18, -0.36)
	figure.feel(&"glad", 0.5)


func _walk(delta: float) -> void:
	var to: Vector3 = _to - global_position
	to.y = 0.0
	var goes := Vector3.ZERO
	if to.length() > 0.15:
		goes = to.normalized() * minf(walks, to.length() * 3.0)
		rotation = Vector3(0, lerp_angle(rotation.y, atan2(-to.x, -to.z), 1.0 - exp(-6.0 * delta)), 0)
		global_position += goes * delta
	figure.motion.velocity = goes


## Orange smoke, so that one finds the place from far away.
func _signal_smoke() -> void:
	_smoke.amount = 130
	_smoke.lifetime = 5.0
	_smoke.direction = Vector3.UP
	_smoke.spread = 9.0
	_smoke.initial_velocity_min = 2.0
	_smoke.initial_velocity_max = 3.4
	_smoke.gravity = Vector3(0.7, 0.25, 0.3)
	_smoke.scale_amount_min = 0.8
	_smoke.scale_amount_max = 1.6
	var grows := Curve.new()
	grows.max_value = 4.0
	grows.add_point(Vector2(0, 0.45))
	grows.add_point(Vector2(1, 3.2))
	_smoke.scale_amount_curve = grows
	var tones := Gradient.new()
	tones.set_color(0, Color(1.0, 0.36, 0.06, 0.55))
	tones.set_color(1, Color(1.0, 0.55, 0.25, 0.0))
	_smoke.color_ramp = tones
	_smoke.mesh = SmokePuff.soft_ball(1.0)
	_smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_smoke.position = Vector3(-2.2, 0.1, 0.6)
	add_child(_smoke)
