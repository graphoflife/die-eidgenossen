class_name Steering
extends RefCounted
## How speed and direction of somebody on foot change. The direction swings round: tight at a
## walk, in a wider curve at a run. Straight back at a run is a turn of its own: brake on
## the front foot, then push off the other way. The values are in player.gd, group "Steering".

## Slower than this there is no direction yet to swing round from, m/s.
const SLOW: float = 0.7
## A stop from this speed on needs a foot that brakes, m/s.
const NEEDS_BRAKE: float = 2.5

## The body brakes and turns round to where it came from.
var turning_back: bool = false
## Where the body went when it began to brake.
var travel := Vector3.FORWARD

var _player: Player
var _stops: bool = false


func _init(player: Player) -> void:
	_player = player


## In the air, in a move or put somewhere else: nothing is left of a turn.
func forget() -> void:
	turning_back = false
	_stops = false


## Next speed over the ground. goal: direction and speed that are wanted.
func advance(flat: Vector3, goal: Vector3, delta: float) -> Vector3:
	var speed: float = flat.length()
	var wanted: float = goal.length()
	if wanted < 0.01:
		return _stop(flat, speed, delta)
	_stops = false
	if turning_back:
		if goal.dot(travel) < 0.0 and speed > 0.4:
			return flat.move_toward(Vector3.ZERO, _player.brake * delta)
		turning_back = false
		if goal.dot(travel) < 0.0:
			flat = goal.normalized() * 0.4  # pushes off in one go
			speed = 0.4
	var angle: float = flat.signed_angle_to(goal, Vector3.UP) if speed > 0.05 else 0.0
	if _free() and speed > _player.turn_back_from and absf(angle) > deg_to_rad(_player.turn_back_deg):
		turning_back = true
		travel = flat / speed
		_body().brace(_player.global_position + travel * (speed * speed / (2.0 * _player.brake)), travel, true)
		return flat.move_toward(Vector3.ZERO, _player.brake * delta)
	_body().unbrace()
	var share: float = 1.0 - exp(-(_player.start_response if wanted > speed else _player.stop_response) * _running(speed) * delta)
	if speed < SLOW:
		return flat.move_toward(flat.lerp(goal, share).move_toward(goal, 0.8 * delta), _player.push * delta)
	var rate: float = lerpf(_player.turn_rate_walk, _player.turn_rate_run, smoothstep(_player.walk_speed, _player.run_speed, speed))
	var way: Vector3 = (flat / speed).rotated(Vector3.UP, clampf(angle, -rate * delta, rate * delta))
	# A sharp corner costs speed.
	wanted *= lerpf(1.0, _player.corner_speed, smoothstep(0.35, 1.4, absf(angle)))
	var next: float = move_toward(speed, move_toward(lerpf(speed, wanted, share), wanted, 0.8 * delta), _player.push * delta)
	return way * next


func _stop(flat: Vector3, speed: float, delta: float) -> Vector3:
	turning_back = false
	if not _stops and speed > NEEDS_BRAKE and _free():
		travel = flat / speed
		_body().brace(_player.global_position + travel * speed / _player.stop_response * 0.9, travel, false)
	_stops = true
	# Quick at first, then soft; the small constant part brings it to an end.
	return flat.lerp(Vector3.ZERO, 1.0 - exp(-_player.stop_response * delta)).move_toward(Vector3.ZERO, 0.8 * delta)


## Nothing else says where the body looks: no aim, no fight.
func _free() -> bool:
	return is_nan(_player.facing)


## A running body has weight.
func _running(speed: float) -> float:
	return lerpf(1.0, _player.run_response, smoothstep(_player.walk_speed, _player.run_speed, speed))


func _body() -> FigureFeet:
	return (_player.get_node(^"Body") as Figure).motion.feet
