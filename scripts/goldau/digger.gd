class_name Digger
extends Node3D
## Somebody who digs in the debris: a few spades of earth, then a long rest
## with both hands on the handle. The figure looks along -z.

const REACH: float = 130.0
const SMOOTH_REACH: float = 14.0
const SELDOM: int = 5
## Seconds for one spade of earth, how many in a row, and how long the rests are.
const DIG_SECONDS: float = 4.6
const IN_A_ROW: int = 4
const REST_SECONDS := Vector2(9.0, 20.0)
const LONG: float = 1.16
## The lower hand holds so far below the upper one.
const APART: float = 0.52

## Share of the time; height of the hips, their pitch and the bend of the back
## in degrees; tip and top of the spade: aside, up, ahead.
const KEYS: Array[Array] = [
	[0.00, 0.90, 6, 10, 0.05, 0.04, 0.55, 0.02, 1.14, 0.32],
	[0.22, 0.86, 16, 16, 0.05, -0.17, 0.60, 0.02, 0.94, 0.36],
	[0.42, 0.80, 27, 22, 0.05, -0.02, 0.78, 0.02, 0.76, 0.10],
	[0.58, 0.86, 15, 15, 0.10, 0.34, 1.02, 0.04, 0.84, 0.12],
	[0.72, 0.88, 12, 13, 0.85, 0.40, 0.80, 0.10, 0.88, 0.14],
	[0.86, 0.90, 8, 11, 0.30, 0.25, 0.75, 0.04, 1.02, 0.26],
	[1.00, 0.90, 6, 10, 0.05, 0.04, 0.55, 0.02, 1.14, 0.32],
]
const RESTING: Array[float] = [0.905, 3, 8, 0.03, 0.0, 0.42, 0.0, 1.13, 0.33]

var look: FigureLook
var from_hour: float = 7.0
var until_hour: float = 18.5

var _figure := Figure.new()
var _talker: Talker
var _spade := Node3D.new()
var _time: float = 0.0
var _rest: float = 5.0
var _rested: float = 1.0
var _skipped: float = 0.0
var _picture: int = 0


func _ready() -> void:
	_figure.look = look
	_figure.animate_itself = false
	add_child(_figure)
	_talker = Talker.give(_figure, &"digger")
	_figure.motion.act = &"given"
	_figure.motion.act_time = 1.0
	_figure.motion.gestures = false
	_figure.motion.grip_weight = Vector2.ONE
	_draw_spade()
	add_child(_spade)
	_rest = randf_range(1.0, 6.0)
	visible = false


## A wooden spade with an iron edge; +y runs from the tip to the top.
func _draw_spade() -> void:
	var sketch := MeshSketch.new()
	sketch.stick(Vector3(0, 0.26, 0), Vector3(0, LONG, 0), 0.019, 0.017, 7, BuildingParts.CUT_WOOD)
	sketch.stick(Vector3(-0.06, LONG, 0), Vector3(0.06, LONG, 0), 0.017, 0.017, 6, BuildingParts.CUT_WOOD)
	sketch.box(Vector3(0, 0.20, 0), Vector3(0.18, 0.20, 0.022), BuildingParts.PLANK)
	sketch.box(Vector3(0, 0.055, 0), Vector3(0.185, 0.11, 0.012), Color(0.060, 0.058, 0.056, 0.0))
	BuildingParts.add_mesh(_spade, sketch)


func _process(delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var far: float = camera.global_position.distance_to(global_position)
	var hour: float = DayClock.april_hour()
	visible = far < REACH and hour > from_hour and hour < until_hour and Weather.current.precipitation < 0.5
	_skipped += delta
	_picture += 1
	if not visible or (far > SMOOTH_REACH and _picture % SELDOM != 0):
		return
	_figure.set_near(far < SMOOTH_REACH, far < SMOOTH_REACH * 2.0)
	_figure.motion.simple = far > SMOOTH_REACH
	if _talker.is_busy() and _rest > 0.0:
		_rest = maxf(_rest, 1.5)
	_dig(minf(_skipped, 0.25))
	_talker.pose(minf(_skipped, 0.25))
	_figure.animate(minf(_skipped, 0.25))
	_skipped = 0.0


func _dig(delta: float) -> void:
	if _rest > 0.0:
		_rest -= delta
	else:
		_time += delta / DIG_SECONDS
		if _time >= IN_A_ROW:
			_time = 0.0
			_rest = randf_range(REST_SECONDS.x, REST_SECONDS.y)
	_rested = move_toward(_rested, 1.0 if _rest > 0.6 else 0.0, delta * 1.1)
	var now: PackedFloat32Array = FigureActs._keys(KEYS, fposmod(_time, 1.0))
	var calm: float = smoothstep(0.0, 1.0, _rested)
	for i: int in now.size():
		now[i] = lerpf(now[i], RESTING[i], calm)
	var top := Vector3(now[6], now[7], -now[8])
	var up: Vector3 = (top - Vector3(now[3], now[4], -now[5])).normalized()
	var across: Vector3 = up.cross(Vector3.FORWARD).normalized() if absf(up.z) < 0.98 else Vector3.RIGHT
	var turn := Basis(across, up, across.cross(up))
	_spade.transform = Transform3D(turn, top - up * LONG)
	var lower: float = lerpf(APART, 0.10, calm)
	_figure.motion.grips = [Transform3D(turn, top - up * lower), Transform3D(turn, top - up * 0.05)]
	var it: GivenPose = _figure.motion.given
	it.plain()
	it.hips = Vector3(0.0, now[0], 0.03 + now[1] * 0.004)
	it.turn = Quaternion(Vector3.RIGHT, -deg_to_rad(now[1]))
	it.curl = now[2]
	it.head = lerpf(16.0, 6.0 + 4.0 * sin(_figure.motion.time * 0.3), calm)
	it.ankles = [Vector3(-0.13, FigureFeet.ANKLE, -0.10), Vector3(0.13, FigureFeet.ANKLE, 0.10)]
