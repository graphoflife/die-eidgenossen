class_name MovingZero
extends RefCounted
## Far from zero numbers get coarse, so it follows whoever flies. The shores around the new one are worked out first, on
## another core; meanwhile one flies on a little.

var is_due: bool = false
var shores := ShoresAhead.new()

var _to := Vector2.INF


## It has moved, or the next place has its own.
func forget() -> void:
	is_due = false
	_to = Vector2.INF


## Where zero belongs now, in Swiss coordinates; INF = its shores are not known yet, ask again.
func where(land: TravellingLand, at: Vector3) -> Vector2:
	if _to == Vector2.INF:
		# In whole cells: the ground that lies there keeps the points of the drawn net.
		var from: Vector2 = land.ground.shape.zero if is_instance_valid(land.ground) else land.shape.zero
		_to = from + (land.shape.to_swiss(at.x, at.z) - from).snappedf(StreamGround.CELL)
	if shores.ask(land.shape.land, _to) == null:
		return Vector2.INF
	var to: Vector2 = _to
	forget()
	return to
