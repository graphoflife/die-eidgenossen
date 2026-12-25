class_name LabBox
extends RigidBody3D
## A light white box that can be knocked over: with a throw, a blow or a foot.

var _stood := Vector3.INF


func _init(size: Vector3, at: Vector3, tone: Color = LabParts.WHITE) -> void:
	mass = 60.0 * size.x * size.y * size.z
	position = at
	var form := BoxShape3D.new()
	form.size = size
	var shape := CollisionShape3D.new()
	shape.shape = form
	add_child(shape)
	add_child(LabParts.slab(Vector3.ZERO, size, tone))
	# A tower stands still until somebody touches it.
	sleeping = true


func _ready() -> void:
	_stood = global_position


func is_down() -> bool:
	return _stood != Vector3.INF and global_position.distance_to(_stood) > 0.25


## A heavy blow goes through the whole pile, weaker with the distance.
func take_hit(hit: Hit) -> StringName:
	_push(hit, 1.0)
	if hit.strength > 1.5:
		var far: float = 0.7 * hit.strength
		for other: Node in get_parent().get_children():
			if other != self and other is LabBox:
				var share: float = 1.0 - (other as LabBox).global_position.distance_to(hit.at) / far
				if share > 0.0:
					(other as LabBox)._push(hit, share)
	return &"wood"


func _push(hit: Hit, share: float) -> void:
	sleeping = false
	var at: Vector3 = (hit.at - global_position).limit_length(0.3)
	apply_impulse((hit.way * Vector3(1, 0.3, 1) + Vector3.UP * 0.35) * mass * share * minf(2.2 * hit.strength, 8.0), at)
