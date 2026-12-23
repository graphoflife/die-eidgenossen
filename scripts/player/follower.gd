class_name Follower
extends RefCounted
## A value on a spring: it starts late, swings a little too far and settles.
## Gives joints weight. Up to three numbers at once.

const LONGEST_STEP: float = 1.0 / 90.0

var value := Vector3.ZERO
var speed := Vector3.ZERO
## Swings per second and how quickly they die away (1 = no overshoot).
var rate: float
var damping: float


func _init(p_rate: float, p_damping: float) -> void:
	rate = p_rate
	damping = p_damping


func follow(goal: Vector3, delta: float) -> Vector3:
	if delta > 0.12:  # seen from afar: no time for swinging
		set_to(goal)
		return value
	var left: float = delta
	var stiff: float = pow(TAU * rate, 2.0)
	var drag: float = 2.0 * damping * TAU * rate
	while left > 0.0:
		var step: float = minf(left, LONGEST_STEP)
		left -= step
		speed += ((goal - value) * stiff - speed * drag) * step
		value += speed * step
	return value


func set_to(goal: Vector3) -> void:
	value = goal
	speed = Vector3.ZERO
