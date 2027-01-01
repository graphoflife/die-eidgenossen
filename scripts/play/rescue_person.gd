class_name RescuePerson
extends Node3D
## Somebody who sits hurt where nobody can climb, waves when help comes near,
## hangs on the rope of a Winch, sits in the cabin and walks off at the end.

enum State {WAITS, HANGS, INSIDE, WALKS}

## From here on they see the helicopter, metres.
@export var sees: float = 90.0
@export var walks: float = 1.3

## So far before the breast the rope hangs, metres.
const ROPE_AHEAD: float = 0.27

var figure := Figure.new()
var state: State = State.WAITS

var _at: Transform3D
var _seat := Callable()
var _to := Vector3.ZERO
var _clock: float = 0.0
## How far the legs trail behind and aside, radians, in the person's own space: x back, y to the right.
var _swing := Vector2.ZERO
var _swing_goes := Vector2.ZERO
var _was := Vector3.ZERO
## The strap under the arms, held by the hook.
var _sling := MeshInstance3D.new()
var _went := Vector3.ZERO
var _smoke := CPUParticles3D.new()


func _init() -> void:
	var look := FigureLook.new()
	look.armed = false
	look.feather = false
	look.has_cloak = false
	look.garment = FigureLook.Garment.JACKET
	look.headwear = FigureLook.Headwear.KNIT_CAP
	look.main_color = Color(0.62, 0.10, 0.06)
	look.hat_color = Color(0.70, 0.45, 0.05)
	look.hose_left = Color(0.10, 0.12, 0.16)
	look.hose_right = look.hose_left
	look.face = &"man_3"
	figure.look = look
	add_child(figure)
	var strap := TorusMesh.new()
	strap.inner_radius = 0.185
	strap.outer_radius = 0.205
	_sling.mesh = strap
	_sling.material_override = CarBody._stuff(Color(0.95, 0.70, 0.05), 0.8, 0.0)
	# Wide around the back, up to the hook in front.
	_sling.position = Vector3(0, 1.255, -0.085)
	_sling.rotation.x = -0.30
	_sling.scale = Vector3(1.05, 2.2, 1.0)
	_sling.hide()
	add_child(_sling)
	for part: Node in [figure, _sling]:
		Smooth.off(part)


func _ready() -> void:
	figure.motion.has_sword = false
	_at = global_transform
	_signal_smoke()
	wait()


## Back to where they fell.
func wait() -> void:
	state = State.WAITS
	_sling.hide()
	global_transform = _at
	visible = true
	_smoke.emitting = true
	add_to_group(Winch.WAITING)


## The rope says where, every frame; the hook sits at the breast.
func hang(at: Vector3, yaw: float) -> void:
	var begins: bool = false
	if state != State.HANGS:
		state = State.HANGS
		_sling.show()
		_smoke.emitting = false
		_was = at
		_went = Vector3.ZERO
		_swing = Vector2.ZERO
		_swing_goes = Vector2.ZERO
		# The rope moves it in the beat of the physics; everything else in the beat of the screen.
		Smooth.on(self)
		begins = true
	rotation = Vector3(0, yaw + 0.35 * sin(_clock * 0.6), 0)
	# The hook sits before the breast, the rope runs up past the face.
	global_position = at + Vector3.DOWN * 1.32 + global_basis.z * ROPE_AHEAD
	if begins:
		Smooth.jump(self)
	_trail(at, get_physics_process_delta_time())


## The body hangs as a heavy thing on a spring: it stays behind when the rope pulls, and swings on after it.
func _trail(at: Vector3, delta: float) -> void:
	var goes: Vector3 = (at - _was) / delta
	_was = at
	_went = _went.lerp(goes, 1.0 - exp(-8.0 * delta))
	var own: Vector3 = global_basis.inverse() * _went
	var goal := Vector2(-own.z, -own.x) * 0.075
	_swing_goes += ((goal.limit_length(0.65) - _swing) * 11.0 - _swing_goes * 1.5) * delta
	_swing += _swing_goes * delta


## seat: Callable that gives the place on the bench, Transform3D.
func sit_in(seat: Callable) -> void:
	state = State.INSIDE
	Smooth.off(self)
	_sling.hide()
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


## Both hands at the rope over the hook; hips and legs trail behind.
func _dangle() -> void:
	var pose: GivenPose = _pose()
	var idle: float = sin(_clock * 1.7)
	var back: float = _swing.x + 0.05 * idle
	var aside: float = _swing.y + 0.03 * sin(_clock * 1.1)
	# The breast stays at the sling, everything below swings around it.
	var sling := Vector3(0, 1.30, -0.05)
	pose.hips = sling + Basis(Vector3.BACK, aside * 0.6) * Basis(Vector3.RIGHT, -back * 0.6 - 0.10) * Vector3(0, -0.40, 0.07)
	pose.turn = Quaternion(Vector3.BACK, aside * 0.6) * Quaternion(Vector3.RIGHT, -back * 0.6 - 0.12)
	pose.curl = 6.0
	pose.head = 10.0 - 20.0 * back
	pose.look = 0.25 * sin(_clock * 0.5)
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		# The hurt leg hangs straight, the other knee is drawn up a little; each comes a moment later.
		var late: float = 0.06 * sin(_clock * 1.7 - 0.9 - i * 1.3)
		var long: float = 0.80 if i == 0 else 0.66
		var way := Basis(Vector3.BACK, aside * 1.2) * Basis(Vector3.RIGHT, -back * 1.5 - late) * Vector3(side * 0.10, -long, -0.02 if i == 0 else 0.10)
		pose.ankles[i] = pose.hips + way
		pose.tilts[i] = -0.75 - 0.3 * back
		pose.hands[i] = Vector3(side * 0.012, 1.79 if i == 1 else 1.66, -ROPE_AHEAD + 0.01)
		pose.elbows[i] = Vector3(side * 0.75, -0.75, 0.10)
	pose.closed = 1.0


func _sit_there() -> void:
	var pose: GivenPose = _pose()
	pose.hips = Vector3(0, 1.08, 0.0)
	pose.turn = Quaternion(Vector3.RIGHT, 0.12)
	pose.ankles[0] = Vector3(-0.12, 0.84, -0.48)
	pose.ankles[1] = Vector3(0.12, 0.84, -0.48)
	pose.elbows[0] = Vector3(-0.8, -0.6, 0.5)
	pose.elbows[1] = Vector3(0.8, -0.6, 0.5)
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
