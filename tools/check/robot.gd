class_name CheckRobot
extends CharacterBody3D
## Walks like the player (same body, same steps), but as fast as the computer can.

const STRIDE: float = 0.095            ## metres per move, as when running
const STEP: float = 0.38
const STEEPEST: float = deg_to_rad(48.0)
const FALL: float = 0.18

## What stood in the way last.
var held_by: Object


func _init() -> void:
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.32
	capsule.height = 1.78
	shape.shape = capsule
	shape.position.y = 0.89
	add_child(shape)
	collision_layer = 0


## Drops onto what lies below. False if there is nothing or no room.
func put(at: Vector3) -> bool:
	global_position = at + Vector3.UP * 0.6
	if test_move(global_transform, Vector3.UP * 0.02):
		return false
	return move_and_collide(Vector3.DOWN * 3.0) != null


## One stride that way: slides along walls, steps up low edges.
func stride(way: Vector2) -> void:
	var left := Vector3(way.x, 0, way.y) * STRIDE
	for turn: int in 3:
		var hit: KinematicCollision3D = move_and_collide(left)
		if hit == null:
			break
		if hit.get_angle() < STEEPEST:
			left = hit.get_remainder().slide(hit.get_normal())
		elif _step_up(way):
			break
		else:
			held_by = hit.get_collider()
			var wall: Vector3 = hit.get_normal()
			wall.y = 0.0
			left = hit.get_remainder().slide(wall.normalized())
			left.y = 0.0
	# Down slopes and steps at once, off high edges little by little.
	var below := KinematicCollision3D.new()
	if test_move(global_transform, Vector3.DOWN * 0.45, below):
		move_and_collide(Vector3.DOWN * 0.45)
	else:
		move_and_collide(Vector3.DOWN * FALL)


func _step_up(way: Vector2) -> bool:
	var up: Vector3 = Vector3.UP * STEP
	var over := Vector3(way.x, 0, way.y) * 0.22
	if test_move(global_transform, up) or test_move(global_transform.translated(up), over):
		return false
	var hit := KinematicCollision3D.new()
	if not test_move(global_transform.translated(up + over), -up, hit) or hit.get_angle() > STEEPEST:
		return false
	var higher: float = STEP + hit.get_travel().y
	if higher < 0.03:
		return false
	global_position += Vector3.UP * (higher + 0.01) + over * 0.4
	return true


func flat() -> Vector2:
	return Vector2(global_position.x, global_position.z)
