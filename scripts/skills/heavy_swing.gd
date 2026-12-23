class_name HeavySwing
extends RefCounted
## Swing of a heavy tool with both hands: hold the key to lift it, let go to
## strike. At the top the weight stands still for a moment; who lets go then
## strikes with all of it. Too early is only a tap, too late the arms tire.

enum State {REST, LIFT, STRIKE, STUCK}

## Seconds from the start of the lift to the top, and how long it stands there.
var top_after: float = 0.60
var top_lasts: float = 0.24
var strike_seconds: float = 0.15
var stuck_seconds: float = 0.24

var state: State = State.REST
## Of the last blow, 0-1.25; good = let go at the top.
var power: float = 0.0
var good: bool = false
## Good blows one after the other.
var in_a_row: int = 0
var _time: float = 0.0
var _since: float = 9.0
var _pose := Transform3D.IDENTITY
var _has_pose: bool = false


func busy() -> bool:
	return state != State.REST


## wants = the key is held now. True in the moment of the impact.
func advance(delta: float, wants: bool, may_start: bool) -> bool:
	_time += delta
	_since += delta
	match state:
		State.REST:
			if wants and may_start:
				_go(State.LIFT)
		State.LIFT:
			if not wants:
				_weigh()
				_go(State.STRIKE)
		State.STRIKE:
			if _time >= strike_seconds:
				_go(State.STUCK)
				_since = 0.0
				return true
		State.STUCK:
			if _time >= stuck_seconds:
				_go(State.LIFT if wants and may_start else State.REST)
	return false


func stop() -> void:
	state = State.REST


func _go(to: State) -> void:
	state = to
	_time = 0.0


func _weigh() -> void:
	var late: float = _time - top_after
	good = late >= -0.06 and late <= top_lasts
	if good:
		in_a_row = in_a_row + 1 if _since < 2.6 else 1
		power = 1.0 + 0.05 * minf(in_a_row - 1.0, 5.0)
	else:
		in_a_row = 0
		power = lerpf(0.12, 0.62, clampf(_time / top_after, 0.0, 1.0)) if late < 0.0 else maxf(0.75 - (late - top_lasts) * 0.4, 0.35)


## Radius of the ring that closes when the tool is at the top, below 0 = none.
func ring() -> float:
	if state != State.LIFT:
		return -1.0
	if _time < top_after:
		return lerpf(52.0, 7.0, _time / top_after)
	return 6.0 if _time < top_after + top_lasts else minf(6.0 + (_time - top_after - top_lasts) * 26.0, 30.0)


func at_top() -> bool:
	return state == State.LIFT and _time >= top_after - 0.02 and _time <= top_after + top_lasts


## 0 = in the wood, 1 = lifted.
func up() -> float:
	match state:
		State.LIFT:
			return smoothstep(0.0, top_after, _time)
		State.STRIKE:
			return 1.0 - pow(clampf(_time / strike_seconds, 0.0, 1.0), 2.0)
	return 0.0


## The tool in the space of the figure: at rest, hit, lifted, and half way down.
func pose(delta: float, rest: Transform3D, hit: Transform3D, lifted: Transform3D, between: Transform3D) -> Transform3D:
	var goal: Transform3D = rest
	var speed: float = 9.0
	match state:
		State.LIFT:
			goal = lifted
			speed = lerpf(4.0, 9.0, clampf(_time / top_after, 0.0, 1.0))
			if _time > top_after + top_lasts:
				goal.origin += Vector3(sin(_time * 31.0), cos(_time * 27.0), 0) * 0.008 * minf(_time - top_after - top_lasts, 1.5)
		State.STRIKE:
			var s: float = pow(clampf(_time / strike_seconds, 0.0, 1.0), 1.7)
			_pose = _mix(_mix(lifted, between, s), _mix(between, hit, s), s)
			return _pose
		State.STUCK:
			_pose = hit
			return _pose
	if not _has_pose:
		_has_pose = true
		_pose = rest
	_pose = _mix(_pose, goal, 1.0 - exp(-speed * delta))
	return _pose


static func _mix(a: Transform3D, b: Transform3D, t: float) -> Transform3D:
	return a.interpolate_with(b, t)
