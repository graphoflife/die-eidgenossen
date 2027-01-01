class_name CarGuide
extends Node3D
## Drives a car without anybody in it to somebody: feels for a free way, slows
## down near them and stops beside them. It pushes people at most, never throws them.

signal stuck

@export var quickest: float = 17.0
@export var stops_at: float = 4.6
## If something small holds it up so near, a step in the ground for example, it is there too.
@export var near_enough: float = 7.5
@export var feels_ahead: float = 5.0
@export var stuck_after: float = 1.3
## Metres up or down for each metre ahead.
@export var steepest: float = 0.62

const STEP: float = 2.0
const FEELERS: Array[float] = [0.0, 0.3, -0.3, 0.65, -0.65, 1.05, -1.05]

var arrived: bool = false

var _car: Car
var _goal: Node3D
var _still: float = 0.0
var _query := PhysicsRayQueryParameters3D.new()


func _init(car: Car, goal: Node3D) -> void:
	_car = car
	_goal = goal
	# Before the car itself.
	process_physics_priority = -2


func _ready() -> void:
	_car.driver = self
	_query.exclude = [_car.get_rid()]
	if _goal is CollisionObject3D:
		_query.exclude = [_car.get_rid(), (_goal as CollisionObject3D).get_rid()]


func let_go() -> void:
	if _car.driver == self:
		_car.driver = null


func _physics_process(delta: float) -> void:
	if _car.driver != self:
		return
	var to: Vector3 = _goal.global_position - _car.global_position
	to.y = 0.0
	var far: float = to.length()
	var pace: float = absf(_car.speed)
	if far < stops_at + pace * 0.25:
		_car.gas = 0.0
		_car.steer = 0.0
		_car.brake = 1.0 if _car.speed > 0.4 else 0.0
		arrived = pace < 0.5
		return
	var wanted: float = atan2(-to.x, -to.z)
	var way: float = wanted
	var least: float = INF
	for turn: float in FEELERS:
		var heads: float = _car.heading() + turn
		var free: float = _free(heads, minf(feels_ahead + pace * 0.7, far))
		var cost: float = absf(angle_difference(heads, wanted)) + (1.0 - free) * 4.0
		if cost < least:
			least = cost
			way = heads if free < 1.0 or turn != 0.0 else wanted
	# Straight at them if nothing is between.
	if _free(wanted, minf(feels_ahead + pace * 0.7, far)) >= 1.0:
		way = wanted
	var off: float = angle_difference(_car.heading(), way)
	_car.steer = clampf(-off * 2.2, -1.0, 1.0)
	var limit: float = clampf((far - stops_at) * 0.75, 3.0, quickest) * lerpf(1.0, 0.35, clampf(absf(off) / 1.2, 0.0, 1.0))
	_car.gas = clampf(limit / _car.usual, 0.12, 1.0) if _car.speed < limit else 0.0
	_car.brake = 0.6 if _car.speed > limit * 1.25 else 0.0
	_still = _still + delta if pace < 0.6 else 0.0
	if _still > 0.4 and far < near_enough:
		arrived = true
		return
	if _still > stuck_after:
		_still = 0.0
		stuck.emit()


## 1 = free that far, less = something stands there.
func _free(heads: float, far: float) -> float:
	var way := Vector3(-sin(heads), 0, -cos(heads))
	var aside: Vector3 = way.cross(Vector3.UP) * 0.8
	var shape: TerrainShape = TerrainShape.shared()
	var from: Vector3 = _car.global_position + Vector3.UP * 0.8
	var free: float = 1.0
	for side: float in [-1.0, 1.0]:
		_query.from = from + aside * side
		_query.to = _query.from + _car._slope_along(way) * far
		var hit: Dictionary = _car.get_world_3d().direct_space_state.intersect_ray(_query)
		if not hit.is_empty() and hit.normal.y < 0.6:
			free = minf(free, _query.from.distance_to(hit.position) / far)
	# Neither into the water nor over an edge: feel the land every two metres.
	var before: float = shape.height_at(from.x, from.z)
	for i: int in int(minf(far, 16.0) / STEP):
		var there: Vector3 = _car.global_position + way * STEP * (i + 1)
		var high: float = shape.height_at(there.x, there.z)
		if absf(high - before) > steepest * STEP or shape.water_level_at(there.x, there.z) - high > 0.4:
			free = minf(free, STEP * i / far)
			break
		before = high
	return free
