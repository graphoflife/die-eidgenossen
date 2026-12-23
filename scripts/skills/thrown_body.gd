class_name ThrownBody
extends RefCounted
## The way of a body from standing, over the other's hip, onto its back.

const SECONDS: float = 0.72
## How high the hips fly, and how far away the body lands.
const HIGH: float = 0.42
const FAR: float = 0.75
const BACK: float = 0.11

var start: Transform3D
var goal: Transform3D
var _way := Vector3.FORWARD
var _turn_from: float = 0.0
var _turn_to: float = 0.0


func begin(body: Node3D, way: Vector3) -> void:
	_way = way
	start = Transform3D(Basis(Vector3.UP, body.global_rotation.y), body.global_position)
	_turn_from = body.global_rotation.y
	# In the end the face looks up, so the back must point along the way.
	_turn_to = _turn_from + wrapf(atan2(way.x, way.z) - _turn_from, -PI, PI)
	var land: Vector3 = TerrainShape.shared().on_ground(Vector2(start.origin.x + way.x * FAR, start.origin.z + way.z * FAR), BACK)
	goal = Transform3D(_basis(1.0), land)


## share: 0 = stands, 1 = lies. flies = over the hip, otherwise along the ground.
func place(body: Node3D, share: float, flies: bool = true) -> void:
	var over: float = share * share * (3.0 - 2.0 * share)
	var at: Vector3 = start.origin.lerp(goal.origin, over)
	if flies:
		at.y += HIGH * sin(PI * share)
	body.global_transform = Transform3D(_basis(over).scaled(Vector3.ONE), at)


func _basis(share: float) -> Basis:
	var tilt := Basis(Vector3.UP.cross(_way).normalized(), PI * 0.5 * share)
	return tilt * Basis(Vector3.UP, lerpf(_turn_from, _turn_to, minf(share * 1.4, 1.0)))
