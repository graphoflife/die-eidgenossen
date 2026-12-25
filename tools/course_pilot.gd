class_name CoursePilot
extends Node
## Steers AlpineSkiing down a SkiCourse by the pad's own events and brakes in time
## for the bends, as a careful skier would. For tests and pictures, not part of the game.

## Side pull that it dares in a bend, m/s2, and how far ahead it thinks, metres.
const DARES: float = 7.5
const LOOKS: float = 110.0
const BRAKES_WITH: float = 4.5

var course: SkiCourse
var way: AlpineSkiing
var tuck: float = 1.0
var on: bool = false
## Gates to go through, as CourseFittings.gates() gives them; empty = down the middle.
var gates: Array[Vector3] = []

## The speed that each bend allows, for every SkiCourse.APART metres.
var _allowed := PackedFloat32Array()


func _process(_delta: float) -> void:
	if not on or not is_instance_valid(way) or way.state != AlpineSkiing.State.RIDE:
		return
	if _allowed.is_empty():
		_think()
	var r: SkiRun = way.run
	var down: float = course.nearest(r.body.x, r.body.z).x
	var fast: float = r.speed()
	var on_to: float = down + 6.0 + fast * 0.55
	var goal: Vector2 = course.middle(on_to)
	var along: Vector2 = course.ahead_at(on_to)
	goal += Vector2(-along.y, along.x) * _aside(on_to)
	var to := Vector2(goal.x - r.body.x, goal.y - r.body.z)
	var v := Vector2(r.velocity.x, r.velocity.z)
	if v.length() < 1.0:
		v = Vector2(-sin(r.yaw), -cos(r.yaw))
	var need: float = 2.0 * fast * fast * sin(v.angle_to(to)) / to.length()
	var want: float = atan(need / 9.2) / (r.most_edge * lerpf(1.0, 0.72, r.tuck))
	var most: float = INF
	for i: int in int(LOOKS / SkiCourse.APART):
		var k: int = int(down / SkiCourse.APART) + i
		if k < _allowed.size():
			most = minf(most, sqrt(_allowed[k] * _allowed[k] + 2.0 * BRAKES_WITH * i * SkiCourse.APART))
	SkiPilot.send(JOY_AXIS_LEFT_X, clampf(signf(want) * pow(absf(want), 0.8), -1.0, 1.0))
	SkiPilot.send(JOY_AXIS_LEFT_Y, -1.0 if fast < 6.0 else 0.0)
	SkiPilot.send(JOY_AXIS_TRIGGER_LEFT, clampf((fast - most) * 0.4, 0.0, 1.0))
	SkiPilot.send(JOY_AXIS_TRIGGER_RIGHT, tuck if absf(want) < 0.75 and fast < most - 2.0 else 0.0)


## How far beside the middle the next gates want one, softly from one to the other.
func _aside(down: float) -> float:
	var before := Vector3.ZERO
	for gate: Vector3 in gates:
		if gate.x > down:
			return lerpf(before.y, gate.y, smoothstep(before.x, gate.x, down))
		before = gate
	return before.y


func _think() -> void:
	for i: int in course.line.size():
		var down: float = i * SkiCourse.APART
		var turn: float = absf(course.ahead_at(down - 8.0).angle_to(course.ahead_at(down + 8.0))) / 16.0
		_allowed.append(minf(sqrt(DARES / maxf(turn, 0.0005)), 60.0))
