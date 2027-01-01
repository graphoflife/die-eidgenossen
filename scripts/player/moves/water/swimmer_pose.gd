class_name SwimmerPose
extends RefCounted
## The body of the Swimmer: crawl, treading water, gliding with the kick of a
## dolphin, leaping. Everything is a curve over the beat of the stroke.

var yaw: float = 0.0
## Radians upwards.
var climb: float = 0.0

## 0 = arms ahead under water, 1 = along the body.
var arms_back: float = 0.0
## How far the hips wave.
var wave: float = 1.0
## Turned over in the air, radians.
var flip: float = 0.0

var _swims: Swimmer
var _pose: GivenPose
var _beat: float = 0.0
var _roll: float = 0.0
var _spin: float = 0.0
## 0 = rests, 1 = swims; 0 = crawl, 1 = arms ahead under water or in the air.
var _works: float = 0.0
var _glides: float = 0.0


func _init(swimmer: Swimmer) -> void:
	_swims = swimmer
	_pose = swimmer.motion.given
	_pose.plain()
	yaw = swimmer.figure.global_rotation.y


func ahead() -> Vector3:
	return Vector3(-sin(yaw) * cos(climb), sin(climb), -cos(yaw) * cos(climb))


## Once round the long axis.
func spin() -> void:
	if _swims.at == Swimmer.At.UNDER:
		_spin = TAU


func show(delta: float) -> void:
	var v: Vector3 = _swims.player.velocity
	var flat := Vector3(v.x, 0, v.z)
	var on_top: bool = _swims.at == Swimmer.At.SURFACE
	var going: float = flat.length() if on_top else v.length()
	_works = lerpf(_works, smoothstep(0.5, 2.2, going), 1.0 - exp(-8.0 * delta))
	_glides = lerpf(_glides, 0.0 if on_top else 1.0, 1.0 - exp(-9.0 * delta))
	var before: float = yaw
	if flat.length() > 0.5:
		yaw = lerp_angle(yaw, atan2(-v.x, -v.z), 1.0 - exp(-12.0 * delta))
	var goal: float = lerpf(1.25, 0.05, _works)
	if not on_top:
		# Close above the bed the body lies, or its legs would go into it.
		goal = lerpf(lerpf(0.0, 0.55, smoothstep(0.1, 1.0, _swims.above_bed())), asin(clampf(v.y / maxf(going, 0.1), -1.0, 1.0)), _works)
	climb = lerpf(climb, clampf(goal, -1.4, 1.4), 1.0 - exp(-10.0 * delta))
	var turns: float = angle_difference(before, yaw) / maxf(delta, 0.001)
	_roll = lerpf(_roll, clampf(turns * 0.16, -0.8, 0.8), 1.0 - exp(-6.0 * delta))
	_spin = maxf(_spin - TAU * delta / 0.5, 0.0)
	var arms: int = floori(_beat * 2.0)
	_beat += delta * lerpf(0.75, 1.55, smoothstep(2.0, 7.0, going)) * lerpf(0.6, 1.0, _works)
	if floori(_beat * 2.0) != arms and _works * (1.0 - _glides) > 0.5:
		_swims.did.emit(&"stroke")  # the other arm enters the water
	_swims.figure.global_rotation = Vector3(0, yaw, 0)
	_lay()


func _lay() -> void:
	var turn: float = _beat * TAU
	var crawl: float = _works * (1.0 - _glides)
	# The body rolls towards the arm that reaches ahead.
	var rolls: float = _roll + _spin + 0.42 * sin(turn) * crawl
	var body := Quaternion(Vector3.RIGHT, -(PI * 0.5 - climb)) * Quaternion(Vector3.UP, rolls)
	body *= Quaternion(Vector3.RIGHT, 0.13 * wave * sin(turn * 1.6) * _works * _glides - flip)
	_pose.turn = body
	# At rest on the surface only the head looks out.
	var upright: float = (1.0 - _works) * (1.0 - _glides)
	_pose.hips = Vector3(0, Swimmer.MIDDLE + 0.02, 0) + (body * Vector3(0, -0.24, 0)).lerp(Vector3(0, -0.56, 0), upright)
	_pose.curl = lerpf(lerpf(9.0, -4.0, _works), -9.0 * wave * sin(turn * 1.6 - 0.9), _glides * _works)
	_pose.head = lerpf(lerpf(4.0, -40.0, _works), -26.0, _glides)
	# A breath to the side with every second pull.
	_pose.look = 0.75 * pow(maxf(sin(turn * 0.5), 0.0), 6.0) * crawl
	_pose.closed = 0.08
	var chest: Vector3 = _pose.hips + body * Vector3(0, 0.44, 0)
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		_arm(i, side, chest, body, turn + (PI if i == 0 else 0.0))
		_leg(i, side, body, turn)


func _arm(i: int, side: float, chest: Vector3, body: Quaternion, round_about: float) -> void:
	var up: float = maxf(-sin(round_about), 0.0)
	# Ahead, down through the water, back to the hip, and over it again.
	var pull := Vector3(side * (0.15 + 0.15 * up), 0.20 + 0.50 * cos(round_about), -0.46 * maxf(sin(round_about), 0.0) + 0.30 * up)
	var scull := Vector3(side * (0.44 + 0.10 * sin(_beat * 5.0)), 0.02 + 0.05 * cos(_beat * 5.0), -0.24)
	var glide := Vector3(side * 0.07, 0.70, -0.05 + 0.04 * sin(_beat * TAU * 1.6 + 0.8))
	glide = glide.lerp(Vector3(side * 0.235, -0.53, 0.02), arms_back)
	var drift := Vector3(side * (0.46 + 0.05 * sin(_beat * 4.0)), 0.14, -0.22)
	_pose.hands[i] = chest + body * scull.lerp(pull, _works).lerp(drift.lerp(glide, _works), _glides)
	_pose.elbows[i] = body * Vector3(side, -0.1, lerpf(0.25, 1.1, up * _works * (1.0 - _glides)))


func _leg(i: int, side: float, body: Quaternion, turn: float) -> void:
	var flutter: float = 0.11 * sin(turn * 3.0 + (PI if i == 0 else 0.0))
	var kick: float = 0.17 * wave * sin(turn * 1.6 - 1.9)
	var pedal: float = _beat * 6.0 + (PI if i == 0 else 0.0)
	var swims := Vector3(side * 0.075, -0.80, lerpf(flutter, kick, _glides))
	var rests := Vector3(side * 0.17, -0.66 + 0.09 * sin(pedal), -0.06 + 0.15 * cos(pedal))
	_pose.ankles[i] = _pose.hips + body * rests.lerp(swims, _works)
	_pose.tilts[i] = -(PI * 0.5 - climb) - lerpf(0.35, 0.95, _works)
	_pose.yaws[i] = 0.0
	_pose.toes[i] = 0.0
