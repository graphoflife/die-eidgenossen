class_name PondFish
extends FishModel
## One fish that swims about and can be seen from above; see FishPond.

enum Mood {ROAMS, COMES, HOOKED, FLEES}

## Drawn larger than life, or nobody would see it under the water.
const LARGER: float = 1.7

var kilos: float
var mood: Mood = Mood.ROAMS
var goal := Vector3.ZERO
var speed: float = 0.8
var velocity := Vector3.ZERO
## Seconds until it looks for a new goal; the pond counts them.
var roams_on: float = 0.0


func _init(kind: FishKind, weight: float) -> void:
	super(kind, weight)
	kilos = weight
	scale = Vector3.ONE * LARGER
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func kind_of() -> FishKind:
	return _kind


## Metres on the picture.
func size() -> float:
	return long * LARGER


func is_big() -> bool:
	return kilos >= FishPond.BIG


## Where its mouth is.
func mouth() -> Vector3:
	return global_position - global_basis.z.normalized() * size() * 0.42


func swim(delta: float) -> void:
	var way: Vector3 = goal - global_position
	var wanted: Vector3 = way.normalized() * minf(speed, way.length() * 4.0)
	velocity = velocity.lerp(wanted, 1.0 - exp(-(3.0 if mood == Mood.ROAMS else 9.0) * delta))
	global_position += velocity * delta
	if velocity.length() > 0.05:
		look_along(velocity, 1.0 - exp(-(4.0 if mood == Mood.ROAMS else 12.0) * delta))
	alive = clampf(0.10 + velocity.length() * 0.16, 0.1, 1.0)


func look_along(way: Vector3, share: float = 1.0) -> void:
	var flat := Vector3(way.x, clampf(way.y, -0.4 * way.length(), 0.4 * way.length()), way.z)
	if flat.length() < 0.001:
		return
	var goal_turn := Basis.looking_at(flat).get_rotation_quaternion()
	global_basis = Basis(global_basis.get_rotation_quaternion().slerp(goal_turn, share)).scaled(Vector3.ONE * LARGER)
