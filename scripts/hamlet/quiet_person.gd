class_name QuietPerson
extends Node3D
## Somebody who stays in one place: sits, or stands with folded hands. The feet
## are at the origin, the figure looks along -z. Only there at certain hours.

enum Pose { SIT, FOLDED_HANDS }

const REACH: float = 130.0
const SMOOTH_REACH: float = 14.0
## Further away only every so many pictures.
const SELDOM: int = 5

var look: FigureLook
var pose: Pose = Pose.SIT
var seat_height: float = 0.42
var from_hour: float = 7.0
var until_hour: float = 19.0
## How far the head is bent while standing, degrees.
var bowed: float = 24.0
## What to turn to: a fire or a cross, in the world; INF = straight ahead.
var watches := Vector3.INF
## 0-1, set by whoever leads a talk.
var talks: float = 0.0
## Where the head turns while listening, in the world; INF = as `watches`.
var listens_to := Vector3.INF
## What they are called in the lines, see docs/TALK.md; &"" = nobody can speak to them.
var trade: StringName = &"quiet"

var _talker: Talker

var _figure := Figure.new()
var _seat := RestPose.new()
var _change: float = 6.0
var _skipped: float = 0.0
var _picture: int = 0


func _ready() -> void:
	_figure.look = look
	_figure.animate_itself = false
	_figure.motion_seed = 7 + absi(hash(position)) % 900
	add_child(_figure)
	if trade != &"":
		_talker = Talker.give(_figure, trade)
	var motion: FigureMotion = _figure.motion
	motion.gestures = false
	if pose == Pose.SIT:
		_seat.seat = seat_height / look.height
		_seat.down = 1.0
		motion.seated = _seat
		motion.act = &"rest"
	else:
		motion.act = &"given"
	motion.act_time = 1.0
	_figure.visible = false


## Null when nobody can speak to them.
func talker() -> Talker:
	return _talker


func is_here() -> bool:
	return _figure.visible


func _process(delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var far: float = camera.global_position.distance_to(global_position)
	var hour: float = DayClock.april_hour()
	_figure.visible = far < REACH and hour > from_hour and hour < until_hour and Weather.current.precipitation < 0.7
	_skipped += delta
	_picture += 1
	if not _figure.visible or (far > SMOOTH_REACH and _picture % SELDOM != 0):
		return
	_figure.set_near(far < SMOOTH_REACH, far < SMOOTH_REACH * 2.0)
	_figure.motion.simple = far > SMOOTH_REACH
	if pose == Pose.SIT:
		_sit(_skipped)
	else:
		_stand()
		_turn_body(minf(_skipped, 0.25))
	if _talker != null:
		_talker.pose(minf(_skipped, 0.25))
	_figure.animate(minf(_skipped, 0.25))
	_skipped = 0.0


## Whoever stands turns to the one they talk with, and back again.
func _turn_body(delta: float) -> void:
	if _talker == null:
		return
	var goal: float = wrapf(_talker.turn_to_partner(global_position) - global_rotation.y, -PI, PI) if _talker.is_busy() else 0.0
	_figure.rotation.y = lerp_angle(_figure.rotation.y, goal, 1.0 - exp(-4.0 * delta))


func _toward(point: Vector3) -> Vector2:
	var there: Vector3 = to_local(point)
	return Vector2(clampf(atan2(-there.x, -there.z), -1.2, 1.2), clampf(atan2(there.y - 1.1, Vector2(there.x, there.z).length()), -0.5, 0.4))


func _sit(delta: float) -> void:
	var motion: FigureMotion = _figure.motion
	motion.talking = talks
	if watches != Vector3.INF:
		_seat.toward_fire = _toward(watches).x
	var goal: Vector3 = listens_to if listens_to != Vector3.INF else watches
	motion.look_at = _toward(goal) if goal != Vector3.INF else Vector2(0.0, -0.25)
	motion.look_weight = 1.0
	_change -= delta
	if talks > 0.5:
		_seat.change(&"tell")
		_change = 3.0
	elif _change < 0.0:
		_change = randf_range(12.0, 26.0)
		_seat.change(([&"elbows", &"calm", &"warm"] if watches != Vector3.INF else [&"elbows", &"calm"]).pick_random())


func _stand() -> void:
	var it: GivenPose = _figure.motion.given
	var breath: float = sin(_figure.motion.time * 1.3)
	it.plain()
	it.hips = Vector3(0.012 * sin(_figure.motion.time * 0.23), 0.905, 0.01)
	it.curl = 7.0 + 0.4 * breath
	it.head = bowed + 3.0 * sin(_figure.motion.time * 0.17)
	if _talker != null:
		it.head *= 1.0 - _talker.held
	it.closed = 0.45
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		it.ankles[i] = Vector3(side * 0.09, FigureFeet.ANKLE, 0.0)
		it.hands[i] = Vector3(side * 0.035, 1.02 + 0.004 * breath, -0.25 - 0.02 * side)
		it.elbows[i] = Vector3(side, -0.7, 0.35)
