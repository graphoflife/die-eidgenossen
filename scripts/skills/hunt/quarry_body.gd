class_name QuarryBody
extends AnimatableBody3D
## The solid shape of a hunted animal for bolts and arrows only. Knows where
## a hit is a clean one: behind the shoulder.

## Only missiles look at this layer; legs and cameras do not.
const LAYER: int = 1 << 7
## The clean spot: along the body from the nose (0) to the tail (1), up as a
## share of the height, and its radius as a share of the length.
const HEART := Vector2(0.38, 0.64)
const HEART_WIDE: float = 0.15
## From straight ahead or behind no shot is a clean one (cosine).
const END_ON: float = 0.86

var quarry: Quarry
var animal: Animal
## So far the last bolt passed from the heart, metres.
var last_miss: float = 0.0

var _shape := CollisionShape3D.new()
var _long: float = 1.0
var _high: float = 0.8


func _ready() -> void:
	sync_to_physics = false
	collision_layer = LAYER
	collision_mask = 0
	_shape.shape = BoxShape3D.new()
	add_child(_shape)


func follow(whom: Animal, long: float) -> void:
	animal = whom
	_shape.disabled = whom == null
	if whom == null:
		return
	if not is_equal_approx(long, _long):
		_long = long
		_high = (quarry.eye_height + 0.05) * whom.size
		(_shape.shape as BoxShape3D).size = Vector3(maxf(_long * 0.20, 0.12), _high * 0.80, _long)
		_shape.position.y = _high * 0.58
	global_transform = Transform3D(Basis.from_euler(Vector3(whom.pitch, whom.yaw, 0.0)), whom.at)


## Middle of the clean spot, for tests and for the eye.
func heart() -> Vector3:
	return global_transform * Vector3(0, _high * HEART.y, lerpf(-0.5, 0.5, HEART.x) * _long)


## What counts is the way of the bolt through the body, not where it enters.
func arrow_hit(_point: Vector3, missile: Node3D) -> void:
	var way: Vector3 = missile.global_basis.y.normalized()
	var to: Vector3 = heart() - missile.global_position
	last_miss = (to - way * to.dot(way)).length()
	missile.queue_free()
	quarry.take_shot(last_miss < maxf(HEART_WIDE * _long, 0.08) and absf(way.dot(global_basis.z)) < END_ON)
